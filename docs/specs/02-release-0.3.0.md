# Spec: Release 0.3.0

**Status:** Implemented
**Last updated:** 2026-12-22
**Plan:** [`docs/plans/02-release-0.3.0.md`](../plans/02-release-0.3.0.md)
**Related ADRs:** builds on [ADR-001](../decisions/ADR-001-build-time-codegen-committed-artifacts.md),
[ADR-002](../decisions/ADR-002-struct-literal-api-over-pipe-setters.md) and
[ADR-003](../decisions/ADR-003-multi-node-graph-serialisation.md); adds ADR-005 to ADR-007 (see [Decisions to record](#decisions-to-record))

---

## Objective

Ship one release that makes the library correct, current and able to express the
structured data Google documents today. A developer should be able to:

- link nodes by `@id`, give a node several types, and annotate actions;
- find out immediately when a property holds the wrong kind of node;
- copy guide examples that follow current Google guidance.

This is a breaking release (see [Breaking changes](#breaking-changes)).

## Decisions already made

| Decision | Choice |
|---|---|
| Releases | Everything goes into one 0.3.0 |
| Elixir | Raise the minimum; follow the latest patched release |
| FAQ and sitelinks examples | Keep, with a disclaimer that Google no longer shows them |
| `@id`, multiple types, action annotations | In scope |
| Constructor checks | At run time only; no compile-time guards, to avoid bloat |
| New guides | The seven topics and the checklist in [section 7](#7-guides) |

---

## 1. Platform and security

- `elixir: "~> 1.20 and >= 1.20.5"`. Plain `~> 1.20` would accept 1.20.0 to
  1.20.4, which lack the 1.20.5 security fixes. 1.21 is allowed when it ships.
- Update `phoenix_live_view` in `mix.lock` to 1.2.18 or later. 1.2.15 has four open
  advisories, and the locked Phoenix and Plug have more, so `mix precommit` fails today.
  `mix hex.audit` passes after the update.
  The optional requirement stays `~> 1.0`, because the app owns that version.
- Remove `:logger` from `extra_applications`; it is not used.
- Add GitHub Actions CI, running on every push and PR and on a weekly schedule, so a
  new advisory is noticed without a commit (GitHub pauses schedules after 60 quiet days;
  Dependabot alerts cover that gap):
  - `mix precommit` on Elixir 1.20.5 or later, with OTP 28 and 29;
  - `mix compile --no-optional-deps --warnings-as-errors`, then a short script that
    renders a product, to prove the library works without Phoenix;
  - `mix schema_org.build_types` followed by `git diff --exit-code`.
- Pin actions by commit SHA and add the `github-actions` ecosystem to Dependabot.

## 2. Generator

- **Vocabulary:** update the vendored graph to Schema.org v30.1 (6 new classes, 17
  new properties, none removed). Expose the version as `SchemaOrg.vocabulary_version/0`.
- **Only Schema.org classes:** keep ids starting with `schema:`. This removes 77
  empty stubs of other vocabularies, such as `SchemaOrg.TypeuneceOffer`.
- **No empty data types:** drop the 17 `DataType` classes without properties (`Text`,
  `Date`, `URL`, …). Their values are plain strings, numbers and dates. Keep
  `PronounceableText`, which has four properties. The dropped classes still count as
  ancestors, so it is accepted wherever `Text` is expected.
- **Result:** 922 modules. Replace "1000+" everywhere with "900+".
- **Stale files:** the task deletes generated files it no longer produces. It only
  touches files in the output directory that carry the generated-file header: it stops
  before writing anything if it would overwrite another file, or if the graph contains
  no Schema.org classes.
- **Name clashes:** the task raises if a class would clash with a hand-written module
  (`HTML`, `MultiType`, `Checker`), or if two terms would get the same file or function
  name.
- **Enumeration values:** each enumeration module gets one function per member, 544
  members in 81 modules:

  ```elixir
  SchemaOrg.ItemAvailability.in_stock()
  #=> "https://schema.org/InStock"
  ```

  A misspelled name is a compiler warning, which a string cannot give.
- **Docs:** list each type's properties with their expected types in its
  `@moduledoc`. Mark superseded types, properties and values and name the replacement,
  with its type if the property belongs to another one. Explain in each enumeration's
  docs how to use its values. Turn relative Schema.org links into absolute ones.
- **Structure:** move the pure graph, naming and rendering functions out of the Mix
  task into `lib/mix/schema_org/generator.ex`. The task keeps arguments and file I/O.

## 3. Node features

Three fields are added to every generated type. No Schema.org property uses these
names, and the generator raises if a future one does.

### `id`

```elixir
org = %SchemaOrg.Organization{id: "https://example.com/#org", name: "Acme"}

[
  org,
  %SchemaOrg.WebSite{
    name: "Acme",
    url: "https://example.com",
    publisher: SchemaOrg.ref(org)
  }
]
```

- `id` is emitted as `@id`.
- `SchemaOrg.ref/1` takes an id string or a struct with an `id`, and returns
  `%{"@id" => id}`. A struct without an `id` raises `ArgumentError`.
- A reference whose target is not in the document is allowed; it may be on another page.

### `inputs` and `outputs`

Schema.org's [action annotations](https://schema.org/docs/actions.html)
(`<property>-input` and `<property>-output`):

```elixir
%SchemaOrg.SeekToAction{
  target: "https://example.com/watch?t={seek_to_second_number}",
  inputs: [start_offset: "required name=seek_to_second_number"]
}
#=> "startOffset-input": "required name=seek_to_second_number"
```

- Keys are the type's own field names. An unknown key raises.
- Values are strings or `%SchemaOrg.PropertyValueSpecification{}`.
- The fields exist on every type, not only on actions, because Schema.org's own
  example annotates an `Order` inside an action's `result`.

### Multiple types

```elixir
SchemaOrg.multi_type([
  %SchemaOrg.HotelRoom{name: "Suite"},
  %SchemaOrg.Product{offers: %SchemaOrg.Offer{price: 100, price_currency: "USD"}}
])
#=> {"@type": ["HotelRoom", "Product"], "name": "Suite", "offers": {...}}
```

- Returns a `%SchemaOrg.MultiType{}`, usable anywhere a node is.
- If two parts set the same property to different values, it raises. Silently keeping
  one would hide a mistake.

## 4. Checked constructors

`new/0` becomes `new/1`, taking a keyword list or map:

```elixir
SchemaOrg.Product.new(name: "Chair", offers: %SchemaOrg.Person{})
** (ArgumentError) SchemaOrg.Product.offers expects SchemaOrg.Demand or
   SchemaOrg.Offer, got SchemaOrg.Person
```

**Rules**

- A generated struct must be of an expected type or one of its subclasses.
- `Role` types are accepted everywhere; a `MultiType` passes if any of its types fits.
- Lists are checked per element, and nested structs are checked recursively.
- `id`, `inputs` and `outputs` are checked when the node is serialised, not here.
- Strings, numbers, booleans, dates and plain maps always pass. Schema.org documents
  that text may appear where a type is expected.
- An unknown field raises `KeyError`.

Struct literals stay supported and unchecked, so the check is opt-in.

**Evidence for the rules:** applied to Schema.org's own v30.1 examples (462 JSON-LD
documents, 1539 typed nested nodes), they raise no false alarms.

**Why at run time**

Elixir 1.20 does infer types from patterns and guards, so guarded constructors give
compile-time warnings. Measured with the prototype on Elixir 1.20.5 with 14 cores
(ADR-005 has the final numbers):

| Design | CPU time | Compiled size | Coverage |
|---|---|---|---|
| Today | 9 s | 19.5 MB | none |
| Run-time check, all types | 7 s | 19.9 MB | every property and list |
| Guards on narrow properties, all types | 222 s | 102 MB | not `brand`, not lists |
| Guards on 26 types Google documents | 11 s on top | 3.9 MB on top | not `brand`, not lists |

The cost comes from inheritance: `brand` accepts `Organization`, so its guard must
name about 170 modules, repeated in every type that has the field. It is the problem
ADR-002 solved for setters. The compiler's warnings are also hundreds of lines long.

The run-time check costs about 3 µs per call. The same metadata can feed typed structs
if Elixir adds them.

## 5. Serialiser

- Convert structs inside plain maps. Today they crash in Jason.
- Encode `URI` and `Duration` as strings.
- Drop `nil` from lists.
- Raise a clear `ArgumentError` for a struct that is not a SchemaOrg type. Today it is
  `function Date.__schema_org__/0 is undefined`.

## 6. Helpers

- `SchemaOrg.breadcrumbs/1` builds a `BreadcrumbList` from `[{"Home", url}, "Pricing"]`.
  Positions are filled in. The last entry may omit its URL, as Google allows.
- No `nonce` option (dropped on 2026-12-22). A Content Security Policy applies only to
  scripts that run, and the
  [HTML standard](https://html.spec.whatwg.org/multipage/scripting.html#prepare-the-script-element)
  stops processing JSON-LD before that check. Chrome does not block it either. The docs
  say so.

---

## 7. Guides

The topics follow Google's structured data gallery. Discussion forum, job posting
and recipe are left for later. Every example stays covered by `test/examples_test.exs`. Google facts carry a link and
the date they were checked.

### Updates

| Guide | Change |
|---|---|
| `ecommerce-product` | Add several images, `gtin`, `item_condition`, `price_valid_until`, shipping details and return policy. Explain product snippets versus merchant listings (merchant listings need a price above zero). Add sale prices and unit prices. |
| `blog-article` | Several authors as separate nodes with `url` or `same_as`; dates with a timezone; images in 16:9, 4:3 and 1:1. Drop the claim that articles are "the most common rich result". |
| `blog-home` | Use `inputs:` for the search action, and add the sitelinks disclaimer. This also fixes the example, which today produces JSON without `@context`. |
| `article-with-video` | Correct the required list: `description` is recommended, not required. Add a timezone to `upload_date`, and key moments with `Clip` or `SeekToAction`. |
| `article-with-audio` | Date and author fixes only. |
| `landing-page` | Link nodes with `id`, use `breadcrumbs/1`, and add the FAQ disclaimer. |
| README | Installation snippet, corrected module list and roadmap, no "FAQ accordions" claim. |

### New

| Guide | Why |
|---|---|
| `organization-and-site-name` | Home-page markup: `WebSite` for the site name, `Organization` or `OnlineStore` with shop-wide return and shipping policies |
| `product-variants` | `ProductGroup` with shared policies linked by `id` |
| `collection-page` | Category pages: `ItemList` of products, for Google's carousel beta in the EEA and South Africa |
| `local-business` | Address, opening hours, most specific subtype |
| `event` | Tickets, time zones, cancelled and moved events |
| `software-app` | Common for Phoenix products; needs a price and a rating or review |
| `profile-page` | Author and creator pages |
| `seo-checklist` | See below |

`seo-checklist` collects the rules that apply everywhere:

- mark up only what readers can see, with the most specific type;
- include every required property;
- Google asks for no special markup for its AI search features;
- how to test: Rich Results Test and Schema Markup Validator;
- a table of features Google has retired.

### Disclaimers

> **Google no longer shows FAQ rich results** (since May 2026). `FAQPage` is still
> valid Schema.org and other consumers may read it, but don't expect a visual result
> in Google Search.

> **Google removed the sitelinks search box** (November 2024). The markup is still
> valid Schema.org, but has no effect in Google Search.

---

## Breaking changes

- Elixir 1.20.5 or later is required.
- 94 modules are removed: 77 foreign stubs and 17 empty data types.
- `to_map/1` drops `nil` list items.

`Product.new()` keeps working.

## Out of scope

- Checking Google's required fields. Google changes them often.
- Checking strings, numbers and other plain values against a property's range.
- Choosing which types to compile. A clean compile takes about 3 s on 14 cores.
- Replacing Jason with Elixir's built-in `JSON`.
- `@reverse`, `@language` and custom contexts.

## Decisions to record

- **ADR-005:** run-time checked constructors, with the measurements and when to revisit them.
- **ADR-006:** `id`, references, multiple types and action annotations.
- **ADR-007:** Elixir version policy: follow the latest patched release.

## Commands

```bash
mix deps.get
mix schema_org.build_types
mix test
mix precommit
```

## Testing strategy

Write the failing test first for each item.

- **Generator:** pure functions against small hand-built graphs: foreign classes, data
  types, enumeration members, superseded terms, name clashes, stale files (in a
  temporary directory).
- **Runtime:** one test per rule in sections 3 to 6, including the error messages.
- **Constructors:** see [Constructor tests](#constructor-tests).
- **Guides:** each documented output is asserted exactly.

### Constructor tests

These record both the rules and the reasons for them, so the design does not have to be
investigated again.

**`test/schema_org/constructor_test.exs`: the rules**

- Hand-written cases with exact error messages: right type, subclass, wrong type, wrong
  type in a list, wrong type in a nested literal, `brand`, `Role`, `MultiType`, string,
  plain map, unknown field.
- Every property of every type accepts each expected type and rejects one that does not
  fit. These are about 119,000 checks in under a second. The test reads the
  same metadata as the constructor, so it proves the check is applied everywhere, not
  that the metadata is right. The hand-written cases and the examples below cover that.
- Official Schema.org examples, kept as a reduced fixture, raise no errors.

**`test/schema_org/compiler_assumptions_test.exs`: the reasons**

Each test compiles a small module and inspects the compiler's warnings:

| Assumption | If the test fails |
|---|---|
| A guarded constructor warns on the wrong struct | Inference changed; review ADR-005 |
| A guarded constructor accepts the right struct silently | Same |
| A constructor that checks a list does not warn on a wrong struct in it | Elixir got better; compile-time checks may now be worth it |
| A keyword constructor does not warn on the wrong struct | Same |

A struct literal is not on the list: any value is valid in an untyped field, so the
compiler can never warn about it and such a test could not fail.

Every failure message names ADR-005 and says it is a prompt to review the decision, not a
bug in the library.

**Size budget:** a test fails if the compiled type modules exceed 25 MB. Guards on every
type came to 102 MB, so adding them back by accident cannot go unnoticed.

Compile time is not asserted, because it varies by machine. ADR-005 records the
measurements and the script that produced them. It also names the one trigger no test can
detect: Elixir releasing typed struct definitions, which we would have to opt into.

## Boundaries

- **Always:** run `mix precommit`; regenerate instead of editing generated files; have a
  fresh reviewer check the change before it lands on `main`.
- **Ask first:** adding a dependency, publishing to Hex, anything beyond this spec.
- **Never:** read the source graph at compile time; make Phoenix a required dependency.

## Success criteria

- [x] `mix precommit` passes on Elixir 1.20.5 or later, and CI is green.
- [x] Regenerating produces no diff; there are 922 type modules, none with a foreign `@type`.
- [x] `Product.new(offers: %Person{})` raises the message above; the official examples pass.
- [x] `id`, `ref/1`, `multi_type/1`, `inputs` and `outputs` produce the JSON shown here.
- [x] Every guide example is tested, and both disclaimers are in place.
- [x] The constructor, compiler-assumption and size-budget tests pass.
- [x] `CHANGELOG.md` lists every breaking change with its replacement.
