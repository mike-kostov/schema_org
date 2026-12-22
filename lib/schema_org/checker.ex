defmodule SchemaOrg.Checker do
  @moduledoc false

  # The check behind `new/1` of every generated type. ADR-005 explains why it runs when the
  # constructor is called and not at compile time.

  alias SchemaOrg.{ExpectedTypes, MultiType}

  @doc "Builds a `module` struct from `attrs` and checks it."
  def build!(module, attrs), do: module |> build_struct!(attrs) |> check!()

  # Names the type in the error, which matters when constructors are nested.
  defp build_struct!(module, attrs) do
    struct!(module, attrs)
  rescue
    error in KeyError ->
      message = "#{inspect(module)} has no field #{inspect(error.key)}"
      reraise %{error | message: message}, __STACKTRACE__
  end

  defp check!(%module{} = thing) do
    json_keys = module.__schema_org__().json_keys

    for {field, value} <- Map.from_struct(thing), value != nil, json_key = json_keys[field] do
      expected = Map.fetch!(ExpectedTypes.all(), json_key)
      check_value!(value, expected, module, field)
    end

    thing
  end

  defp check_value!(values, expected, module, field) when is_list(values),
    do: Enum.each(values, &check_value!(&1, expected, module, field))

  defp check_value!(value, expected, module, field) when is_struct(value) do
    nodes = nodes(value)

    if nodes != [] and not Enum.any?(nodes, &fits?(&1, expected)) do
      raise ArgumentError,
            "#{inspect(module)}.#{field} expects #{join(expected, "or")}, got #{name(value)}"
    end

    Enum.each(nodes, &check!/1)
  end

  # Schema.org allows text anywhere, and a plain map can hold any node.
  defp check_value!(_value, _expected, _module, _field), do: :ok

  # The type structs in a value: none in a date or another foreign struct.
  defp nodes(%MultiType{parts: parts}), do: parts
  defp nodes(%module{} = value), do: if(SchemaOrg.schema_struct?(module), do: [value], else: [])

  defp fits?(%module{}, expected) do
    ancestors = module.__schema_org__().ancestors
    # A Role stands in for any value: https://schema.org/docs/roles.html
    SchemaOrg.Role in ancestors or Enum.any?(ancestors, &(&1 in expected))
  end

  defp name(%MultiType{parts: parts}),
    do: "SchemaOrg.MultiType of #{parts |> Enum.map(& &1.__struct__) |> join("and")}"

  defp name(%module{}), do: inspect(module)

  # `types` are modules, or names of data types such as "text".
  defp join(types, word) do
    case Enum.map(types, &if(is_atom(&1), do: inspect(&1), else: &1)) do
      [name] -> name
      names -> Enum.join(Enum.drop(names, -1), ", ") <> " #{word} " <> List.last(names)
    end
  end
end
