defmodule SchemaOrg.ConstructorTest do
  use ExUnit.Case, async: true

  alias SchemaOrg.{AggregateOffer, Brand, Offer, Organization, Person, Product, Review}

  # Why these checks run when `new/1` is called and not at compile time: see ADR-005 and
  # compiler_assumptions_test.exs.

  @modules Enum.filter(Application.spec(:schema_org, :modules), &SchemaOrg.schema_struct?/1)

  describe "new/1 builds" do
    test "an empty struct without arguments" do
      assert Product.new() == %Product{}
      assert Product.new([]) == %Product{}
    end

    test "from a keyword list or a map" do
      expected = %Product{id: "#chair", name: "Chair"}

      assert Product.new(id: "#chair", name: "Chair") == expected
      assert Product.new(%{id: "#chair", name: "Chair"}) == expected
    end
  end

  describe "new/1 accepts" do
    test "the expected type and its subclasses" do
      assert Product.new(offers: %Offer{price: 1}).offers == %Offer{price: 1}
      assert Product.new(offers: %AggregateOffer{}).offers == %AggregateOffer{}
      assert Product.new(brand: %SchemaOrg.Corporation{}).brand == %SchemaOrg.Corporation{}
    end

    test "lists, also with nil in them" do
      offers = [%Offer{}, nil, %AggregateOffer{}]
      assert Product.new(offers: offers).offers == offers
    end

    test "strings, numbers, booleans, dates and plain maps anywhere" do
      for value <- ["text", 1, 1.5, false, ~D[2026-12-22], URI.parse("/"), %{"@id" => "#x"}] do
        assert Product.new(offers: value).offers == value
      end
    end

    test "a Role anywhere" do
      assert %Organization{} = Organization.new(member: %SchemaOrg.OrganizationRole{})
      assert %Product{} = Product.new(offers: %SchemaOrg.Role{})
    end

    test "a MultiType if one of its types fits" do
      car = SchemaOrg.multi_type([%Person{}, %Product{}])
      assert Offer.new(item_offered: car).item_offered == car
    end

    test "any type where Schema.org expects a Thing" do
      assert SchemaOrg.ListItem.new(item: %Person{}).item == %Person{}
    end

    test "PronounceableText as text" do
      name = %SchemaOrg.PronounceableText{text_value: "Acme"}
      assert Product.new(name: name).name == name
    end
  end

  describe "new/1 raises for" do
    defp assert_rejected(message, fun), do: assert_raise(ArgumentError, message, fun)

    test "a wrong type" do
      assert_rejected(
        "SchemaOrg.Product.offers expects SchemaOrg.Demand or SchemaOrg.Offer, got SchemaOrg.Person",
        fn -> Product.new(offers: %Person{}) end
      )
    end

    test "a wrong type for a property with a widely used type" do
      assert_rejected(
        "SchemaOrg.Product.brand expects SchemaOrg.Brand or SchemaOrg.Organization, " <>
          "got SchemaOrg.Offer",
        fn -> Product.new(brand: %Offer{}) end
      )
    end

    test "a type where text is expected" do
      assert_rejected("SchemaOrg.Product.name expects text, got SchemaOrg.Person", fn ->
        Product.new(name: %Person{})
      end)
    end

    test "a wrong type in a list" do
      assert_rejected(
        "SchemaOrg.Product.offers expects SchemaOrg.Demand or SchemaOrg.Offer, got SchemaOrg.Person",
        fn -> Product.new(offers: [%Offer{}, [%Person{}]]) end
      )
    end

    test "a wrong type in a nested literal" do
      message =
        "SchemaOrg.Review.review_rating expects SchemaOrg.Rating, got SchemaOrg.Person"

      review = %Review{review_rating: %Person{}}

      assert_rejected(message, fn -> Product.new(review: review) end)
      assert_rejected(message, fn -> Product.new(review: [%Review{}, review]) end)
    end

    test "a MultiType without a type that fits, and a wrong type in one of its parts" do
      assert_rejected(
        "SchemaOrg.Product.offers expects SchemaOrg.Demand or SchemaOrg.Offer, " <>
          "got SchemaOrg.MultiType of SchemaOrg.Person and SchemaOrg.Brand",
        fn -> Product.new(offers: SchemaOrg.multi_type([%Person{}, %Brand{}])) end
      )

      car = SchemaOrg.multi_type([%SchemaOrg.Car{}, %Product{offers: %Person{}}])

      assert_rejected(
        "SchemaOrg.Product.offers expects SchemaOrg.Demand or SchemaOrg.Offer, got SchemaOrg.Person",
        fn -> Offer.new(item_offered: car) end
      )
    end

    test "a field that the type does not have" do
      message = "SchemaOrg.Product has no field :nme"
      error = assert_raise KeyError, message, fn -> Product.new(nme: "Chair") end
      assert error.key == :nme

      assert_raise KeyError, ~s(SchemaOrg.Product has no field "name"), fn ->
        Product.new(%{"name" => "Chair"})
      end
    end

    # The compiler already warns about these calls with a literal, so the test hides the type.
    test "anything but a keyword list or a map" do
      for attrs <- [nil, "Chair", %Product{name: "Chair"}] do
        attrs = attrs |> :erlang.term_to_binary() |> :erlang.binary_to_term()
        assert_raise FunctionClauseError, fn -> Product.new(attrs) end
      end
    end
  end

  test "a struct whose module is not loaded yet is checked too" do
    :code.purge(SchemaOrg.Zoo)
    :code.delete(SchemaOrg.Zoo)

    assert_rejected(~r/got SchemaOrg.Zoo$/, fn ->
      Product.new(offers: %{__struct__: SchemaOrg.Zoo})
    end)
  end

  test "a struct literal is not checked" do
    assert %Product{offers: %Person{}}.offers == %Person{}
  end

  # Reads the same metadata as the constructor, so this proves that the check is applied
  # everywhere, not that the metadata is right. The tests above and below cover that.
  test "every property of every type accepts its expected types and rejects another" do
    ancestors = Map.new(@modules, &{&1, &1.__schema_org__().ancestors})
    expected_types = SchemaOrg.ExpectedTypes.all()

    # One of these does not fit, unless the property accepts anything.
    candidates = [Person, Offer, SchemaOrg.Place, SchemaOrg.Rating]

    counts =
      for module <- @modules,
          {field, json_key} <- module.__schema_org__().json_keys,
          reduce: %{accepted: 0, rejected: 0, open: 0} do
        counts ->
          expected = Map.fetch!(expected_types, json_key)
          assert expected != [], "#{json_key} has no expected types, so new/1 rejects any struct"
          types = Enum.filter(expected, &is_atom/1)
          for type <- types, do: module.new([{field, struct(type)}])

          wrong = Enum.find(candidates, &(ancestors[&1] -- expected == ancestors[&1]))

          cond do
            SchemaOrg.Thing in expected ->
              Map.update!(counts, :open, &(&1 + 1))

            true ->
              assert_raise ArgumentError, fn -> module.new([{field, struct(wrong)}]) end
              Map.update!(counts, :rejected, &(&1 + 1))
          end
          |> Map.update!(:accepted, &(&1 + length(types)))
      end

    # Guards against a test that checks nothing.
    assert counts.accepted > 50_000
    assert counts.rejected > 50_000
    assert counts.open < 2_000
  end

  test "the official examples raise no errors" do
    lines =
      "test/fixtures/schema_org_examples.txt"
      |> File.stream!()
      |> Stream.map(&String.trim/1)
      |> Enum.reject(&String.starts_with?(&1, "#"))

    assert length(lines) == 935
    modules = Map.new(@modules, &{&1.__schema_org__().type, &1})

    for line <- lines do
      [parent, property, children] = String.split(line)
      parent = Map.fetch!(modules, parent)
      {field, _} = List.keyfind!(Enum.to_list(parent.__schema_org__().json_keys), property, 1)

      child =
        case children |> String.split("+") |> Enum.map(&struct(Map.fetch!(modules, &1))) do
          [child] -> child
          parts -> SchemaOrg.multi_type(parts)
        end

      assert Map.fetch!(parent.new([{field, child}]), field) == child
    end
  end
end
