defmodule SchemaOrgTest do
  use ExUnit.Case, async: true

  doctest SchemaOrg

  alias SchemaOrg.{Brand, Offer, Product}

  # These tests run against the real generated type modules in
  # lib/schema_org/types/, produced by `mix schema_org.build_types`.
  # Building is via struct literals (ADR-002), not pipe setters.

  test "vocabulary_version/0 names the Schema.org release the types come from" do
    assert SchemaOrg.vocabulary_version() == "30.1"
    # Introduced in 30.1
    assert SchemaOrg.schema_struct?(SchemaOrg.DigitalProductPassport)
  end

  test "schema_struct?/1 recognises generated modules" do
    assert SchemaOrg.schema_struct?(Product)
    assert SchemaOrg.schema_struct?(Offer)
    refute SchemaOrg.schema_struct?(String)
  end

  test "the canonical struct-literal example builds a nested struct graph" do
    product = %Product{
      name: "MacBook Pro",
      offers: %Offer{price: 1999.0, price_currency: "USD"}
    }

    assert product.name == "MacBook Pro"
    assert product.offers.price == 1999.0
    assert product.offers.price_currency == "USD"
  end

  test "to_map/1 drops nils, re-keys to camelCase, and recurses into nested structs" do
    map =
      %Product{
        name: "MacBook Pro",
        offers: %Offer{price: 1999.0, price_currency: "USD"}
      }
      |> SchemaOrg.to_map()

    assert map == %{
             "@type" => "Product",
             "name" => "MacBook Pro",
             "offers" => %{"@type" => "Offer", "price" => 1999.0, "priceCurrency" => "USD"}
           }
  end

  test "to_json_ld/1 adds @context and produces decodable JSON" do
    json = SchemaOrg.to_json_ld(%Product{name: "MacBook Pro"})

    assert Jason.decode!(json) == %{
             "@context" => "https://schema.org",
             "@type" => "Product",
             "name" => "MacBook Pro"
           }
  end

  test "a list of nested structs is serialised element-wise" do
    map =
      %Product{offers: [%Offer{price: 10.0}, %Offer{price: 20.0}]}
      |> SchemaOrg.to_map()

    assert map["offers"] == [
             %{"@type" => "Offer", "price" => 10.0},
             %{"@type" => "Offer", "price" => 20.0}
           ]
  end

  test "a property accepts either a scalar or a nested struct on the same field" do
    # Schema.org's loose value model: brand can be plain text or a Brand node.
    assert SchemaOrg.to_map(%Product{brand: "Apple"})["brand"] == "Apple"

    assert SchemaOrg.to_map(%Product{brand: %Brand{name: "Apple"}})["brand"] ==
             %{"@type" => "Brand", "name" => "Apple"}
  end

  test "inherited properties (from Thing via subClassOf) are present on Product" do
    # `name`, `description`, `url` are Thing properties inherited by every type;
    # flattening means they are real struct fields on Product.
    product = %Product{name: "X", description: "A thing", url: "https://example.com"}

    assert product.description == "A thing"
    assert product.url == "https://example.com"
  end

  test "to_script_tag/1 wraps html-safe JSON-LD that decodes back correctly" do
    tag = SchemaOrg.to_script_tag(%Product{name: "X"})

    assert String.starts_with?(tag, ~s(<script type="application/ld+json">))
    assert String.ends_with?(tag, "</script>")

    json =
      tag
      |> String.replace_prefix(~s(<script type="application/ld+json">), "")
      |> String.replace_suffix("</script>", "")

    assert Jason.decode!(json) == %{
             "@context" => "https://schema.org",
             "@type" => "Product",
             "name" => "X"
           }
  end

  test "to_script_tag/1 escapes </script> so a value cannot break out of the tag" do
    tag = SchemaOrg.to_script_tag(%Product{name: "</script><script>alert(1)</script>"})

    inner =
      tag
      |> String.replace_prefix(~s(<script type="application/ld+json">), "")
      |> String.replace_suffix("</script>", "")

    # no injected tags survive in the rendered markup ...
    refute inner =~ "</script>"
    refute inner =~ "<script>"
    # ... yet the value still round-trips when parsed as JSON
    assert Jason.decode!(inner)["name"] == "</script><script>alert(1)</script>"
  end

  describe "to_map/1 values" do
    test "converts structs inside plain maps, at any depth" do
      product = %Product{
        offers: %{"@type" => "Offer", "seller" => %{"brand" => [%Brand{name: "Acme"}]}}
      }

      assert SchemaOrg.to_map(product)["offers"] == %{
               "@type" => "Offer",
               "seller" => %{"brand" => [%{"@type" => "Brand", "name" => "Acme"}]}
             }
    end

    test "encodes URI and Duration as strings" do
      video = %SchemaOrg.VideoObject{
        url: URI.parse("https://example.com/v?t=1"),
        duration: Duration.new!(minute: 1, second: 30)
      }

      assert SchemaOrg.to_map(video) == %{
               "@type" => "VideoObject",
               "url" => "https://example.com/v?t=1",
               "duration" => "PT1M30S"
             }
    end

    test "keeps fractions of a second in a Duration" do
      duration = Duration.new!(second: 1, microsecond: {500_000, 1})
      assert SchemaOrg.to_map(%SchemaOrg.VideoObject{duration: duration})["duration"] == "PT1.5S"
    end

    test "keeps false" do
      assert SchemaOrg.to_map(%SchemaOrg.Article{is_accessible_for_free: false}) == %{
               "@type" => "Article",
               "isAccessibleForFree" => false
             }
    end

    test "leaves dates to Jason" do
      article = %SchemaOrg.Article{
        date_published: ~D[2026-12-22],
        date_modified: ~U[2026-12-22 10:00:00Z]
      }

      assert %{"datePublished" => "2026-12-22", "dateModified" => "2026-12-22T10:00:00Z"} =
               article |> SchemaOrg.to_json_ld() |> Jason.decode!()
    end

    # A catch-all clause that raises would silence this. See ADR-007.
    test "the compiler warns when nil is serialised" do
      for name <- ~w(to_map to_json_ld to_script_tag) do
        code = """
        defmodule SchemaOrgTest.Nil#{Macro.camelize(name)} do
          def run, do: SchemaOrg.#{name}(nil)
        end
        """

        {_, diagnostics} = Code.with_diagnostics(fn -> Code.compile_string(code) end)
        assert [%{severity: :warning, message: message}] = diagnostics
        assert message =~ "incompatible types given to SchemaOrg.#{name}/1"
      end
    end

    test "drops nil from lists but keeps false" do
      assert SchemaOrg.to_map(%Product{offers: [nil, %Offer{price: 1}, nil]})["offers"] ==
               [%{"@type" => "Offer", "price" => 1}]

      assert SchemaOrg.to_map(%Product{name: [false, nil]})["name"] == [false]
      assert SchemaOrg.to_map([nil, %Brand{name: "Acme"}])["@graph"] |> length() == 1
    end

    test "raises a clear error for a struct that is not a SchemaOrg type" do
      for call <- [&SchemaOrg.to_map/1, &SchemaOrg.to_json_ld/1, &SchemaOrg.to_script_tag/1],
          value <- [~D[2026-12-22], [~D[2026-12-22]]] do
        assert_raise ArgumentError,
                     "expected a SchemaOrg type such as %SchemaOrg.Product{}, got: ~D[2026-12-22]",
                     fn -> call.(value) end
      end
    end
  end

  describe "id and ref/1" do
    test "id becomes @id, and a reference points to it" do
      org = %SchemaOrg.Organization{id: "https://example.com/#org", name: "Acme"}

      site = %SchemaOrg.WebSite{
        name: "Acme",
        url: "https://example.com",
        publisher: SchemaOrg.ref(org)
      }

      assert SchemaOrg.to_map([org, site]) == %{
               "@graph" => [
                 %{
                   "@type" => "Organization",
                   "@id" => "https://example.com/#org",
                   "name" => "Acme"
                 },
                 %{
                   "@type" => "WebSite",
                   "name" => "Acme",
                   "url" => "https://example.com",
                   "publisher" => %{"@id" => "https://example.com/#org"}
                 }
               ]
             }
    end

    test "ref/1 takes an id string or a struct" do
      assert SchemaOrg.ref("#org") == %{"@id" => "#org"}
      assert SchemaOrg.ref(%Brand{id: "#brand", name: "Acme"}) == %{"@id" => "#brand"}
    end

    test "an id can be a URI" do
      uri = URI.parse("https://example.com/#brand")
      reference = %{"@id" => "https://example.com/#brand"}

      assert SchemaOrg.to_map(%Brand{id: uri}) == Map.put(reference, "@type", "Brand")
      assert SchemaOrg.ref(%Brand{id: uri}) == reference
      assert SchemaOrg.ref(uri) == reference
    end

    test "any other id raises" do
      for id <- [42, false, SchemaOrg.ref("#b"), %Brand{id: "#b"}],
          call <- [&SchemaOrg.to_map/1, &SchemaOrg.ref/1] do
        message = "the :id of SchemaOrg.Brand must be a string or a URI, got: #{inspect(id)}"
        assert_raise ArgumentError, message, fn -> call.(%Brand{id: id}) end
      end
    end

    # The compiler already warns about these calls with a literal, so the tests hide the type.
    defp untyped(value), do: :erlang.binary_to_term(:erlang.term_to_binary(value))

    test "ref/1 raises for a struct without an id" do
      assert_raise ArgumentError, "SchemaOrg.Brand has no :id to refer to", fn ->
        SchemaOrg.ref(untyped(%Brand{name: "Acme"}))
      end
    end

    test "ref/1 raises for a struct that is not a SchemaOrg type" do
      assert_raise ArgumentError, ~r/expected a SchemaOrg type .* got: ~D/, fn ->
        SchemaOrg.ref(untyped(~D[2026-12-22]))
      end
    end
  end

  # The expected JSON comes from https://schema.org/docs/actions.html and Google's docs.
  describe "inputs and outputs" do
    test "a seek action, as Google documents it" do
      action = %SchemaOrg.SeekToAction{
        target: "https://video.example.com/watch/videoID?t={seek_to_second_number}",
        inputs: [start_offset: "required name=seek_to_second_number"]
      }

      assert SchemaOrg.to_map(action) == %{
               "@type" => "SeekToAction",
               "target" => "https://video.example.com/watch/videoID?t={seek_to_second_number}",
               "startOffset-input" => "required name=seek_to_second_number"
             }
    end

    test "a search action, as Schema.org documents it" do
      action = %SchemaOrg.SearchAction{
        target: "http://example.com/search?q={q}",
        inputs: [query: "required maxlength=100 name=q"]
      }

      assert SchemaOrg.to_map(action) == %{
               "@type" => "SearchAction",
               "target" => "http://example.com/search?q={q}",
               "query-input" => "required maxlength=100 name=q"
             }
    end

    test "outputs on the result of an action, as Schema.org documents it" do
      action = %SchemaOrg.BuyAction{
        target: %SchemaOrg.EntryPoint{
          url_template: "https://example.com/products/ipod/buy",
          encoding_type: "application/ld+json",
          content_type: "application/ld+json"
        },
        result: %SchemaOrg.Order{
          outputs: [
            url: "required",
            confirmation_number: "required",
            order_number: "required",
            order_status: "required"
          ]
        }
      }

      assert SchemaOrg.to_map(action) == %{
               "@type" => "BuyAction",
               "target" => %{
                 "@type" => "EntryPoint",
                 "urlTemplate" => "https://example.com/products/ipod/buy",
                 "encodingType" => "application/ld+json",
                 "contentType" => "application/ld+json"
               },
               "result" => %{
                 "@type" => "Order",
                 "url-output" => "required",
                 "confirmationNumber-output" => "required",
                 "orderNumber-output" => "required",
                 "orderStatus-output" => "required"
               }
             }
    end

    test "a property can have a value, an input and an output, and maps work too" do
      review = %SchemaOrg.Review{
        url: "https://example.com/r/1",
        inputs: %{url: "required"},
        outputs: %{url: "required"}
      }

      assert SchemaOrg.to_map(review) == %{
               "@type" => "Review",
               "url" => "https://example.com/r/1",
               "url-input" => "required",
               "url-output" => "required"
             }
    end

    test "a value can be a PropertyValueSpecification, and nil is dropped" do
      action = %SchemaOrg.SearchAction{
        inputs: [
          query: %SchemaOrg.PropertyValueSpecification{value_required: true, value_name: "q"},
          url: nil
        ]
      }

      assert SchemaOrg.to_map(action) == %{
               "@type" => "SearchAction",
               "query-input" => %{
                 "@type" => "PropertyValueSpecification",
                 "valueRequired" => true,
                 "valueName" => "q"
               }
             }
    end

    test "a key that is not a property of the type raises" do
      for {field, key} <- [inputs: :start_ofset, outputs: :id], value <- ["required", nil] do
        action = struct!(SchemaOrg.SeekToAction, [{field, [{key, value}]}])

        assert_raise ArgumentError,
                     "SchemaOrg.SeekToAction has no property #{inspect(key)}, given in :#{field}",
                     fn -> SchemaOrg.to_map(action) end
      end
    end
  end

  describe "malformed inputs and outputs" do
    for {name, outputs, bad} <- [
          {"a bare name", [:url], :url},
          {"a bare name among pairs", [:url, order_number: "required"], :url},
          {"a string", "required", "required"},
          {"a value that is not a string", [url: true], {:url, true}},
          {"another struct as a value", [url: ~D[2026-12-22]], {:url, ~D[2026-12-22]}}
        ] do
      test "#{name} raises" do
        message =
          "SchemaOrg.Order got #{inspect(unquote(Macro.escape(bad)))} in :outputs, expected " <>
            ~s(a property with a string or a SchemaOrg.PropertyValueSpecification, ) <>
            ~s(such as [url: "required"])

        assert_raise ArgumentError, message, fn ->
          SchemaOrg.to_map(%SchemaOrg.Order{outputs: unquote(Macro.escape(outputs))})
        end
      end
    end
  end

  describe "multi_type/1" do
    alias SchemaOrg.{Car, HotelRoom}

    # From https://schema.org/docs/hotels.html
    test "merges the parts into one node with several types" do
      room =
        SchemaOrg.multi_type([
          %HotelRoom{name: "Suite"},
          %Product{offers: %Offer{price: 100, price_currency: "USD"}}
        ])

      assert SchemaOrg.to_map(room) == %{
               "@type" => ["HotelRoom", "Product"],
               "name" => "Suite",
               "offers" => %{"@type" => "Offer", "price" => 100, "priceCurrency" => "USD"}
             }
    end

    test "works at the top level, nested, in lists and in plain maps" do
      car = SchemaOrg.multi_type([%Car{name: "Beetle"}, %Product{sku: "42"}])
      node = %{"@type" => ["Car", "Product"], "name" => "Beetle", "sku" => "42"}

      assert car |> SchemaOrg.to_json_ld() |> Jason.decode!() ==
               Map.put(node, "@context", "https://schema.org")

      assert SchemaOrg.to_map([car]) == %{"@graph" => [node]}
      assert SchemaOrg.to_map(%Offer{item_offered: car})["itemOffered"] == node
      assert SchemaOrg.to_map(%Offer{item_offered: [car]})["itemOffered"] == [node]

      assert SchemaOrg.to_map(%Offer{item_offered: %{"a" => car}})["itemOffered"] == %{
               "a" => node
             }
    end

    test "keeps ids and annotations, and can be referred to" do
      car = SchemaOrg.multi_type([%Car{inputs: [name: "required"]}, %Product{id: "#car"}])

      assert SchemaOrg.to_map(car) == %{
               "@type" => ["Car", "Product"],
               "@id" => "#car",
               "name-input" => "required"
             }

      assert SchemaOrg.ref(car) == %{"@id" => "#car"}
    end

    test "ref/1 raises when no part has an id" do
      assert_raise ArgumentError, "SchemaOrg.MultiType has no :id to refer to", fn ->
        SchemaOrg.ref(SchemaOrg.multi_type([%Car{}, %Product{}]))
      end
    end

    test "a single part still gives a list of types" do
      assert SchemaOrg.to_map(SchemaOrg.multi_type([%Car{}])) == %{"@type" => ["Car"]}
    end

    test "equal numbers do not conflict" do
      parts = [%Offer{price: 1}, %SchemaOrg.Demand{}, %Offer{price: 1.0}]
      assert SchemaOrg.to_map(SchemaOrg.multi_type(parts))["price"] == 1
    end

    test "parts may repeat a value or a type" do
      parts = [%Car{name: "Beetle"}, %Product{name: "Beetle"}, %Product{sku: "42"}]

      assert SchemaOrg.to_map(SchemaOrg.multi_type(parts)) == %{
               "@type" => ["Car", "Product"],
               "name" => "Beetle",
               "sku" => "42"
             }
    end

    test "raises when parts disagree" do
      message = ~s(the parts of a multi-type node disagree on "name": "Beetle" and "Golf")

      assert_raise ArgumentError, message, fn ->
        SchemaOrg.multi_type([%Car{name: "Beetle"}, %Product{name: "Golf"}])
      end
    end

    test "raises for an empty list and for parts that are not SchemaOrg types" do
      assert_raise ArgumentError, "a multi-type node needs at least one part", fn ->
        SchemaOrg.multi_type([])
      end

      for part <- [nil, "Car", ~D[2026-12-22], %SchemaOrg.MultiType{parts: [%Car{}]}] do
        assert_raise ArgumentError, ~r/expected a SchemaOrg type/, fn ->
          SchemaOrg.multi_type([%Car{}, part])
        end
      end
    end
  end

  describe "breadcrumbs/1" do
    # From https://developers.google.com/search/docs/appearance/structured-data/breadcrumb
    test "numbers the entries from 1, as Google documents it" do
      breadcrumbs =
        SchemaOrg.breadcrumbs([
          {"Books", "https://example.com/books"},
          {"Authors", "https://example.com/books/authors"},
          {"Ann Leckie", "https://example.com/books/authors/annleckie"}
        ])

      assert SchemaOrg.to_map(breadcrumbs) == %{
               "@type" => "BreadcrumbList",
               "itemListElement" => [
                 %{
                   "@type" => "ListItem",
                   "position" => 1,
                   "name" => "Books",
                   "item" => "https://example.com/books"
                 },
                 %{
                   "@type" => "ListItem",
                   "position" => 2,
                   "name" => "Authors",
                   "item" => "https://example.com/books/authors"
                 },
                 %{
                   "@type" => "ListItem",
                   "position" => 3,
                   "name" => "Ann Leckie",
                   "item" => "https://example.com/books/authors/annleckie"
                 }
               ]
             }
    end

    test "the last entry may omit its URL" do
      for last <- ["Pricing", {"Pricing", nil}] do
        breadcrumbs = SchemaOrg.breadcrumbs([{"Home", "https://example.com"}, last])

        assert List.last(SchemaOrg.to_map(breadcrumbs)["itemListElement"]) ==
                 %{"@type" => "ListItem", "position" => 2, "name" => "Pricing"}
      end
    end

    test "a URL can be a URI" do
      breadcrumbs = SchemaOrg.breadcrumbs([{"Home", URI.parse("https://example.com/")}])

      assert [%{"item" => "https://example.com/"}] =
               SchemaOrg.to_map(breadcrumbs)["itemListElement"]
    end

    test "any other entry without a URL raises" do
      for entry <- ["Books", {"Books", nil}] do
        message = "only the last breadcrumb may omit its URL, got: #{inspect(entry)}"

        assert_raise ArgumentError, message, fn ->
          SchemaOrg.breadcrumbs([{"Home", "https://example.com"}, entry, "Ann Leckie"])
        end
      end
    end

    test "an entry of another shape raises" do
      for entry <- [
            nil,
            :home,
            {"Home", :url},
            {"Home", ""},
            {"Home", ~D[2026-12-22]},
            {nil, "https://example.com"},
            {"a", "b", "c"}
          ] do
        message =
          ~s(expected a breadcrumb such as {"Home", "https://example.com"}, got: #{inspect(entry)})

        assert_raise ArgumentError, message, fn -> SchemaOrg.breadcrumbs([entry]) end
      end
    end
  end
end
