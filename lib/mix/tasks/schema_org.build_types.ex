defmodule Mix.Tasks.SchemaOrg.BuildTypes do
  @shortdoc "Maintainer-only: regenerate lib/schema_org/types/ from the Schema.org graph"

  @moduledoc """
  Regenerates the `SchemaOrg.*` type modules from the official Schema.org JSON-LD graph.

  This task is for **library maintainers only**. It is not part of the runtime
  and is not shipped in the Hex package. It reads the vendored graph, maps every
  Property onto the Classes in its `domainIncludes` (plus inherited Classes via
  `subClassOf`), and renders one Elixir module per Class through an EEx template.

      mix schema_org.build_types
      mix schema_org.build_types --file priv/schemaorg-current-https.jsonld --out lib/schema_org/types

  ## Options

    * `--file` - path to the Schema.org JSON-LD graph (default:
      `priv/schemaorg-current-https.jsonld`)
    * `--out`  - output directory for generated modules (default:
      `lib/schema_org/types`)

  Download the graph with:

      curl -L https://schema.org/version/latest/schemaorg-current-https.jsonld \\
        -o priv/schemaorg-current-https.jsonld

  Then set `@vocabulary_version` in `lib/schema_org.ex` to the release you downloaded.
  """

  use Mix.Task

  alias Mix.SchemaOrg.Generator

  @default_file "priv/schemaorg-current-https.jsonld"
  @default_out "lib/schema_org/types"
  @template "priv/templates/type.ex.eex"

  @impl Mix.Task
  def run(argv) do
    {opts, _, _} = OptionParser.parse(argv, strict: [file: :string, out: :string])
    file = opts[:file] || @default_file
    out = opts[:out] || @default_out

    unless File.exists?(file) do
      Mix.raise("""
      Schema.org graph not found at #{file}.

      Download it first:

          curl -L https://schema.org/version/latest/schemaorg-current-https.jsonld \\
            -o #{@default_file}

      Or pass an explicit path with --file.
      """)
    end

    template = File.read!(@template)
    graph = file |> File.read!() |> Jason.decode!()

    File.mkdir_p!(out)

    modules = Generator.build_modules(graph)

    Enum.each(modules, fn mod ->
      source = Generator.render_module(template, mod)
      File.write!(Path.join(out, mod.filename), source)
    end)

    delete_stale(out, MapSet.new(modules, & &1.filename))

    Mix.shell().info("Generated #{length(modules)} type modules into #{out}/")
  end

  # Removes files from earlier runs whose class is no longer generated. Files without the
  # generated header are left alone.
  defp delete_stale(out, current) do
    for filename <- File.ls!(out),
        Path.extname(filename) == ".ex",
        filename not in current,
        path = Path.join(out, filename),
        Generator.generated?(File.read!(path)) do
      File.rm!(path)
    end
  end
end
