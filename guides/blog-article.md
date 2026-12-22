# Single article

Use `BlogPosting`, `NewsArticle` or `Article` for the page of a single post. Google can use
the markup to show a better title, image and date.

```elixir
article = %SchemaOrg.BlogPosting{
  headline: "Shipping schema_org",
  description: "How we built a typed Schema.org library.",
  image: [
    "https://example.com/cover-16x9.jpg",
    "https://example.com/cover-4x3.jpg",
    "https://example.com/cover-1x1.jpg"
  ],
  date_published: ~U[2026-06-30 08:00:00Z],
  date_modified: ~U[2026-07-02 09:30:00Z],
  author: [
    %SchemaOrg.Person{name: "Mike Kostov", url: "https://example.com/authors/mike"},
    %SchemaOrg.Person{name: "Jane Doe", same_as: "https://social.example/@jane"}
  ],
  publisher: %SchemaOrg.Organization{
    name: "Acme Inc.",
    url: "https://example.com",
    logo: "https://example.com/logo.png"
  }
}

SchemaOrg.to_json_ld(article)
```

produces:

```json
{
  "@context": "https://schema.org",
  "@type": "BlogPosting",
  "headline": "Shipping schema_org",
  "description": "How we built a typed Schema.org library.",
  "image": [
    "https://example.com/cover-16x9.jpg",
    "https://example.com/cover-4x3.jpg",
    "https://example.com/cover-1x1.jpg"
  ],
  "datePublished": "2026-06-30T08:00:00Z",
  "dateModified": "2026-07-02T09:30:00Z",
  "author": [
    {
      "@type": "Person",
      "name": "Mike Kostov",
      "url": "https://example.com/authors/mike"
    },
    {
      "@type": "Person",
      "name": "Jane Doe",
      "sameAs": "https://social.example/@jane"
    }
  ],
  "publisher": {
    "@type": "Organization",
    "name": "Acme Inc.",
    "url": "https://example.com",
    "logo": "https://example.com/logo.png"
  }
}
```

## What Google recommends

[Google requires no property](https://developers.google.com/search/docs/appearance/structured-data/article)
for articles, but recommends these (checked on 2026-12-22):

- **Authors:** one node per author, not `"Mike Kostov and Jane Doe"` in one name. Keep job
  titles out of `name`, and add a `url` or `same_as` that identifies the person. A good `url`
  is a [profile page](profile-page.md).
- **Dates:** include the time zone. A `DateTime`, as above, always has one. In a string,
  write it out: `"2026-06-30T08:00:00+02:00"`.
- **Images:** the same picture in 16:9, 4:3 and 1:1, each with at least 50,000 pixels
  (width × height).

To attach media to the article, see [Article with a video clip](article-with-video.md) and
[Article with an audio clip](article-with-audio.md).

## Embed it in a page

```elixir
SchemaOrg.to_script_tag(article)   # HTML-safe <script type="application/ld+json"> string
```

In a Phoenix HEEx template (needs `:phoenix_live_view`):

```heex
<SchemaOrg.HTML.json_ld data={@article} />
```
