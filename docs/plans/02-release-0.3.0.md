# Implementation Plan: Release 0.3.0

**Spec:** [`docs/specs/02-release-0.3.0.md`](../specs/02-release-0.3.0.md)
**Status:** Implemented
**Last updated:** 2026-12-22

## How to work through this

- Every task starts with a failing test and ends with `mix precommit` passing.
- One task is one commit. Regenerated type files go in the same commit as the generator
  change that caused them; reviewers read the generator and a sample of the output.
- Before a phase lands on `main`, a fresh reviewer checks it against the spec.
- Each task adds its own `CHANGELOG.md` entry under `[Unreleased]`.

## Order

```
Phase 1  Platform           1 → 2
Phase 2  Generator          3 → 4 → 5 → 6 → 7
Phase 3  Nodes, serialiser  8 → 9, 10, 11
Phase 4  Constructors       12 → 13
Phase 5  Helpers            14, 15
Phase 6  Guides             16, 17, 18, 19, 21
Phase 7  Release            20
```

Tasks separated by commas are independent of each other.

---

## Phase 1: Platform

- [x] **Task 1: Raise the Elixir minimum and clear the advisories.** *Scope: S*
  - Set `~> 1.20 and >= 1.20.5`, update `phoenix_live_view` in the lockfile to 1.2.18 or
    later, remove `:logger`, and write ADR-007.
  - *Needs:* Elixir 1.20.5 or later installed locally.
  - *Accept:* `mix precommit` passes, including `hex.audit`.
  - *Files:* `mix.exs`, `mix.lock`, `docs/decisions/ADR-007-*.md`

- [x] **Task 2: Add CI.** *Scope: S*
  - The jobs and weekly schedule from spec section 1, with actions pinned by SHA. The
    job without Phoenix compiles with `--no-optional-deps` and runs a short script,
    because `mix test` does not support that option.
  - *Accept:* all jobs are green on GitHub. A deliberately edited type file fails the
    regeneration job (checked once, then reverted).
  - *Files:* `.github/workflows/ci.yml`, `.github/dependabot.yml`

**Checkpoint:** CI is green on the existing code before anything else changes.

## Phase 2: Generator

- [x] **Task 3: Extract the generator module.** *Scope: M*
  - Move the pure functions to `lib/mix/schema_org/generator.ex`; the task keeps
    arguments and file I/O. No behaviour change.
  - *Accept:* regenerating produces no diff; the existing tests pass against the new module.
  - *Files:* the Mix task, `generator.ex`, `build_types_test.exs`

- [x] **Task 4: Add the file header and stale-file removal.** *Scope: S, plus output*
  - Must come before Task 5: today's files have no header, so the task cannot yet
    recognise the ones it should delete.
  - *Accept:* every type file has the header. In a temporary directory, a stale generated
    file is deleted and a hand-written file is left alone.
  - *Files:* template, Mix task, tests

- [x] **Task 5: Generate only real Schema.org types.** *Scope: S, plus output*
  - Drop foreign classes and empty data types (keep `PronounceableText`); raise on name clashes.
  - *Accept:* 94 files are deleted and the remaining types are otherwise unchanged. No
    `@type` contains a colon.
  - *Files:* `generator.ex`, tests

- [x] **Task 6: Update to v30.1.** *Scope: S, plus output*
  - Replace the graph and add `vocabulary_version/0`. Replace "1000+" with "900+".
  - *Accept:* 922 modules; the diff shows only added types, added properties and changed
    descriptions.
  - *Files:* graph, `lib/schema_org.ex`, `mix.exs`, `README.md`, `AGENTS.md`

- [x] **Task 7: Add enumeration values and property docs.** *Scope: M, plus output*
  - *Accept:* `ItemAvailability.in_stock()` returns its URL, and all 544 members in 81
    modules are present (545 functions, as `Radiography` belongs to two). `Product`'s
    docs list `offers` with its expected types; superseded terms name their replacement;
    no relative links remain; `mix docs` has no warnings.
  - *Files:* `generator.ex`, template, tests

**Checkpoint:** regeneration is clean, CI is green, and compiled size is recorded
(20,329,032 bytes on Elixir 1.20.5 and OTP 29).

## Phase 3: Nodes and serialiser

- [x] **Task 8: Fix the serialiser gaps.** *Scope: S*
  - Spec section 5: structs inside plain maps, `URI`, `Duration`, `nil` in lists, and the
    clear error.
  - *Files:* `lib/schema_org.ex`, `test/schema_org_test.exs`

- [x] **Task 9: Add `id` and `ref/1`.** *Scope: S, plus output*
  - Write ADR-006 here, covering Tasks 9 to 11.
  - *Accept:* the spec example gives the expected JSON; `ref/1` on a struct without an
    `id` raises; the generator raises if a property would take a reserved name.
  - *Files:* template, `generator.ex`, `lib/schema_org.ex`, tests, ADR-006

