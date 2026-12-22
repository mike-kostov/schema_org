# Local business

For a shop, restaurant or office that people can visit, use `LocalBusiness` or one of its
subtypes. Google can show its address and opening hours in the panel next to the search
results.

```elixir
weekdays = [
  SchemaOrg.DayOfWeek.monday(),
  SchemaOrg.DayOfWeek.tuesday(),
  SchemaOrg.DayOfWeek.wednesday(),
  SchemaOrg.DayOfWeek.thursday(),
  SchemaOrg.DayOfWeek.friday()
]

restaurant = %SchemaOrg.Restaurant{
  id: "https://example.com/new-york",
  name: "Acme Kitchen",
  image: "https://example.com/new-york.jpg",
  url: "https://example.com/new-york",
  telephone: "+1-212-555-0100",
  price_range: "$$",
  serves_cuisine: "Italian",
  address: %SchemaOrg.PostalAddress{
    street_address: "148 W 51st St",
    address_locality: "New York",
    address_region: "NY",
    postal_code: "10019",
    address_country: "US"
  },
  geo: %SchemaOrg.GeoCoordinates{latitude: 40.76129, longitude: -73.98193},
  opening_hours_specification: [
    %SchemaOrg.OpeningHoursSpecification{
      day_of_week: weekdays,
      opens: ~T[11:30:00],
      closes: ~T[22:00:00]
    },
    %SchemaOrg.OpeningHoursSpecification{
      day_of_week: SchemaOrg.DayOfWeek.saturday(),
      opens: ~T[17:00:00],
      closes: ~T[02:00:00]
    },
    %SchemaOrg.OpeningHoursSpecification{
      opens: ~T[00:00:00],
      closes: ~T[00:00:00],
      valid_from: ~D[2026-12-24],
      valid_through: ~D[2027-01-01]
    }
  ]
}

SchemaOrg.to_json_ld(restaurant)
```

produces:

```json
{
  "@context": "https://schema.org",
  "@type": "Restaurant",
  "@id": "https://example.com/new-york",
  "name": "Acme Kitchen",
  "image": "https://example.com/new-york.jpg",
  "url": "https://example.com/new-york",
  "telephone": "+1-212-555-0100",
  "priceRange": "$$",
  "servesCuisine": "Italian",
  "address": {
    "@type": "PostalAddress",
    "streetAddress": "148 W 51st St",
    "addressLocality": "New York",
    "addressRegion": "NY",
    "postalCode": "10019",
    "addressCountry": "US"
  },
  "geo": { "@type": "GeoCoordinates", "latitude": 40.76129, "longitude": -73.98193 },
  "openingHoursSpecification": [
    {
      "@type": "OpeningHoursSpecification",
      "dayOfWeek": [
        "https://schema.org/Monday",
        "https://schema.org/Tuesday",
        "https://schema.org/Wednesday",
        "https://schema.org/Thursday",
        "https://schema.org/Friday"
      ],
      "opens": "11:30:00",
      "closes": "22:00:00"
    },
    {
      "@type": "OpeningHoursSpecification",
      "dayOfWeek": "https://schema.org/Saturday",
      "opens": "17:00:00",
      "closes": "02:00:00"
    },
    {
      "@type": "OpeningHoursSpecification",
      "opens": "00:00:00",
      "closes": "00:00:00",
      "validFrom": "2026-12-24",
      "validThrough": "2027-01-01"
    }
  ]
}
```

[Google's rules for local businesses](https://developers.google.com/search/docs/appearance/structured-data/local-business)
(checked on 2026-12-22):

- `name` and `address` are required. Give as many parts of the address as you can.
- Use the most specific type: `Restaurant`, `DaySpa` or `HealthClub` instead of
  `LocalBusiness`.
- Describe each location as its own business, ideally on its own page.
- `latitude` and `longitude` need at least five decimal places. If the last one is a zero, use a
  string such as `"40.76130"`, because Elixir drops the zero from a number.
- **Opening hours:** to close after midnight, use the closing time of the next day, as on
  Saturday above. `00:00` to `00:00` means closed all day, and `00:00` to `23:59` means open
  all day. Use `valid_from` and `valid_through` for holidays and seasons.
- [Google shows no stars](https://developers.google.com/search/docs/appearance/structured-data/review-snippet)
  for reviews that a business publishes about itself, including reviews in an embedded widget.

## A business of several types

Combine the types with `SchemaOrg.multi_type/1`:

```elixir
business =
  SchemaOrg.multi_type([
    %SchemaOrg.Electrician{
      name: "Acme Home Services",
      address: %SchemaOrg.PostalAddress{
        street_address: "148 W 51st St",
        address_locality: "New York",
        address_region: "NY",
        postal_code: "10019",
        address_country: "US"
      }
    },
    %SchemaOrg.Plumber{}
  ])

SchemaOrg.to_json_ld(business)
```

produces:

```json
{
  "@context": "https://schema.org",
  "@type": ["Electrician", "Plumber"],
  "name": "Acme Home Services",
  "address": {
    "@type": "PostalAddress",
    "streetAddress": "148 W 51st St",
    "addressLocality": "New York",
    "addressRegion": "NY",
    "postalCode": "10019",
    "addressCountry": "US"
  }
}
```

## Embed it in a page

Use `SchemaOrg.to_script_tag(restaurant)`, or in a Phoenix HEEx template (needs `:phoenix_live_view`):

```heex
<SchemaOrg.HTML.json_ld data={@restaurant} />
```
