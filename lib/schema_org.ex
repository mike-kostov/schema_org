defmodule SchemaOrg do
  @moduledoc """
  Strictly-typed builder for Schema.org JSON-LD.

  Each Schema.org Class is a generated struct module under `SchemaOrg.*`
  (e.g. `SchemaOrg.Product`, `SchemaOrg.Offer`). Build a graph with ordinary
  struct literals — your editor auto-completes the valid fields and the compiler
  rejects the rest — then serialise it with `to_json_ld/1`.

      %SchemaOrg.Product{
        name: "MacBook Pro",
        offers: %SchemaOrg.Offer{price: 1999.0}
      }
      |> SchemaOrg.to_map()
      #=> %{
      #     "@type" => "Product",
      #     "name" => "MacBook Pro",
      #     "offers" => %{"@type" => "Offer", "price" => 1999.0}
      #   }

  A property field is untyped, so it accepts Schema.org's loose value model
  directly: a scalar or a nested struct (`brand: "Apple"` or
  `brand: %SchemaOrg.Brand{}`), and a single value or a list
  (`offers: %SchemaOrg.Offer{}` or `offers: [%SchemaOrg.Offer{}, ...]`).

  ## Checked constructors

  A struct literal accepts any value. `new/1` of each type also checks that nested structs
  are of a type that Schema.org expects:

      SchemaOrg.Product.new(name: "Chair", offers: %SchemaOrg.Person{})
      ** (ArgumentError) SchemaOrg.Product.offers expects SchemaOrg.Demand or
         SchemaOrg.Offer, got SchemaOrg.Person

  Subclasses of an expected type are accepted, and so is any `SchemaOrg.Role`. A node from
  `multi_type/1` passes if one of its types does. Lists and structs nested deeper are
  checked too. Strings, numbers, booleans, dates and plain maps always pass, because
  Schema.org allows text where it expects a type. A field that the type does not have
  raises a `KeyError`.

  `:id`, `:inputs` and `:outputs` are checked later, when the node is serialised.

  ## Multiple top-level nodes (`@graph`)

  Pass a **list** of structs to describe several independent nodes in one
  document (e.g. a landing page's `Organization`, `WebSite`, and
  `BreadcrumbList`). They are emitted under a single top-level `@graph`:

      [%SchemaOrg.Organization{name: "Acme"}, %SchemaOrg.WebSite{name: "Acme"}]
      |> SchemaOrg.to_json_ld()
      #=> {"@context":"https://schema.org","@graph":[{...},{...}]}

  ## Identifying and referring to nodes

  Every type has an `:id` field, which becomes the JSON-LD `@id`. Describe an entity once and
  point to it with `ref/1`:

      org = %SchemaOrg.Organization{id: "https://example.com/#org", name: "Acme"}
      site = %SchemaOrg.WebSite{name: "Acme", publisher: SchemaOrg.ref(org)}

      SchemaOrg.to_json_ld([org, site])

  ## Nodes with several types

  `multi_type/1` combines structs into one node, for example a hotel room that is also a
  product: `"@type": ["HotelRoom", "Product"]`.

  ## Action inputs and outputs

  The `:inputs` and `:outputs` fields of every type hold Schema.org's
  [action annotations](https://schema.org/docs/actions.html#part-4), which are keys such as
  `startOffset-input`. Name the property by its field:

      %SchemaOrg.SeekToAction{
        target: "https://example.com/watch?t={seek_to_second_number}",
        inputs: [start_offset: "required name=seek_to_second_number"]
      }

  A value is a string or a `SchemaOrg.PropertyValueSpecification`.

  ## Embedding in a page

  `to_script_tag/1` returns an HTML-safe `<script type="application/ld+json">`
  tag. In Phoenix, `SchemaOrg.HTML.json_ld/1` is a function component wrapping it
  (compiled only when `:phoenix_live_view` is available).
  """

  alias SchemaOrg.MultiType

  @context "https://schema.org"

  # The release of priv/schemaorg-current-https.jsonld. Update both together.
  @vocabulary_version "30.1"

  @doc """
  The Schema.org release the generated types come from.

      iex> SchemaOrg.vocabulary_version()
      "30.1"
  """
  @spec vocabulary_version() :: String.t()
  def vocabulary_version, do: @vocabulary_version

  @doc """
  Serialises a generated SchemaOrg struct (or a list of them) into a JSON-LD string.

  Adds the top-level `@context`, recurses into nested structs, drops unset
  (`nil`) properties, and re-keys each field to its Schema.org camelCase name.
  A list of structs is wrapped in a top-level `@graph` array.

  A property value can be a struct, a plain map, a string, a number, a boolean, a date or
  time, a `URI`, a `Duration`, or a list of these. `nil` items in lists are dropped.
  """
  @spec to_json_ld(struct() | [struct()]) :: String.t()
  def to_json_ld(thing) do
    thing |> document_map() |> Jason.encode!()
  end

  @doc ~S'''
  Renders a struct (or list of structs) as a complete, HTML-safe
  `<script type="application/ld+json">` tag, ready to drop into a page `<head>`.

  The JSON is encoded with `escape: :html_safe`, so a value containing
  `</script>` (or `<!--`) cannot break out of the tag — the `<` is emitted as a
  `<` escape, which a JSON-LD parser reads back as `<`.

  The tag needs no nonce: a Content Security Policy applies only to scripts that run, and
  browsers treat JSON-LD as data.

  Returns a plain string. In a Phoenix/HEEx template wrap it with
  `Phoenix.HTML.raw/1`, or use the `SchemaOrg.HTML.json_ld/1` component:

      <%= Phoenix.HTML.raw(SchemaOrg.to_script_tag(@product)) %>
  '''
  @spec to_script_tag(struct() | [struct()]) :: String.t()
  def to_script_tag(thing) do
    json = thing |> document_map() |> Jason.encode!(escape: :html_safe)
    ~s(<script type="application/ld+json">) <> json <> ~s(</script>)
  end

  # The full JSON-LD document map: the node(s) plus the top-level @context.
  defp document_map(thing) do
    thing
    |> to_map()
    |> Map.put("@context", @context)
  end

  @doc """
  Like `to_json_ld/1` but returns the bare JSON-LD map (no `@context`, not encoded).

  Useful for embedding inside a larger document or for assertions in tests. A
  list of structs returns `%{"@graph" => [...]}`.
  """
  @spec to_map(struct() | [struct()]) :: map()
  def to_map(nodes) when is_list(nodes) do
    %{"@graph" => for(node <- nodes, node != nil, do: to_map(node))}
  end

  def to_map(%MultiType{parts: []}),
    do: raise(ArgumentError, "a multi-type node needs at least one part")

  def to_map(%MultiType{parts: parts}) do
    parts
    |> Enum.map(fn part ->
      check_schema_struct!(part)
      Map.update!(to_map(part), "@type", &[&1])
    end)
    |> Enum.reduce(fn node, merged -> Map.merge(merged, node, &merge_values/3) end)
  end

  # No clause for other values: without one, the compiler warns about calls such as
  # `to_map(nil)`.
  def to_map(%mod{} = thing) do
    check_schema_struct!(thing)
    %{type: type, json_keys: json_keys} = mod.__schema_org__()

    for {field, value} <- Map.from_struct(thing),
        value != nil,
        entry <- entries(field, value, mod, json_keys),
        into: %{"@type" => type},
        do: entry
  end

  defp entries(:id, id, mod, _json_keys), do: [{"@id", encode_id(id, mod)}]
  defp entries(:inputs, inputs, mod, keys), do: annotations(:inputs, inputs, "-input", mod, keys)

  defp entries(:outputs, outputs, mod, keys),
    do: annotations(:outputs, outputs, "-output", mod, keys)

  defp entries(field, value, _mod, json_keys),
    do: [{Map.fetch!(json_keys, field), encode_value(value)}]

  defp encode_id(id, _mod) when is_binary(id), do: id
  defp encode_id(%URI{} = uri, _mod), do: URI.to_string(uri)

  defp encode_id(id, mod) do
    raise ArgumentError,
          "the :id of #{inspect(mod)} must be a string or a URI, got: #{inspect(id)}"
  end

  # Checks every entry, because a dropped one would go unnoticed.
  defp annotations(field, annotations, suffix, mod, json_keys) do
    pairs = if is_non_struct_map(annotations), do: annotations, else: List.wrap(annotations)

    Enum.flat_map(pairs, fn
      {property, _value} when not is_map_key(json_keys, property) ->
        raise ArgumentError,
              "#{inspect(mod)} has no property #{inspect(property)}, given in :#{field}"

      {_property, nil} ->
        []

      {property, value}
      when is_binary(value) or is_struct(value, SchemaOrg.PropertyValueSpecification) ->
        [{json_keys[property] <> suffix, encode_value(value)}]

      other ->
        raise ArgumentError,
              "#{inspect(mod)} got #{inspect(other)} in :#{field}, expected a property with " <>
                "a string or a SchemaOrg.PropertyValueSpecification, " <>
                ~s(such as [url: "required"])
    end)
  end

  defp encode_value(list) when is_list(list),
    do: for(value <- list, value != nil, do: encode_value(value))

  defp encode_value(%URI{} = uri), do: URI.to_string(uri)
  defp encode_value(%Duration{} = duration), do: Duration.to_iso8601(duration)

  defp encode_value(%MultiType{} = multi_type), do: to_map(multi_type)

  # Other structs, such as dates, are left to Jason.
  defp encode_value(%mod{} = value), do: if(schema_struct?(mod), do: to_map(value), else: value)

  defp encode_value(%{} = map),
    do: Map.new(map, fn {key, value} -> {key, encode_value(value)} end)

  defp encode_value(value), do: value

  defp merge_values("@type", types, more), do: Enum.uniq(types ++ more)
  defp merge_values(_key, value, other) when value == other, do: value

  defp merge_values(key, value, other) do
    raise ArgumentError,
          "the parts of a multi-type node disagree on #{inspect(key)}: " <>
            "#{inspect(value)} and #{inspect(other)}"
  end

  @doc """
  Combines structs into one node with several types.

  Schema.org has nodes that are two things at once, such as a hotel room that is also a
  product for sale. Set each property on a part whose type has it:

      iex> room =
      ...>   SchemaOrg.multi_type([
      ...>     %SchemaOrg.HotelRoom{name: "Suite"},
      ...>     %SchemaOrg.Product{sku: "42"}
      ...>   ])
      iex> SchemaOrg.to_map(room)
      %{"@type" => ["HotelRoom", "Product"], "name" => "Suite", "sku" => "42"}

  Use the result anywhere a type struct is accepted, except as a part of another one.
  Raises an `ArgumentError` if two parts set the same property to different values.
  """
  @spec multi_type([struct(), ...]) :: MultiType.t()
  def multi_type(parts) when is_list(parts) do
    multi_type = %MultiType{parts: parts}
    # Report a mistake here, and not later when the node is serialised.
    to_map(multi_type)
    multi_type
  end

  @doc """
  Returns a reference to a node: `%{"@id" => id}`.

  Takes the id itself, as a string or a `URI`, or a struct whose `:id` is set. Use it to
  describe an entity once and point to it from other nodes. The entity can also be on another
  page.

      iex> org = %SchemaOrg.Organization{id: "https://example.com/#org", name: "Acme"}
      iex> SchemaOrg.ref(org)
      %{"@id" => "https://example.com/#org"}

  Raises an `ArgumentError` if the struct has no `:id`.
  """
  @spec ref(String.t() | URI.t() | struct()) :: %{String.t() => String.t()}
  def ref(id) when is_binary(id), do: %{"@id" => id}
  def ref(%URI{} = uri), do: %{"@id" => URI.to_string(uri)}

  def ref(%MultiType{} = multi_type) do
    case to_map(multi_type) do
      %{"@id" => id} -> %{"@id" => id}
      _ -> raise ArgumentError, "SchemaOrg.MultiType has no :id to refer to"
    end
  end

  def ref(%mod{} = thing) do
    check_schema_struct!(thing)

    case thing do
      %{id: nil} -> raise ArgumentError, "#{inspect(mod)} has no :id to refer to"
      %{id: id} -> %{"@id" => encode_id(id, mod)}
    end
  end

  @doc """
  Builds a `SchemaOrg.BreadcrumbList` from the entries of a breadcrumb trail.

  Each entry is a `{name, url}` tuple, starting with the top page. Use absolute URLs. The
  last entry, the current page, can be just a name: Google then uses the URL of the page
  itself.

      SchemaOrg.breadcrumbs([
        {"Home", "https://example.com"},
        {"Books", "https://example.com/books"},
        "Ann Leckie"
      ])

  The positions are filled in. Google shows breadcrumbs only for
  [at least two entries](https://developers.google.com/search/docs/appearance/structured-data/breadcrumb).
  Raises an `ArgumentError` if an entry before the last has no URL.
  """
  @spec breadcrumbs([{String.t(), String.t() | URI.t() | nil} | String.t()]) :: struct()
  def breadcrumbs(entries) when is_list(entries) do
    last = length(entries)

    items =
      for {entry, position} <- Enum.with_index(entries, 1) do
        {name, url} = breadcrumb(entry)

        if url == nil and position != last do
          raise ArgumentError,
                "only the last breadcrumb may omit its URL, got: #{inspect(entry)}"
        end

        SchemaOrg.ListItem.new(position: position, name: name, item: url)
      end

    SchemaOrg.BreadcrumbList.new(item_list_element: items)
  end

  defp breadcrumb(name) when is_binary(name), do: {name, nil}

  defp breadcrumb({name, url})
       when is_binary(name) and url != "" and
              (is_binary(url) or is_struct(url, URI) or is_nil(url)),
       do: {name, url}

  defp breadcrumb(entry) do
    raise ArgumentError,
          ~s(expected a breadcrumb such as {"Home", "https://example.com"}, got: ) <>
            inspect(entry)
  end

  defp check_schema_struct!(thing) do
    if not (is_struct(thing) and schema_struct?(thing.__struct__)) do
      raise ArgumentError,
            "expected a SchemaOrg type such as %SchemaOrg.Product{}, got: #{inspect(thing)}"
    end
  end

  @doc """
  Returns `true` if `module` is a generated SchemaOrg type module.
  """
  @spec schema_struct?(module()) :: boolean()
  def schema_struct?(module) do
    Code.ensure_loaded?(module) and function_exported?(module, :__schema_org__, 0)
  end
end
