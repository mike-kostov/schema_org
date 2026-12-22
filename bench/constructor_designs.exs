# Measures what each constructor design costs to compile. ADR-005 records the results.
#
#     mix run bench/constructor_designs.exs
#
# Every design is a copy of lib/schema_org/types/ with a different constructor, compiled by
# a separate `elixirc` in a temporary directory. "Guards on all types" keeps every core busy
# for a while.

defmodule ConstructorDesigns do
  # The types that Google's structured data documentation uses most.
  @google ~w(Article BlogPosting BreadcrumbList Course Dataset DiscussionForumPosting
             EmployerAggregateRating Event ImageObject JobPosting LocalBusiness Movie NewsArticle
             Offer Organization Person Product ProductGroup ProfilePage QAPage Recipe Review
             SoftwareApplication VacationRental VideoObject WebSite)

  # A guard has to name every subclass of the expected types. Properties with more than this
  # many, such as `brand`, are left out.
  @most_subclasses 10

  @constructor ~r/^  @doc "Builds.*?^  def new\(.*?(?=\n\n|\nend)/ms

  def run do
    modules = Enum.filter(Application.spec(:schema_org, :modules), &SchemaOrg.schema_struct?/1)
    context = %{ancestors: Map.new(modules, &{&1, &1.__schema_org__().ancestors})}
    google = Enum.filter(modules, &(&1.__schema_org__().type in @google))

    report("Struct only", modules, &struct_only/1)
    report("Run-time check, all types", modules, & &1.source)
    report("Guards, 26 Google types", google, &guards(&1, context))
    report("Struct only, 26 Google types", google, &struct_only/1)
    report("Guards, all types", modules, &guards(&1, context))
  end

  defp report(name, modules, design) do
    dir =
      Path.join(System.tmp_dir!(), "constructor_designs_#{System.unique_integer([:positive])}")

    File.mkdir_p!(Path.join(dir, "ebin"))

    for module <- modules do
      [_, name] = module |> inspect() |> String.split(".")
      source = File.read!("lib/schema_org/types/#{Macro.underscore(name)}.ex")
      File.write!("#{dir}/#{name}.ex", design.(%{module: module, source: source}))
    end

    shared = ~w(lib/schema_org.ex lib/schema_org/checker.ex lib/schema_org/multi_type.ex
                lib/schema_org/types/expected_types.ex)

    for path <- shared, do: File.cp!(path, Path.join(dir, Path.basename(path)))

    script =
      ~S(TIMEFORMAT="%R %U %S"; time elixirc -pa "$1" -o "$2/ebin" "$2"/*.ex >"$2/log" 2>&1)

    jason = Application.app_dir(:jason, "ebin")
    {output, 0} = System.cmd("bash", ["-c", script, "bash", jason, dir], stderr_to_stdout: true)

    [wall, user, system] = output |> String.split() |> Enum.map(&elem(Float.parse(&1), 0))
    beams = Path.wildcard("#{dir}/ebin/*.beam")
    megabytes = Enum.sum_by(beams, &File.stat!(&1).size) / 1_000_000
    File.rm_rf!(dir)

    IO.puts(
      "#{String.pad_trailing(name, 30)} #{length(modules)} types, #{round(user + system)} s CPU, " <>
        "#{Float.round(wall, 1)} s wall, #{Float.round(megabytes, 1)} MB"
    )
  end

  defp struct_only(%{source: source}),
    do: replace_constructor(source, "  def new, do: %__MODULE__{}")

  defp guards(%{module: module, source: source}, %{ancestors: ancestors}) do
    checks =
      for {field, json_key} <- module.__schema_org__().json_keys,
          expected = SchemaOrg.ExpectedTypes.all()[json_key],
          SchemaOrg.Thing not in expected,
          fitting = for({type, up} <- ancestors, Enum.any?(up, &(&1 in expected)), do: type),
          length(fitting) <= @most_subclasses,
          do: {field, fitting}

    roles = for {type, up} <- ancestors, SchemaOrg.Role in up, do: type
    always = [SchemaOrg.MultiType, Date, Time, DateTime, NaiveDateTime, URI, Duration] ++ roles

    fields = Enum.map_join(checks, ", ", fn {field, _} -> "#{field}: #{field}" end)

    guard =
      Enum.map_join(checks, " and ", fn {field, fitting} ->
        types = inspect(fitting ++ always, limit: :infinity)
        "(not is_struct(#{field}) or :erlang.map_get(:__struct__, #{field}) in #{types})"
      end)

    replace_constructor(source, """
      def new, do: %__MODULE__{}
      def new(%__MODULE__{#{fields}} = thing) when #{if guard == "", do: "true", else: guard}, do: thing
    """)
  end

  defp replace_constructor(source, constructor) do
    true = source =~ @constructor
    String.replace(source, @constructor, fn _ -> constructor end)
  end
end

ConstructorDesigns.run()
