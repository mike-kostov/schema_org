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
      {outputs, binding} = run(path)

      assert outputs != [], "#{path} has no example with its JSON output"

      for {line, json, value} <- outputs do
        assert Jason.decode!(value) === Jason.decode!(json),
               "the JSON at #{path}:#{line} is not the output of the code before it"
      end

      # The guides use struct literals, which accept any value. The checked constructors
      # show whether the nested types are what Schema.org expects.
      for {_name, value} <- binding, node <- List.wrap(value), checkable?(node) do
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

  # Returns `{line, json, value}` for each `json` block, and the guide's variables.
  defp run(path) do
    {outputs, _value, binding} =
      path
      |> blocks()
      |> Enum.reduce({[], nil, []}, fn
        {"elixir", line, code}, {outputs, _value, binding} ->
          {value, binding} = Code.eval_string(code, binding, file: path, line: line)
          {outputs, value, binding}

        {"json", line, json}, {outputs, value, binding} ->
          {[{line, json, value} | outputs], nil, binding}

        {_language, _line, _code}, acc ->
          acc
      end)

    {outputs, binding}
  end

  # The fenced blocks as `{language, first line number, code}`.
  defp blocks(path) do
    text = File.read!(path)

    for [{start, _}, {lang_at, lang_length}, {code_at, code_length}] <-
          Regex.scan(~r/^```(\w+)\n(.*?)^```$/ms, text, return: :index) do
      line = text |> binary_part(0, start) |> String.split("\n") |> length()
      {binary_part(text, lang_at, lang_length), line + 1, binary_part(text, code_at, code_length)}
    end
  end

  defp checkable?(%module{}),
    do: Code.ensure_loaded?(module) and function_exported?(module, :new, 1)

  defp checkable?(_value), do: false
end
