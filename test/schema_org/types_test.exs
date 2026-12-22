defmodule SchemaOrg.TypesTest do
  use ExUnit.Case, async: true

  # Checks the committed modules in lib/schema_org/types/. The totals belong to the vendored
  # vocabulary, so update them when it changes, after checking the new numbers.

  @modules (for path <- Path.wildcard("lib/schema_org/types/*.ex"),
                Path.basename(path) != "expected_types.ex" do
              [name] =
                Regex.run(~r/^defmodule (\S+) do$/m, File.read!(path), capture: :all_but_first)

              Module.concat([name])
            end)

  defp values(module) do
    for {name, 0} <- module.__info__(:functions),
        name not in [:new, :__struct__, :__schema_org__],
        do: apply(module, name, [])
  end

  test "there is one module per Schema.org type" do
    assert length(@modules) == 922
    assert Enum.all?(@modules, &SchemaOrg.schema_struct?/1)
  end

  test "every type has the fields that are not Schema.org properties" do
    for module <- @modules do
      assert %{id: nil, inputs: nil, outputs: nil} = struct(module),
             "#{inspect(module)} lacks a field"
    end
  end

  test "an enumeration value is its URL" do
    assert SchemaOrg.ItemAvailability.in_stock() == "https://schema.org/InStock"
  end

  test "every enumeration value is present" do
    values = @modules |> Enum.map(&values/1) |> Enum.reject(&(&1 == []))

    assert length(values) == 81
    # One more function than values: Radiography belongs to two enumerations.
    assert values |> List.flatten() |> length() == 545
    assert values |> List.flatten() |> Enum.uniq() |> length() == 544
  end
end
