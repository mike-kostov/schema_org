# ADR-005: Check Nested Types When the Constructor Is Called

## Status
Accepted

## Date
2026-12-22

## Context

A struct field accepts any value, so `%Product{offers: %Person{}}` compiles and produces
markup that search engines ignore. Schema.org names the types each property expects, and we
want to report a mismatch.

Elixir 1.20 infers types from patterns and guards. A constructor with a guard such as
`is_struct(offers, Offer)` therefore makes the compiler warn about a wrong struct. That
would be the earliest possible feedback, so we measured it.

Measured with `mix run bench/constructor_designs.exs` on Elixir 1.20.5, OTP 29 and 14 cores:

| Design | CPU time | Compiled size | What it checks |
|---|---|---|---|
| Struct only, no check | 14 s | 21.3 MB | nothing |
| Run-time check, all types | 14 s | 21.9 MB | every property, also in lists |
| Guards, all types | 225 s | 101.5 MB | not `brand`, not lists |
| Guards, 26 types Google documents | 13 s (1 s without) | 4.8 MB (1.1 MB without) | not `brand`, not lists |

Guards are expensive because of inheritance. `brand` accepts an `Organization`, so its
guard must name about 170 modules, and every type with the field repeats them. The guards
measured here already leave out properties with more than ten accepted types. This is the
problem that [ADR-002](ADR-002-struct-literal-api-over-pipe-setters.md) solved for setters.

Guards also have gaps:

- The compiler does not see a wrong struct inside a list, even if the constructor checks
  every item. Lists are common (`offers: [...]`).
- They do not work through a keyword list, the usual way to call a constructor.
- The warnings print whole structs and can be hundreds of lines long.

## Decision

`new/1` of every generated type takes a keyword list or map and checks nested structs when
it is called. It raises an `ArgumentError` that names the property, the expected types and
the type it got.

- **Data:** each type module lists its ancestors. `SchemaOrg.ExpectedTypes` holds the
  expected types of each property once, because a copy in every type would be large.
- **Rules:** a struct passes if the expected types include its type or one of its ancestors.
  A `Role` always passes, and a `MultiType` passes if one of its types does. Lists and
  nested structs are checked too.
- **Not checked:** strings, numbers, booleans, dates and plain maps. Schema.org documents
  that text may appear where a type is expected. `:id`, `:inputs` and `:outputs` are
  checked when the node is serialised.
- **Opt-in:** struct literals stay supported and unchecked.

The way types are nested in Schema.org's own examples, 935 distinct combinations, raises no
errors. A call costs about 3 µs for a product with two offers.

## Alternatives Considered

### Guards on every type
- Pros: feedback at compile time.
- Cons: 16 times the CPU time and more than four times the size, for every application that
  uses the library. Gaps for `brand` and lists.
- Rejected.

### Guards on the types Google documents
- Pros: affordable.
- Cons: the same gaps, and two sets of rules: some types would warn and others not.
- Rejected.

### Check when serialising
- Pros: also covers struct literals.
- Cons: turns accepted markup into an error for existing users, and reports the mistake far
  from where it was made.
- Rejected.

## Consequences

- A mistake surfaces when the code runs, for example in a test, and not at compile time.
- `test/schema_org/compiler_assumptions_test.exs` fails when the compiler starts to see
  what it cannot see today, or when the compiled library exceeds 25 MB.
- `test/schema_org/constructor_test.exs` covers the rules.

## When to Revisit

- An assumption test fails.
- Elixir releases typed struct definitions. No test can notice that, because we would have
  to opt in. The data from this decision could then generate the field types.