- [x] **Task 10: Add `inputs` and `outputs`.** *Scope: S, plus output*
  - *Accept:* `startOffset-input`, `query-input` and an `Order` with `url-output` match
    the documented JSON; an unknown key raises.
  - *Files:* template, `lib/schema_org.ex`, tests

- [x] **Task 11: Add `multi_type/1`.** *Scope: S*
  - *Accept:* the spec example and `["Car", "Product"]` serialise correctly; it works
    nested and in lists; conflicting values raise.
  - *Files:* `lib/schema_org/multi_type.ex`, `lib/schema_org.ex`, tests

**Checkpoint:** all new JSON output is reviewed against the Google and Schema.org examples.

## Phase 4: Constructors

- [x] **Task 12: Add the checked `new/1`.** *Scope: M, plus output*
  - Add ancestors and expected types to the generated metadata, and the checker module.
  - *Accept:* every rule in spec section 4 has a test with its exact message; the check of
    every property on every type passes; the official-examples fixture passes.
  - *Files:* template, `generator.ex`, `lib/schema_org/checker.ex`, `constructor_test.exs`,
    fixture

- [x] **Task 13: Lock in the reasons.** *Scope: S*
  - The compiler-assumption tests, the size budget and ADR-005, with the benchmark script
    saved as `bench/constructor_designs.exs`.
  - *Accept:* the tests pass on every CI version, and each failure message names ADR-005.
    Lowering the budget temporarily makes the size test fail.
  - *Files:* `compiler_assumptions_test.exs`, ADR-005, `bench/`

**Checkpoint:** compiled size is under 25 MB (21.9 MB on Elixir 1.20.5 and OTP 29).

## Phase 5: Helpers

- [x] **Task 14: Add `breadcrumbs/1`.** *Scope: S*
  - *Accept:* positions start at 1; the last entry may omit its URL, any other raises.
  - *Files:* `lib/schema_org.ex`, tests

- [x] **Task 15: Document that no nonce is needed.** *Scope: XS*
  - Replaces "Add nonce support"; spec section 6 says why.
  - *Accept:* the docs of `to_script_tag/1` and the component say so.
  - *Files:* `lib/schema_org.ex`, `lib/schema_org/html.ex`

## Phase 6: Guides

Each guide has a matching exact-output test. Check every Google claim against the live page
while writing, and add the link and date.

- [x] **Task 16: Fix the article, video and audio guides.** *Scope: M*
  - *Accept:* `description` is listed as recommended for videos; dates have timezones;
    several authors and key moments are shown.

- [x] **Task 17: Fix the product, blog-home and landing-page guides.** *Scope: M*
  - *Accept:* shipping and returns are shown; both disclaimers are in place; the landing
    page links its nodes with `id`.

- [x] **Task 18: Write the organization, product-variants and local-business guides.** *Scope: M*
  - *Accept:* the variants guide links shared policies by `id`; the organization guide
    covers the site name.

- [x] **Task 19: Write the software-app, profile-page and SEO-checklist guides.** *Scope: M*
  - *Accept:* the checklist has the retired-features table and the AI search note. All six
    new guides are in `mix.exs` and the README.

- [x] **Task 21: Write the collection-page and event guides, and add sale and unit prices.** *Scope: M*
  - Added on 2026-12-22, after the release candidate was tested.
  - *Accept:* the collection guide follows Google's carousel beta; the event guide lists the
    countries Google supports and shows a rescheduled event; both are in `mix.exs` and the
    README.

**Checkpoint:** paste the product, video, organization and software-app output into Google's
Rich Results Test. This is a manual step, best done by you.

## Phase 7: Release

- [x] **Task 20: Prepare 0.3.0.** *Scope: S*
  - Finish the README (installation, module list, roadmap) and `AGENTS.md`, set the
    version, and complete the changelog with a replacement for each breaking change.
  - *Accept:* every success criterion in the spec is ticked. `mix hex.build` contains no
    graph, build task or benchmark. A small test app installs the package and renders a page.
  - Publishing to Hex waits for your go-ahead. Push the tag `v0.3.0` first, because the
    source links on HexDocs and the changelog link need it. Then run `mix hex.publish`.

---

## Risks

| Risk | Impact | Response |
|---|---|---|
| Large regenerated diffs hide a mistake | High | One generator change per commit; exact counts in the acceptance criteria |
| The constructor rejects valid markup | High | Official-examples test; struct literals stay unchecked |
| A new Elixir version fails an assumption test | Low | Intended; the message explains what to review |
| Google changes its guidance again | Medium | Every claim has a link and date; retired features are listed in one place |
| Metadata makes the package too large | Medium | Size test from Task 13; the prototype came to 19.9 MB |
