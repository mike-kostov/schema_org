# Complex landing page

A landing page describes several things at once: the organization, the site, the page
itself, a breadcrumb trail and perhaps an FAQ. Pass them as a **list** to `to_json_ld/1` (or
`to_map/1`), and they become one JSON-LD document with a top-level `@graph`.

Give a node an `id` to point to it from another node with `SchemaOrg.ref/1`. That way each
thing is described once:

```elixir
organization = %SchemaOrg.Organization{
  id: "https://example.com/#organization",
  name: "Acme Inc.",
  url: "https://example.com",
  logo: "https://example.com/logo.png",
  same_as: ["https://social.example/@acme", "https://video.example/@acme"],
  contact_point: %SchemaOrg.ContactPoint{
    telephone: "+1-401-555-1212",
    contact_type: "customer service"
  }
}

site = %SchemaOrg.WebSite{
  id: "https://example.com/#website",
  name: "Acme",
  url: "https://example.com",
  publisher: SchemaOrg.ref(organization)
}

breadcrumbs = %{
  SchemaOrg.breadcrumbs([{"Home", "https://example.com"}, "Pricing"])
  | id: "https://example.com/pricing#breadcrumbs"
}

page = %SchemaOrg.WebPage{
  id: "https://example.com/pricing",
  name: "Pricing",
  is_part_of: SchemaOrg.ref(site),
  breadcrumb: SchemaOrg.ref(breadcrumbs)
}

faq = %SchemaOrg.FAQPage{
  is_part_of: SchemaOrg.ref(page),
  main_entity: [
    %SchemaOrg.Question{
      name: "Is there a free trial?",
      accepted_answer: %SchemaOrg.Answer{text: "Yes, 14 days."}
    }
  ]
}

nodes = [organization, site, page, breadcrumbs, faq]

SchemaOrg.to_json_ld(nodes)
```

produces:

```json
{
  "@context": "https://schema.org",
  "@graph": [
    {
      "@type": "Organization",
      "@id": "https://example.com/#organization",
      "name": "Acme Inc.",
      "url": "https://example.com",
      "logo": "https://example.com/logo.png",
      "sameAs": ["https://social.example/@acme", "https://video.example/@acme"],
      "contactPoint": {
        "@type": "ContactPoint",
        "telephone": "+1-401-555-1212",
        "contactType": "customer service"
      }
    },
    {
      "@type": "WebSite",
      "@id": "https://example.com/#website",
      "name": "Acme",
      "url": "https://example.com",
      "publisher": { "@id": "https://example.com/#organization" }
    },
    {
      "@type": "WebPage",
      "@id": "https://example.com/pricing",
      "name": "Pricing",
      "isPartOf": { "@id": "https://example.com/#website" },
      "breadcrumb": { "@id": "https://example.com/pricing#breadcrumbs" }
    },
    {
      "@type": "BreadcrumbList",
      "@id": "https://example.com/pricing#breadcrumbs",
      "itemListElement": [
        { "@type": "ListItem", "position": 1, "name": "Home", "item": "https://example.com" },
        { "@type": "ListItem", "position": 2, "name": "Pricing" }
      ]
    },
    {
      "@type": "FAQPage",
      "isPartOf": { "@id": "https://example.com/pricing" },
      "mainEntity": [
        {
          "@type": "Question",
          "name": "Is there a free trial?",
          "acceptedAnswer": { "@type": "Answer", "text": "Yes, 14 days." }
        }
      ]
    }
  ]
}
```

An `id` must be the same wherever you use it. A common choice is the URL of the page plus a
`#name`. It does not have to exist as an anchor in the HTML.

> **Google no longer shows FAQ rich results** (since May 2026). `FAQPage` is still valid
> Schema.org and other consumers may read it, but don't expect a visual result in Google
> Search. See
> [Google's changelog](https://developers.google.com/search/updates#removing-faq-rich-result)
> (checked on 2026-12-22).

## Embed it in a page

One `<script>` tag carries the whole graph:

```elixir
SchemaOrg.to_script_tag(nodes)   # HTML-safe <script type="application/ld+json"> string
```

In a Phoenix HEEx template (needs `:phoenix_live_view`):

```heex
<SchemaOrg.HTML.json_ld data={@nodes} />
```
