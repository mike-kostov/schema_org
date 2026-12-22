# ADR-006: Node Ids, Multiple Types and Action Annotations

## Status
Accepted

## Date
2026-12-22

## Context

Three parts of Schema.org's JSON-LD could not be written with the generated structs,
because they are not properties of a type:

- **`@id`**, which identifies a node so that others can point to it.
  [ADR-003](ADR-003-multi-node-graph-serialisation.md) left it out.
- **Several types on one node.** Google documents
  [`["Product", "Car"]`](https://developers.google.com/search/docs/appearance/structured-data/product-snippet)
  and Schema.org [`["HotelRoom", "Product"]`](https://schema.org/docs/hotels.html).
- **Action annotations** such as `query-input` and `startOffset-input`. Our blog guide had
  to edit the finished map to add one.

## Decision

Every generated struct gets three fields that are not Schema.org properties: `:id`,
`:inputs` and `:outputs`. The generator raises if a future property would take one of
these names.

- **`:id`** is serialised as `@id`. `SchemaOrg.ref/1` returns `%{"@id" => id}` from an id
  or a struct. It raises if the struct has no id. We do not check that the target is in
  the document, because it may be on another page.
- **`:inputs` and `:outputs`** map the type's own field names to a string or a
  `PropertyValueSpecification`. Anything else, such as an unknown name or a bare `:url`,
  raises when the node is serialised, because nothing else would report it. The fields exist on every type, because Schema.org's own example annotates the `Order` in an
  action's `result`.
- **`SchemaOrg.multi_type/1`** takes one struct per type and returns a
  `%SchemaOrg.MultiType{}`. Each part keeps its compile-time field check. If two parts set
  a property to different values it raises, because keeping one would hide a mistake.

## Alternatives Considered

### A wrapper struct for ids, such as `%Node{id: ..., thing: ...}`
- Pros: no extra fields on the generated types.
- Cons: every use needs the wrapper, and the editor does not suggest it.
- Rejected: a field is the obvious place.

### Name the field `:"@id"`
- Pros: same name as in the JSON.
- Cons: needs quotes in every literal. No Schema.org property is called `id`, so the short
  name is free.
- Rejected.

### One field per annotation, such as `start_offset_input`
- Pros: the compiler checks the name.
- Cons: triples the number of fields on every type. ADR-002 removed the setters for the
  same reason: the cost of compiling them.
- Rejected.

### A `:types` field with extra type names
- Pros: no second module.
- Cons: a `HotelRoom` with the extra type `Product` still has no `offers` field, which is
  the reason to combine them.
- Rejected.

## Consequences

- Every struct is three fields larger. The compiled library grows by about 0.5 MB, to
  20.8 MB.
- Structs printed with `inspect/1` show the three fields.
- A misspelled name in `:inputs` or `:outputs` is found at run time, not by the compiler.
- Checked constructors (ADR-005) must accept a `MultiType` if any of its types fits.
