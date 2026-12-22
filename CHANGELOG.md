# Changelog

All notable changes to this project are documented here.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.3.0] - 2026-12-23

### Added

- Schema.org 30.1: 6 new types, including `SchemaOrg.DigitalProductPassport`, and 17 new
  properties.
- `SchemaOrg.vocabulary_version/0` returns the Schema.org release the types come from.
- Checked constructors: `SchemaOrg.Product.new(offers: ...)` takes a keyword list or map and
  raises if a nested struct is not of a type that Schema.org expects. `new/0` still works.
- `SchemaOrg.breadcrumbs/1` builds a `BreadcrumbList` from names and URLs.
- An `:id` field on every type, serialised as `@id`, and `SchemaOrg.ref/1` to point to a
  node from another one.
- `:inputs` and `:outputs` fields on every type, for Schema.org's action annotations such
  as `query-input` and `startOffset-input`.
- `SchemaOrg.multi_type/1` combines structs into one node with several types, such as
  `"@type": ["Car", "Product"]`.
- Enumeration values as functions, for example `SchemaOrg.ItemAvailability.in_stock()`
  returns `"https://schema.org/InStock"`. All 81 enumerations with values have them.
- Eight new guides: SEO checklist, organization and site name, product variants, collection
  page, local business, event, software app and profile page. The product guide also covers
  sale prices and unit prices.
- The docs of each type list its properties with the types Schema.org expects, and name the
  replacement of superseded types, properties and values.

### Changed

- **Breaking:** only Elixir 1.20.5 or later is supported. On older versions Mix prints a
  warning and the library is untested. If you can't upgrade Elixir, stay on 0.2.0. See
  [ADR-007](https://github.com/mike-kostov/schema_org/blob/main/docs/decisions/ADR-007-elixir-version-policy.md).
- **Breaking:** 94 empty modules are gone. 77 of them stood for classes of other
  vocabularies (such as `SchemaOrg.TypeuneceOffer`), and 17 for data types (such as
  `SchemaOrg.Text` and `SchemaOrg.Date`). None had any fields. Use the Schema.org class
  instead of a foreign one, and a plain string, number or date instead of a data type.
- **Breaking:** `to_map/1`, `to_json_ld/1` and `to_script_tag/1` drop `nil` items from lists.
  In a property they used to become `null` in the JSON, and in a list of nodes they raised an
  error. Schema.org has no meaning for a `null` item, so there is no replacement.
- The existing guides follow Google's current rules. They now say that Google no longer shows
  FAQ results and the sitelinks search box.
- `:logger` is no longer listed as a required application. The library never used it.

### Fixed

- Structs inside plain maps, `URI` values and `Duration` values are serialised.
  `to_json_ld/1` used to crash on them, and `to_map/1` returned them unchanged. If your
  application defines a `Jason.Encoder` for `URI` or `Duration`, it no longer applies here.
- Passing a struct that is not a Schema.org type, such as a date, raises an
  `ArgumentError` that says so.
- Relative links in the type docs now point to schema.org. Line breaks and HTML entities
  show correctly, and indented text no longer appears as code.

## [0.2.0] - 2026-06-30

### Added

- **Multi-node `@graph` serialisation.** `to_json_ld/1` and `to_map/1` now accept
  a **list** of structs and wrap them in a single top-level `@graph` array — the
  idiomatic way to describe several independent nodes (e.g. a landing page's
  `Organization` + `WebSite` + `BreadcrumbList` + `FAQPage`) in one document.
  Backward-compatible (single-struct calls are unchanged). See
  [ADR-003](https://github.com/mike-kostov/schema_org/blob/main/docs/decisions/ADR-003-multi-node-graph-serialisation.md).
- **`to_script_tag/1`** — renders a struct (or list) as a complete, HTML-safe
  `<script type="application/ld+json">…</script>` string. Encoded with
  `escape: :html_safe`, so a value containing `</script>` cannot break out of
  the tag.
- **`SchemaOrg.HTML.json_ld/1`** — an optional Phoenix function component
  (`<SchemaOrg.HTML.json_ld data={@product} />`) wrapping `to_script_tag/1`.
  Compiled only when `Phoenix.Component` is available; `:phoenix_live_view` is an
  **optional** dependency, so non-Phoenix consumers never pull it in.
- **Usage guides** on HexDocs: e-commerce product, blog home, single article,
  article with video, article with audio, and a complex landing page. Each shows
  the struct-literal code and its exact JSON-LD output, verified by
  `test/examples_test.exs`.
- Generated `@moduledoc`s are now clean Markdown: Schema.org comment HTML
  (`<p>`, `<br>`, `<a>`, `<code>`) is converted/stripped and `[[wiki refs]]`
  become inline code, fixing an ExDoc "unclosed `<p>`" warning.

### Notes

- `@id` cross-node linking is still out of scope; `@graph` nodes are inlined.

## [0.1.0] - 2026-06-30

Initial release.

### Added

- **Generated type modules** (`SchemaOrg.*`) — 1000+ structs, one per Schema.org
  Class. Each is a plain struct (one field per valid property, direct +
  inherited) plus a `new/0` constructor. Build with struct literals
  (`%SchemaOrg.Product{name: "X", offers: %SchemaOrg.Offer{price: 1.0}}`) —
  fields auto-complete in the editor and the compiler rejects invalid ones. A
  field is untyped, so it accepts Schema.org's loose value model directly: a
  scalar or a nested struct, a single value or a list. Produced by the
  maintainer-only `mix schema_org.build_types` task and committed as reviewable
  artifacts; never hand-edited.
- **Runtime serialiser** — `SchemaOrg.to_json_ld/1` (encoded JSON-LD string with
  top-level `@context`) and `SchemaOrg.to_map/1` (bare map for embedding/tests).
  Recurses into nested SchemaOrg structs and lists, drops `nil` properties, and
  re-keys each field to its Schema.org camelCase name.
- **Maintainer build task** `mix schema_org.build_types` — ingests the vendored
  `priv/schemaorg-current-https.jsonld` graph and renders modules through
  `priv/templates/type.ex.eex`. Deterministic, sorted output. Not shipped in the
  Hex package.

### Notes

- The only runtime dependency is `:jason`. The ~5 MB source graph is read **only**
  by the build task — never at the library's compile time. See
  [ADR-001](https://github.com/mike-kostov/schema_org/blob/main/docs/decisions/ADR-001-build-time-codegen-committed-artifacts.md).
- The building API is **struct literals, not pipe setters** — a deliberate
  performance choice that cut the generated BEAM footprint from ~312 MB to ~20 MB
  and compile CPU by ~60%, while keeping full field auto-complete. See
  [ADR-002](https://github.com/mike-kostov/schema_org/blob/main/docs/decisions/ADR-002-struct-literal-api-over-pipe-setters.md).
- Out of scope for this release: `rangeIncludes` value-type validation, `@id`
  node linking, multi-language `@value` literals, and Phoenix view helpers.

[Unreleased]: https://github.com/mike-kostov/schema_org/compare/v0.3.0...HEAD
[0.3.0]: https://github.com/mike-kostov/schema_org/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/mike-kostov/schema_org/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/mike-kostov/schema_org/releases/tag/v0.1.0
