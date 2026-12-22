# Run by CI against a build compiled with `--no-optional-deps`, because `mix test`
# cannot leave out optional dependencies:
#
#     MIX_ENV=prod mix compile --no-optional-deps
#     elixir -pa "_build/prod/lib/*/ebin" test/support/without_phoenix.exs

for module <- [Phoenix.Component, SchemaOrg.HTML] do
  if Code.ensure_loaded?(module), do: raise("#{inspect(module)} should not be available")
end

tag = SchemaOrg.to_script_tag(struct!(SchemaOrg.Product, name: "Chair"))

expected =
  ~S(<script type="application/ld+json">) <>
    ~S({"@context":"https:\/\/schema.org","@type":"Product","name":"Chair"}</script>)

if tag != expected, do: raise("unexpected output: #{tag}")

IO.puts("Works without Phoenix")
