defmodule SchemaOrg.CompilerAssumptionsTest do
  # Not async: the compiler option below is global.
  use ExUnit.Case, async: false

  # The constructors check nested types at run time because of what the compiler could and
  # could not do when ADR-005 was written. These tests notice when that changes.

  @review "The compiler changed. This is not a bug in the library: review the decision in " <>
            "docs/decisions/ADR-005-run-time-checked-constructors.md, then update this test."

  # `mix test` turns signature inference off. Without it the compiler never warns about these
  # calls, and most of the tests below would pass for the wrong reason.
  setup_all do
    before = Code.get_compiler_option(:infer_signatures)
    Code.put_compiler_option(:infer_signatures, [:elixir])
    on_exit(fn -> Code.put_compiler_option(:infer_signatures, before) end)
  end

  # Compiles `body`, which can use three structs and three constructors. Returns the
  # compiler's warnings, and whether the constructor rejects the call when it runs.
  defp compile(body) do
    prefix = "SchemaOrg.Assumption#{System.unique_integer([:positive])}"

    code = """
    defmodule #{prefix}.Offer do
      defstruct [:price]
    end

    defmodule #{prefix}.Person do
      defstruct [:name]
    end

    defmodule #{prefix}.Product do
      alias #{prefix}.Offer

      defstruct [:offers]

      def guarded(%__MODULE__{offers: offers} = product)
          when is_nil(offers) or is_struct(offers, Offer),
          do: product

      def guarded_list(%__MODULE__{offers: offers} = product) do
        :ok = check_all(offers)
        product
      end

      defp check_all([]), do: :ok
      defp check_all([%Offer{} | rest]), do: check_all(rest)

      def from_keywords(attrs), do: Enum.reduce(attrs, %__MODULE__{}, &put/2)

      defp put({:offers, %Offer{} = offer}, product), do: %{product | offers: offer}
    end

    defmodule #{prefix}.Caller do
      alias #{prefix}.{Offer, Person, Product}

      def run, do: #{body}
      def aliases, do: [Offer, Person, Product]
    end
    """

    {_, diagnostics} = Code.with_diagnostics(fn -> Code.compile_string(code) end)

    rejected? =
      try do
        Module.concat([prefix, "Caller"]).run()
        false
      rescue
        FunctionClauseError -> true
      end

    %{warnings: Enum.map(diagnostics, & &1.message), rejected?: rejected?}
  end

  test "a guarded constructor warns on the wrong struct" do
    result = compile("Product.guarded(%Product{offers: %Person{}})")

    assert result.rejected?
    assert length(result.warnings) == 1, @review
    assert hd(result.warnings) =~ "incompatible types", @review
  end

  test "a guarded constructor accepts the right struct silently" do
    result = compile("Product.guarded(%Product{offers: %Offer{}})")
    assert result == %{warnings: [], rejected?: false}, @review
  end

  # In the next two the call is just as wrong, but the compiler does not see it.

  test "a constructor that checks a list does not warn on a wrong struct in it" do
    result = compile("Product.guarded_list(%Product{offers: [%Offer{}, %Person{}]})")

    assert result.rejected?
    assert result.warnings == [], @review
  end

  test "a keyword constructor does not warn on the wrong struct" do
    result = compile("Product.from_keywords(offers: %Person{})")

    assert result.rejected?
    assert result.warnings == [], @review
  end

  test "the compiled library stays under 25 MB" do
    bytes =
      :schema_org
      |> Application.app_dir("ebin/*.beam")
      |> Path.wildcard()
      |> Enum.sum_by(&File.stat!(&1).size)

    assert bytes < 25_000_000,
           "The compiled library is #{bytes} bytes. Guards on every type came to about 100 MB: " <>
             "see docs/decisions/ADR-005-run-time-checked-constructors.md before raising the limit."
  end
end
