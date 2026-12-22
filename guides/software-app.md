# Software app

Use `WebApplication` for an app that runs in the browser, `MobileApplication` for a phone app
and `SoftwareApplication` for everything else. Google can show its rating and price.

```elixir
app = %SchemaOrg.WebApplication{
  name: "Acme Invoices",
  description: "Invoices and payment reminders for small companies.",
  url: "https://example.com",
  application_category: "BusinessApplication",
  operating_system: "All",
  offers: %SchemaOrg.Offer{price: 19.00, price_currency: "USD"},
  aggregate_rating: %SchemaOrg.AggregateRating{rating_value: 4.7, rating_count: 312}
}

SchemaOrg.to_json_ld(app)
```

produces:

```json
{
  "@context": "https://schema.org",
  "@type": "WebApplication",
  "name": "Acme Invoices",
  "description": "Invoices and payment reminders for small companies.",
  "url": "https://example.com",
  "applicationCategory": "BusinessApplication",
  "operatingSystem": "All",
  "offers": { "@type": "Offer", "price": 19.0, "priceCurrency": "USD" },
  "aggregateRating": {
    "@type": "AggregateRating",
    "ratingValue": 4.7,
    "ratingCount": 312
  }
}
```

[Google's rules for software apps](https://developers.google.com/search/docs/appearance/structured-data/software-app)
(checked on 2026-12-22):

- **Required:** `name`, a price in `offers`, and `aggregate_rating` or `review`. **Without a
  rating or a review there is no rich result.**
- The price of a free app is `0`. Above zero, add the currency.
- **Recommended:** `operating_system` and `application_category`. The category must be one
  from Google's list, such as `BusinessApplication`, `DeveloperApplication` or
  `GameApplication`.
- [Ratings must come from your users](https://developers.google.com/search/docs/appearance/structured-data/sd-policies)
  and be visible on the page.
  [Don't copy them from other sites.](https://developers.google.com/search/docs/appearance/structured-data/review-snippet)

## Games

Google shows no rich result for a node that is only a `VideoGame`. Add a second type:

```elixir
game =
  SchemaOrg.multi_type([
    %SchemaOrg.VideoGame{name: "Acme Quest"},
    %SchemaOrg.MobileApplication{
      operating_system: "Android",
      application_category: "GameApplication",
      offers: %SchemaOrg.Offer{price: 0},
      aggregate_rating: %SchemaOrg.AggregateRating{rating_value: 4.4, rating_count: 1250}
    }
  ])

SchemaOrg.to_json_ld(game)
```

produces:

```json
{
  "@context": "https://schema.org",
  "@type": ["VideoGame", "MobileApplication"],
  "name": "Acme Quest",
  "operatingSystem": "Android",
  "applicationCategory": "GameApplication",
  "offers": { "@type": "Offer", "price": 0 },
  "aggregateRating": {
    "@type": "AggregateRating",
    "ratingValue": 4.4,
    "ratingCount": 1250
  }
}
```

## Embed it in a page

Use `SchemaOrg.to_script_tag(app)`, or in a Phoenix HEEx template (needs `:phoenix_live_view`):

```heex
<SchemaOrg.HTML.json_ld data={@app} />
```
