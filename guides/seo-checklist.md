# SEO checklist

These rules apply to every page with structured data. They come from
[Google's general guidelines](https://developers.google.com/search/docs/appearance/structured-data/sd-policies)
and were checked on 2026-12-22.

## Before you publish

1. **Mark up only what visitors can see.** A rating or price that is only in the JSON-LD
   breaks Google's rules, and Google can stop showing rich results for the page.
2. **Describe what the page is about.** Use the most specific type: `Restaurant`, not
   `LocalBusiness`.
3. **Include every required property.** If one is missing, there is no rich result. The library
   doesn't check this, because Google changes its rules often. The guides list the
   current ones, with links.
4. **Prefer a few complete properties** to many incomplete ones, as
   [Google advises](https://developers.google.com/search/docs/appearance/structured-data/intro-structured-data).
5. **Keep it current.** Update prices, availability and dates together with the page.
6. **Don't block the page or its images** in `robots.txt` or with `noindex`.
7. **Use an `id` when a page has several nodes** and one refers to another. See
   [Complex landing page](landing-page.md).

Even correct markup doesn't guarantee a rich result: Google decides for each search.

## Which guide do I need?

| Page | Guide |
|---|---|
| Home page | [Organization and site name](organization-and-site-name.md) |
| Product you sell | [E-commerce product page](ecommerce-product.md) |
| Product in several sizes or colours | [Product variants](product-variants.md) |
| Category or collection of products | [Collection page](collection-page.md) |
| Shop, restaurant or office | [Local business](local-business.md) |
| Concert, workshop or other event | [Event](event.md) |
| Web, desktop or mobile app | [Software app](software-app.md) |
| Blog | [Blog main page](blog-home.md) |
| Post or news article | [Single article](blog-article.md), with [video](article-with-video.md) or [audio](article-with-audio.md) |
| Author or user | [Profile page](profile-page.md) |
| Page with several of these | [Complex landing page](landing-page.md) |

Most pages also benefit from a breadcrumb trail, which `SchemaOrg.breadcrumbs/1` builds.
[Google needs at least two entries](https://developers.google.com/search/docs/appearance/structured-data/breadcrumb):

```elixir
trail =
  SchemaOrg.breadcrumbs([
    {"Home", "https://example.com"},
    {"Chairs", "https://example.com/chairs"},
    "Acme Desk Chair"
  ])

SchemaOrg.to_json_ld(trail)
```

produces:

```json
{
  "@context": "https://schema.org",
  "@type": "BreadcrumbList",
  "itemListElement": [
    { "@type": "ListItem", "position": 1, "name": "Home", "item": "https://example.com" },
    {
      "@type": "ListItem",
      "position": 2,
      "name": "Chairs",
      "item": "https://example.com/chairs"
    },
    { "@type": "ListItem", "position": 3, "name": "Acme Desk Chair" }
  ]
}
```

## AI search

Google needs no special markup for its AI features:
["Structured data isn't required for generative AI search, and there's no special schema.org markup you need to add."](https://developers.google.com/search/docs/fundamentals/ai-optimization-guide)
It still recommends structured data for rich results.

## Test your markup

- [Rich Results Test](https://search.google.com/test/rich-results) shows which Google features
  a page or a piece of code qualifies for, and which properties are missing. It doesn't cover
  site names.
- [Schema Markup Validator](https://validator.schema.org) checks any Schema.org markup,
  including types that Google doesn't use.
- [Google Search Console](https://search.google.com/search-console) reports problems on your
  live pages.

In your own tests, build nodes with the checked constructors, such as
`SchemaOrg.Product.new/1`. They raise an error if a nested struct has the wrong type.

## Features Google has retired

Their markup is still valid Schema.org, and other consumers may read it, but Google Search no
longer shows it:

| Feature | Since |
|---|---|
| FAQ (`FAQPage`) | [May 2026](https://developers.google.com/search/updates#deprecating-the-faq-rich-result-feature) |
| Practice problems | [January 2026](https://developers.google.com/search/updates#removing-practice-problems) |
| `Dataset`, now used only by [Dataset Search](https://datasetsearch.research.google.com) | [November 2025](https://developers.google.com/search/updates#simplification-nov) |
| Course info, estimated salary, fact check (`ClaimReview`), learning video, special announcement, vehicle listing | [September 2025](https://developers.google.com/search/blog/2025/06/simplifying-search-results) |
| Sitelinks search box (`SearchAction` in a `WebSite`) | [November 2024](https://developers.google.com/search/blog/2024/10/sitelinks-search-box) |
| How-to (`HowTo`) | [September 2023](https://developers.google.com/search/updates#how-to-deprecation) |
