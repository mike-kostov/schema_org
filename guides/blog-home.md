# Blog main page

The landing page of a blog is a `Blog` node listing the publication and its
publisher. (Individual posts get their own markup — see
[Single article](blog-article.md).)

```elixir
blog = %SchemaOrg.Blog{
  name: "The Acme Blog",
  url: "https://example.com/blog",
  description: "Engineering notes from the Acme team.",
  publisher: %SchemaOrg.Organization{
    name: "Acme Inc.",
    logo: %SchemaOrg.ImageObject{url: "https://example.com/logo.png"}
  }
}

SchemaOrg.to_json_ld(blog)
```

produces:

```json
{
  "@context": "https://schema.org",
  "@type": "Blog",
  "name": "The Acme Blog",
  "url": "https://example.com/blog",
  "description": "Engineering notes from the Acme team.",
  "publisher": {
    "@type": "Organization",
    "name": "Acme Inc.",
    "logo": { "@type": "ImageObject", "url": "https://example.com/logo.png" }
  }
}
```

## A search action

A `WebSite` with a `SearchAction` describes the search page of your site.

> **Google removed the sitelinks search box** (November 2024). The markup is still valid
> Schema.org, but has no effect in Google Search. See
> [Google's announcement](https://developers.google.com/search/blog/2024/10/sitelinks-search-box)
> (checked on 2026-12-22).

`inputs` adds an annotation to a property of the action. Here, `query` becomes the key
`query-input`:

```elixir
site = %SchemaOrg.WebSite{
  name: "Acme",
  url: "https://example.com",
  potential_action: %SchemaOrg.SearchAction{
    target: "https://example.com/search?q={search_term_string}",
    inputs: [query: "required name=search_term_string"]
  }
}

SchemaOrg.to_json_ld(site)
```

produces:

```json
{
  "@context": "https://schema.org",
  "@type": "WebSite",
  "name": "Acme",
  "url": "https://example.com",
  "potentialAction": {
    "@type": "SearchAction",
    "target": "https://example.com/search?q={search_term_string}",
    "query-input": "required name=search_term_string"
  }
}
```

Google still uses `WebSite` to find the name of your site: see
[Organization and site name](organization-and-site-name.md).

## Embed it in a page

```elixir
SchemaOrg.to_script_tag(blog)   # HTML-safe <script type="application/ld+json"> string
```

In a Phoenix HEEx template (needs `:phoenix_live_view`):

```heex
<SchemaOrg.HTML.json_ld data={@blog} />
```
