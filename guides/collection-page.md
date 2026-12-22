# Collection page

A category or collection page lists several products and links to a page for each one.
Describe it with a `CollectionPage`, a breadcrumb trail and an `ItemList` of the products:

```elixir
trail = %{
  SchemaOrg.breadcrumbs([{"Home", "https://example.com/"}, "Desk chairs"])
  | id: "https://example.com/chairs#breadcrumbs"
}

items =
  for {{name, slug, offer}, position} <-
        Enum.with_index(
          [
            {"Acme Desk Chair", "desk-chair",
             %SchemaOrg.Offer{price: 249.99, price_currency: "EUR"}},
            {"Acme Mesh Chair", "mesh-chair",
             %SchemaOrg.Offer{price: 189.99, price_currency: "EUR"}},
            {"Acme Kneeling Chair", "kneeling-chair",
             %SchemaOrg.AggregateOffer{low_price: 99.99, high_price: 129.99, price_currency: "EUR"}}
          ],
          1
        ) do
    %SchemaOrg.ListItem{
      position: position,
      item: %SchemaOrg.Product{
        name: name,
        url: "https://example.com/products/#{slug}",
        image: "https://example.com/images/#{slug}.jpg",
        offers: offer
      }
    }
  end

page = %SchemaOrg.CollectionPage{
  id: "https://example.com/chairs",
  name: "Desk chairs",
  description: "Office chairs for every desk and budget.",
  url: "https://example.com/chairs",
  breadcrumb: SchemaOrg.ref(trail)
}

list = %SchemaOrg.ItemList{
  main_entity_of_page: SchemaOrg.ref(page),
  item_list_element: items
}

SchemaOrg.to_json_ld([page, trail, list])
```

produces:

```json
{
  "@context": "https://schema.org",
  "@graph": [
    {
      "@type": "CollectionPage",
      "@id": "https://example.com/chairs",
      "name": "Desk chairs",
      "description": "Office chairs for every desk and budget.",
      "url": "https://example.com/chairs",
      "breadcrumb": { "@id": "https://example.com/chairs#breadcrumbs" }
    },
    {
      "@type": "BreadcrumbList",
      "@id": "https://example.com/chairs#breadcrumbs",
      "itemListElement": [
        { "@type": "ListItem", "position": 1, "name": "Home", "item": "https://example.com/" },
        { "@type": "ListItem", "position": 2, "name": "Desk chairs" }
      ]
    },
    {
      "@type": "ItemList",
      "mainEntityOfPage": { "@id": "https://example.com/chairs" },
      "itemListElement": [
        {
          "@type": "ListItem",
          "position": 1,
          "item": {
            "@type": "Product",
            "name": "Acme Desk Chair",
            "url": "https://example.com/products/desk-chair",
            "image": "https://example.com/images/desk-chair.jpg",
            "offers": { "@type": "Offer", "price": 249.99, "priceCurrency": "EUR" }
          }
        },
        {
          "@type": "ListItem",
          "position": 2,
          "item": {
            "@type": "Product",
            "name": "Acme Mesh Chair",
            "url": "https://example.com/products/mesh-chair",
            "image": "https://example.com/images/mesh-chair.jpg",
            "offers": { "@type": "Offer", "price": 189.99, "priceCurrency": "EUR" }
          }
        },
        {
          "@type": "ListItem",
          "position": 3,
          "item": {
            "@type": "Product",
            "name": "Acme Kneeling Chair",
            "url": "https://example.com/products/kneeling-chair",
            "image": "https://example.com/images/kneeling-chair.jpg",
            "offers": {
              "@type": "AggregateOffer",
              "lowPrice": 99.99,
              "highPrice": 129.99,
              "priceCurrency": "EUR"
            }
          }
        }
      ]
    }
  ]
}
```

Link the list to the page with `main_entity_of_page`, as above. Don't point from the page to
the list with `main_entity`: Google's Rich Results Test then no longer finds the carousel
described below (tested on 2026-12-22).

## What Google does with it

**Mark up your product pages first.** Google shows product results only for
[pages about a single product or its variants](https://developers.google.com/search/docs/appearance/structured-data/merchant-listing),
and recommends marking those up instead of lists (checked on 2026-12-22). See
[E-commerce product page](ecommerce-product.md).

A list can appear as a
[carousel, which is in beta](https://developers.google.com/search/docs/appearance/structured-data/carousels-beta)
(checked on 2026-12-22):

- **Where:** for products, in the European Economic Area and South Africa. For product
  searches in countries of its Comparison Shopping Services (CSS) program, Google asks you to
  start with that program. Businesses in South Africa fill in a form, which the page above
  links to.
- **Required:** at least three items, each with a `position` and with an `item` that has a
  `name`, `image` and `url`. A list of links alone isn't enough.
- **Recommended:** `offers` with the price, and `aggregate_rating`. For a product with several
  prices, use an `AggregateOffer` with `low_price`, `high_price` and `price_currency`. Do this
  only in the list: on the product's own page, use [Product variants](product-variants.md).
- **Links:** each `url` leads to the item's own page on your domain and appears only once.
- **Several pages:** list all items that are on the page. Each page of a long
  category gets its own `ItemList`. With infinite scroll, list the items that load first.

The items can also be events, in the same countries, or local businesses, in the European
Economic Area and Türkiye.

The breadcrumb trail needs none of this. Google can show
[breadcrumbs](https://developers.google.com/search/docs/appearance/structured-data/breadcrumb)
for any page, in desktop results (checked on 2026-12-22).

## Embed it in a page

Use `SchemaOrg.to_script_tag([page, trail, list])`, or in a Phoenix HEEx template (needs `:phoenix_live_view`):

```heex
<SchemaOrg.HTML.json_ld data={[@page, @trail, @list]} />
```
