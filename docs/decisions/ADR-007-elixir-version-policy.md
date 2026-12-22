# ADR-007: Require the Latest Patched Elixir Release

## Status
Accepted

## Date
2026-12-22

## Context

The library required `~> 1.19`. All 33 tests also passed on 1.18.6 and 1.20.5, so the
minimum was a free choice and not a technical limit.

Elixir and its ecosystem have had frequent security releases since September 2026, and
we expect that pace to continue. Elixir 1.20.5 (2026-10-29) alone fixed CVE-2026-109821,
CVE-2026-115274 and CVE-2026-97209. The older 1.18 and 1.19 lines still get security
fixes too, so this is a choice to stay current, not the only secure option.

Elixir 1.20 also infers types from patterns and guards, so callers get compile-time
warnings that 1.19 does not give, for example for `SchemaOrg.to_json_ld(nil)`.

## Decision

Require the latest patched release of the latest stable minor version:

```elixir
elixir: "~> 1.20 and >= 1.20.5"
```

- Plain `~> 1.20` is not enough, because it accepts 1.20.0 to 1.20.4.
- `~> 1.20.5` is too strict, because it blocks 1.21.
- Raise the minimum when a new release of this library follows an Elixir security
  release. CI runs every week and includes `mix hex.audit`, so advisories in our
  dependencies show up without a commit. GitHub pauses schedules after 60 days without
  activity; Dependabot alerts cover that gap. Neither checks Elixir itself.
- Raising the minimum is a breaking change and is listed as one in the changelog.

This covers Elixir only. The optional `:phoenix_live_view` requirement stays broad
(`~> 1.0`), because the application using this library chooses that version. Our own
lockfile stays free of known advisories.

## Alternatives Considered

### Lower the minimum to `~> 1.18`
- Pros: more applications could use the library; nothing in the code prevents it.
- Cons: supports versions we do not want to encourage, and more versions to test.
- Rejected: staying current matters more here than reach.

### Keep `~> 1.19`
- Pros: no breaking change; 1.20 users already get the better type checks.
- Cons: accepts unpatched releases of both 1.19 and 1.20, and a stricter requirement
  would mean supporting and testing two versions.
- Rejected for the same reason.

## Consequences

- Applications on older Elixir versions should stay on 0.2.0. Mix only warns about a
  dependency's Elixir requirement, so this is not enforced.
- Tests may rely on Elixir 1.20 compiler behaviour.
- Someone has to raise the minimum by hand; no tool does it for us.
