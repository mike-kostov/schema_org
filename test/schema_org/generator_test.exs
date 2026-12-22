defmodule Mix.SchemaOrg.GeneratorTest do
  use ExUnit.Case, async: true

  alias Mix.SchemaOrg.Generator

  # A minimal hand-built graph exercising every shape the parser must handle:
  # single-object domain (name on Thing), list domain (offers on Product+Service),
  # and single-class inheritance (Product subClassOf Thing).
  @graph %{
    "@graph" => [
      %{
        "@id" => "schema:Thing",
        "@type" => "rdfs:Class",
        "rdfs:comment" => "The most generic type."
      },
      %{
        "@id" => "schema:Product",
        "@type" => ["rdfs:Class"],
        "rdfs:subClassOf" => %{"@id" => "schema:Thing"},
        "rdfs:comment" => "Any offered product or service."
      },
      %{"@id" => "schema:Offer", "@type" => "rdfs:Class", "rdfs:comment" => "An offer."},
      %{
        "@id" => "schema:name",
        "@type" => "rdf:Property",
        "schema:domainIncludes" => %{"@id" => "schema:Thing"},
        "rdfs:comment" => "The name of the item."
      },
      %{
        "@id" => "schema:offers",
        "@type" => "rdf:Property",
        "schema:domainIncludes" => [%{"@id" => "schema:Product"}, %{"@id" => "schema:Service"}],
        "rdfs:comment" => "An offer to provide this item."
      },
      %{
        "@id" => "schema:price",
        "@type" => "rdf:Property",
        "schema:domainIncludes" => %{"@id" => "schema:Offer"},
        "rdfs:comment" => "The offer price."
      }
    ]
  }

  describe "normalize_list/1 — polymorphic domainIncludes/subClassOf/@type" do
    test "absent field becomes empty list" do
      assert Generator.normalize_list(nil) == []
    end

    test "a bare string (e.g. an @type value) becomes a one-element list" do
      assert Generator.normalize_list("rdfs:Class") == ["rdfs:Class"]
    end

    test "a single @id object becomes a one-element list" do
      assert Generator.normalize_list(%{"@id" => "schema:Thing"}) == ["schema:Thing"]
    end

    test "a list of @id objects becomes a flat list of ids" do
      assert Generator.normalize_list([
               %{"@id" => "schema:Product"},
               %{"@id" => "schema:Service"}
             ]) ==
               ["schema:Product", "schema:Service"]
    end
  end

  describe "partition_graph/1" do
    test "separates Classes from Properties" do
      {classes, properties} = Generator.partition_graph(@graph)

      assert Enum.map(classes, & &1["@id"]) |> Enum.sort() ==
               ["schema:Offer", "schema:Product", "schema:Thing"]

      assert Enum.map(properties, & &1["@id"]) |> Enum.sort() ==
               ["schema:name", "schema:offers", "schema:price"]
    end
  end

  describe "build_modules/1 — which classes become modules" do
    defp class(id, attrs \\ %{}), do: Map.merge(%{"@id" => id, "@type" => "rdfs:Class"}, attrs)

    defp property(id, domain),
      do: %{
        "@id" => id,
        "@type" => "rdf:Property",
        "schema:domainIncludes" => %{"@id" => domain}
      }

    defp module_names(nodes),
      do: Enum.map(Generator.build_modules(%{"@graph" => nodes}), & &1.module_name)

    test "classes of other vocabularies are skipped" do
      assert module_names([class("schema:Offer"), class("unece:Offer")]) == ["Offer"]
    end

    test "data types without properties are skipped, including subclasses" do
      nodes = [
        class("schema:DataType"),
        class("schema:Text", %{"@type" => ["schema:DataType", "rdfs:Class"]}),
        class("schema:URL", %{"rdfs:subClassOf" => %{"@id" => "schema:Text"}}),
        class("schema:Thing")
      ]

      assert module_names(nodes) == ["Thing"]
    end

    test "a data type with properties is kept" do
      nodes = [
        class("schema:Text", %{"@type" => ["schema:DataType", "rdfs:Class"]}),
        class("schema:PronounceableText", %{"rdfs:subClassOf" => %{"@id" => "schema:Text"}}),
        property("schema:phoneticText", "schema:PronounceableText")
      ]

      assert module_names(nodes) == ["PronounceableText"]
    end

    test "a class without properties that is not a data type is kept" do
      assert module_names([class("schema:Thing")]) == ["Thing"]
    end

    test "raises when a class would replace a hand-written module" do
      for name <- ~w(Checker ExpectedTypes HTML MultiType) do
        assert_raise RuntimeError, ~r/SchemaOrg.#{name}/, fn ->
          module_names([class("schema:#{name}")])
        end
      end
    end

    test "raises when two properties of a class would share a field" do
      nodes = [
        class("schema:Thing"),
        property("schema:GTIN", "schema:Thing"),
        property("schema:gtin", "schema:Thing")
      ]

      assert_raise RuntimeError, ~r/SchemaOrg.Thing.gtin/, fn -> module_names(nodes) end
    end

    test "raises when a property would take the name of a hand-written field" do
      for name <- ~w(id inputs outputs) do
        nodes = [class("schema:Thing"), property("schema:#{name}", "schema:Thing")]
        assert_raise RuntimeError, ~r/SchemaOrg.Thing.*:#{name}/, fn -> module_names(nodes) end
      end
    end

    test "raises when two classes would share a file" do
      assert_raise RuntimeError, ~r/web_api\.ex/, fn ->
        module_names([class("schema:WebAPI"), class("schema:WebApi")])
      end
    end
  end

  describe "property → class mapping" do
    setup do
      {classes, properties} = Generator.partition_graph(@graph)
      %{direct: Generator.direct_properties(properties), parents: Generator.parent_map(classes)}
    end

    test "a property attaches to every class in its domainIncludes list", %{direct: direct} do
      assert direct["schema:Product"] == ["schema:offers"]
      assert direct["schema:Service"] == ["schema:offers"]
      assert direct["schema:Offer"] == ["schema:price"]
    end

    test "a class gets its direct properties plus inherited ones via subClassOf",
         %{direct: direct, parents: parents} do
      product = Generator.property_ids_for_class("schema:Product", direct, parents)

      assert "schema:offers" in product, "expected the direct property"
      assert "schema:name" in product, "expected the property inherited from Thing"
    end

    test "ancestors are walked transitively" do
      parents = %{"a" => ["b"], "b" => ["c"], "c" => []}

      assert Generator.ancestors("a", parents) == MapSet.new(["b", "c"])
      assert Generator.ancestors("c", parents) == MapSet.new()
    end

    test "a cycle does not loop forever" do
      assert Generator.ancestors("a", %{"a" => ["b"], "b" => ["a"]}) == MapSet.new(["a", "b"])
    end
  end

  describe "name sanitising" do
    test "module names: PascalCase passes through, digit-leading names are made valid" do
      assert Generator.module_name("Product") == "Product"
      assert Generator.module_name("Offer") == "Offer"
      assert Generator.module_name("3DModel") == "Type3DModel"
    end

    test "field names: camelCase → snake_case, keywords suffixed with _" do
      assert Generator.field_name("name") == :name
      assert Generator.field_name("dateModified") == :date_modified
      assert Generator.field_name("priceCurrency") == :price_currency
      # "end" is a reserved word and cannot be a bare function/field name
      assert Generator.field_name("end") == :end_
    end

    test "field names: an acronym before a lowercase word stays whole" do
      assert Generator.field_name("FDAcategoryA") == :fda_category_a
      assert Generator.field_name("FDAnotEvaluated") == :fda_not_evaluated
    end

    test "the JSON-LD wire key keeps the original Schema.org camelCase" do
      descriptor = Generator.descriptor(%{"@id" => "schema:dateModified", "rdfs:comment" => "x"})
      assert descriptor.field == :date_modified
      assert descriptor.func == "date_modified"
      assert descriptor.json_key == "dateModified"
    end
  end

  describe "comment_text/1 — HTML/wiki markup cleaning" do
    test "converts links, code, breaks and [[refs]] to Markdown and strips stray tags" do
      raw =
        ~s(<p>See <a href="https://x.com">the site</a> and <code>Foo</code>.</p>\n\n<p>Uses [[name]].)

      cleaned = Generator.comment_text(raw)

      assert cleaned =~ "[the site](https://x.com)"
      assert cleaned =~ "`Foo`"
      assert cleaned =~ "`name`"
      # no raw HTML tags survive (the unbalanced <p> that broke ExDoc is gone)
      refute cleaned =~ ~r/<[^>]+>/
      refute cleaned =~ "[["
    end

    test "turns escaped line breaks into real ones" do
      assert Generator.comment_text("One.\\n\\n* two") == "One.\n\n* two"
    end

    test "removes indentation, which Markdown would show as a code block" do
      assert Generator.comment_text("One\n    \ttwo.\n\n      Three.") == "One\ntwo.\n\nThree."
    end

    test "decodes HTML entities" do
      assert Generator.comment_text("&quot;a&quot;&#x2014;b") == ~s("a"—b)
    end

    test "makes links to schema.org pages absolute" do
      assert Generator.comment_text(~s(See <a href="/docs/hotels.html">hotels</a>)) ==
               "See [hotels](https://schema.org/docs/hotels.html)"

      assert Generator.comment_text("See [notes](/docs/datamodel.html#identifierBg)") ==
               "See [notes](https://schema.org/docs/datamodel.html#identifierBg)"
    end

    test "normalises through the @value and list shapes too" do
      assert Generator.comment_text(%{"@value" => "<p>hi</p>"}) == "hi"
      assert Generator.comment_text([%{"@value" => "<br/>x"}, "ignored"]) == "x"
      assert Generator.comment_text(nil) == ""
    end
  end

  describe "enumeration values" do
    setup do
      nodes = [
        class("schema:Enumeration"),
        class("schema:ItemAvailability", %{
          "rdfs:subClassOf" => %{"@id" => "schema:Enumeration"}
        }),
        class("schema:DeliveryAvailability", %{
          "rdfs:subClassOf" => %{"@id" => "schema:ItemAvailability"}
        }),
        class("schema:Thing"),
        %{
          "@id" => "schema:Tomorrow",
          "@type" => "schema:DeliveryAvailability",
          "rdfs:comment" => "Delivered tomorrow."
        },
        %{
          "@id" => "schema:InStock",
          "@type" => "schema:ItemAvailability",
          "rdfs:comment" => "The item is in stock."
        },
        %{
          "@id" => "schema:Available",
          "@type" => "schema:ItemAvailability",
          "rdfs:comment" => "Old name.",
          "schema:supersededBy" => %{"@id" => "schema:InStock"}
        },
        %{"@id" => "schema:NotAnEnumValue", "@type" => "schema:Thing"}
      ]

      specs = Generator.build_modules(%{"@graph" => nodes})
      %{specs: Map.new(specs, &{&1.module_name, &1})}
    end

    test "belong to their enumeration, sorted by name", %{specs: specs} do
      assert specs["ItemAvailability"].values == [
               %{
                 name: "available",
                 url: "https://schema.org/Available",
                 doc: "Old name.\n\nSuperseded by `SchemaOrg.ItemAvailability.in_stock/0`."
               },
               %{
                 name: "in_stock",
                 url: "https://schema.org/InStock",
                 doc: "The item is in stock."
               }
             ]
    end

    test "are collected for indirect subclasses of Enumeration too", %{specs: specs} do
      assert [%{name: "tomorrow"}] = specs["DeliveryAvailability"].values
    end

    test "are only collected for enumerations", %{specs: specs} do
      assert specs["Thing"].values == []
    end

    test "are explained in the moduledoc with a current value", %{specs: specs} do
      assert specs["ItemAvailability"].moduledoc =~ "`SchemaOrg.ItemAvailability.in_stock/0`"
      refute specs["Thing"].moduledoc =~ "/0"
    end

    test "are not recommended when all of them are superseded" do
      nodes = [
        class("schema:Size", %{"rdfs:subClassOf" => %{"@id" => "schema:Enumeration"}}),
        %{
          "@id" => "schema:Big",
          "@type" => "schema:Size",
          "schema:supersededBy" => %{"@id" => "schema:Large"}
        }
      ]

      assert [%{moduledoc: "", values: [%{name: "big"}]}] =
               Generator.build_modules(%{"@graph" => nodes})
    end

    test "raise when they would define the same function twice" do
      enumeration =
        class("schema:Size", %{"rdfs:subClassOf" => %{"@id" => "schema:Enumeration"}})

      for ids <- [["schema:New"], ["schema:XLarge", "schema:xLarge"]] do
        nodes = [enumeration | Enum.map(ids, &%{"@id" => &1, "@type" => "schema:Size"})]

        assert_raise RuntimeError, ~r/SchemaOrg.Size/, fn ->
          Generator.build_modules(%{"@graph" => nodes})
        end
      end
    end

    test "become functions returning the URL", %{specs: specs} do
      template = File.read!("priv/templates/type.ex.eex")
      source = Generator.render_module(template, specs["ItemAvailability"])

      assert source =~ ~s(def in_stock, do: "https://schema.org/InStock")
    end
  end

  describe "metadata for the checked constructors" do
    setup do
      nodes = [
        class("schema:Thing"),
        class("schema:Intangible", %{"rdfs:subClassOf" => %{"@id" => "schema:Thing"}}),
        class("schema:3DOffer", %{
          "rdfs:subClassOf" => [%{"@id" => "schema:Intangible"}, %{"@id" => "bibo:Offer"}]
        }),
        class("schema:Text", %{"@type" => ["schema:DataType", "rdfs:Class"]}),
        class("schema:Spoken", %{"rdfs:subClassOf" => %{"@id" => "schema:Text"}}),
        property("schema:phoneticText", "schema:Spoken"),
        "schema:mainOffer"
        |> property("schema:Thing")
        |> Map.put("schema:rangeIncludes", [
          %{"@id" => "schema:Text"},
          %{"@id" => "schema:Thing"},
          %{"@id" => "schema:3DOffer"}
        ]),
        property("bibo:isbn", "schema:Thing")
      ]

      graph = %{"@graph" => nodes}
      %{graph: graph, specs: Generator.build_modules(graph)}
    end

    test "ancestors are the type itself, then its superclasses", %{specs: specs} do
      ancestors = Map.new(specs, &{&1.module_name, &1.ancestors})

      assert ancestors["Thing"] == [SchemaOrg.Thing]

      assert ancestors["Type3DOffer"] ==
               [SchemaOrg.Type3DOffer, SchemaOrg.Intangible, SchemaOrg.Thing]
    end

    test "a data type without a module is an ancestor by its name", %{specs: specs} do
      assert Enum.find(specs, &(&1.module_name == "Spoken")).ancestors ==
               [SchemaOrg.Spoken, "text"]
    end

    test "expected types list modules first, then data types", %{graph: graph, specs: specs} do
      assert Generator.expected_types(graph, specs) == %{
               "mainOffer" => [SchemaOrg.Type3DOffer, SchemaOrg.Thing, "text"],
               "phoneticText" => []
             }
    end

    test "the expected types become a generated module", %{graph: graph, specs: specs} do
      source = graph |> Generator.expected_types(specs) |> Generator.render_expected_types()

      assert Generator.generated?(source)
      assert source =~ "defmodule SchemaOrg.ExpectedTypes do"
      assert source =~ ~s("mainOffer" => [SchemaOrg.Type3DOffer, SchemaOrg.Thing, "text"])
      assert {:ok, _} = Code.string_to_quoted(source)
    end
  end

  describe "moduledoc" do
    setup do
      nodes = [
        class("schema:Thing", %{"rdfs:comment" => "The most generic type."}),
        class("schema:Text", %{"@type" => ["schema:DataType", "rdfs:Class"]}),
        class("schema:Season", %{
          "rdfs:comment" => "Old.",
          "schema:supersededBy" => %{"@id" => "schema:Thing"}
        }),
        "schema:owner"
        |> property("schema:Thing")
        |> Map.put("schema:rangeIncludes", [%{"@id" => "schema:Thing"}, %{"@id" => "schema:Text"}]),
        "schema:owners"
        |> property("schema:Thing")
        |> Map.merge(%{
          "schema:rangeIncludes" => %{"@id" => "schema:Text"},
          "schema:supersededBy" => %{"@id" => "schema:owner"}
        }),
        property("schema:vague", "schema:Thing"),
        "schema:link"
        |> property("schema:Season")
        |> Map.merge(%{
          "schema:rangeIncludes" => [
            %{"@id" => "schema:URL"},
            %{"@id" => "schema:CssSelectorType"}
          ],
          "schema:supersededBy" => %{"@id" => "schema:owner"}
        })
      ]

      specs = Generator.build_modules(%{"@graph" => nodes})
      %{docs: Map.new(specs, &{&1.module_name, &1.moduledoc})}
    end

    test "lists each property with its expected types", %{docs: docs} do
      assert docs["Thing"] == """
             The most generic type.

             ## Properties

             * `:owner` - `SchemaOrg.Thing` or text
             * `:owners` - text. Superseded by `:owner`.
             * `:vague` - not specified\
             """
    end

    test "names the replacement of a superseded type", %{docs: docs} do
      assert docs["Season"] =~ "Old.\n\n**Superseded** by `SchemaOrg.Thing`."
    end

    test "names the last replacement when that one is superseded too" do
      superseded = fn id, by ->
        id |> property("schema:Thing") |> Map.put("schema:supersededBy", %{"@id" => by})
      end

      nodes = [
        class("schema:Thing"),
        superseded.("schema:area", "schema:serviceArea"),
        superseded.("schema:serviceArea", "schema:areaServed"),
        property("schema:areaServed", "schema:Thing"),
        superseded.("schema:loopA", "schema:loopB"),
        superseded.("schema:loopB", "schema:loopA")
      ]

      [%{moduledoc: doc}] = Generator.build_modules(%{"@graph" => nodes})
      assert doc =~ "`:area` - not specified. Superseded by `:area_served`."
    end

    test "names the type of a replacement that the type itself does not have", %{docs: docs} do
      assert docs["Season"] =~
               "* `:link` - CSS selector or URL. Superseded by `:owner` of `SchemaOrg.Thing`."
    end
  end

  describe "render_module/2 — EEx generation" do
    setup do
      template = File.read!("priv/templates/type.ex.eex")
      specs = Generator.build_modules(@graph)
      %{template: template, product: Enum.find(specs, &(&1.module_name == "Product"))}
    end

    test "emits a plain struct (no setters), constructor and the runtime metadata",
         %{template: template, product: product} do
      source = Generator.render_module(template, product)

      assert source =~ "defmodule SchemaOrg.Product do"
      assert source =~ "def new(attrs \\\\ [])"
      assert source =~ "ancestors: [SchemaOrg.Product, SchemaOrg.Thing]"
      assert source =~ "Every type also has the fields `:id`, `:inputs` and `:outputs`"
      assert source =~ ":name"
      assert source =~ ":offers"
      assert source =~ ~s(type: "Product")
      # camelCase JSON key is preserved in the field→key map
      assert source =~ ~s(name: "name")
      # ADR-002: per-property setter functions are no longer generated
      refute source =~ "= thing, value"
    end

    test "the generated source is valid, parseable Elixir", %{
      template: template,
      product: product
    } do
      source = Generator.render_module(template, product)
      assert {:ok, _ast} = Code.string_to_quoted(source)
    end

    test "raises when a comment would end the moduledoc early", %{
      template: template,
      product: product
    } do
      spec = %{product | moduledoc: ~s|Text\n"""\nIO.puts("injected")|}

      assert_raise RuntimeError, ~r/SchemaOrg.Product/, fn ->
        Generator.render_module(template, spec)
      end
    end
  end
end
