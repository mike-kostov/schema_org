defmodule SchemaOrg.ExamplesTest do
  @moduledoc """
  Runs the code in `guides/*.md`, so the guides cannot drift from the library.

  The `elixir` blocks of a guide run in order and share their variables. The value of the
  block before a `json` block must be exactly that JSON.
  """
  use ExUnit.Case, async: true

  @guides Path.wildcard("guides/*.md")

  for path <- @guides do
    test "#{path} shows the exact output of its code" do
      path = unquote(path)
      {outputs, variables} = run(path)

      assert outputs != [], "#{path} has no example with its JSON output"

      for {line, json, value} <- outputs do
        assert Jason.decode!(value) === Jason.decode!(json),
               "the JSON at #{path}:#{line} is not the output of the code before it"
      end

      # The guides use struct literals, which accept any value. The checked constructors
      # show whether the nested types are what Schema.org expects.
      for node <- nodes(variables) do
        fields = node |> Map.from_struct() |> Map.reject(fn {_field, value} -> value == nil end)
        assert node.__struct__.new(fields) == node
      end
    end
  end

  test "every guide is in the docs and in the README" do
    extras = Mix.Project.config()[:docs][:extras]
    readme = File.read!("README.md")

    assert length(@guides) == 12

    for path <- @guides do
      assert path in extras
      assert readme =~ "/blob/main/#{path})"
    end
  end

  test "links between guides lead to existing guides" do
    for path <- @guides, [_, target] <- Regex.scan(~r/\]\(([\w-]+\.md)[)#]/, File.read!(path)) do
      assert File.exists?(Path.join("guides", target)), "#{path} links to #{target}"
    end
  end

  test "to_json_ld/1 wraps a list of nodes in @context + @graph and is decodable" do
    json =
      SchemaOrg.to_json_ld([
        %SchemaOrg.Organization{name: "Acme"},
        %SchemaOrg.WebSite{name: "Acme"}
      ])

    assert Jason.decode!(json) == %{
             "@context" => "https://schema.org",
             "@graph" => [
               %{"@type" => "Organization", "name" => "Acme"},
               %{"@type" => "WebSite", "name" => "Acme"}
             ]
           }
  end

  # Returns `{line, json, value}` for each `json` block, and the values of the variables
  # after each `elixir` block.
  defp run(path) do
    {outputs, value, _binding, variables} =
      path
      |> blocks()
      |> Enum.reduce({[], nil, [], []}, fn
        {"elixir", line, code}, {outputs, value, binding, variables} ->
          refute json?(value), "#{path}:#{line} follows an example without its JSON output"
          {value, binding} = Code.eval_string(code, binding, file: path, line: line)
          {outputs, value, binding, Keyword.values(binding) ++ variables}

        {"json", line, json}, {outputs, value, binding, variables} ->
          {[{line, json, value} | outputs], nil, binding, variables}

        {_language, _line, _code}, acc ->
          acc
      end)

    refute json?(value), "the last example of #{path} has no JSON output"
    {outputs, Enum.uniq(variables)}
  end

  # The fenced blocks as `{language, first line number, code}`.
  defp blocks(path) do
    text = File.read!(path)
    blocks = Regex.scan(~r/^```(\w+)\n(.*?)^```$/ms, text, return: :index)

    assert length(String.split(text, "```")) - 1 == 2 * length(blocks),
           "#{path} has a code block without a language, or with indentation"

    for [{start, _}, {lang_at, lang_length}, {code_at, code_length}] <- blocks do
      line = text |> binary_part(0, start) |> String.split("\n") |> length()
      {binary_part(text, lang_at, lang_length), line + 1, binary_part(text, code_at, code_length)}
    end
  end

  defp json?(value), do: is_binary(value) and String.starts_with?(value, "{")

  # The Schema.org structs in a variable of a guide.
  defp nodes(values) when is_list(values), do: Enum.flat_map(values, &nodes/1)
  defp nodes(%SchemaOrg.MultiType{parts: parts}), do: parts

  defp nodes(%module{} = node) do
    if function_exported?(module, :__schema_org__, 0), do: [node], else: []
  end

  defp nodes(_value), do: []
end
