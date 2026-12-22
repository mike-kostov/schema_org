# E-commerce product page

Structured data on a product page lets Google show the price, availability, rating, shipping
and returns in its results. Build a `Product` with a nested `Offer`:

```elixir
product = %SchemaOrg.Product{
  name: "Acme Desk Chair",
  description: "Ergonomic office chair with adjustable arms.",
  image: [
    "https://example.com/chair-16x9.jpg",
    "https://example.com/chair-4x3.jpg",
    "https://example.com/chair-1x1.jpg"
  ],
  sku: "CHAIR-001",
  gtin: "0614141000012",
  brand: %SchemaOrg.Brand{name: "Acme"},
  offers: %SchemaOrg.Offer{
    url: "https://example.com/chair",
    price: 249.99,
    price_currency: "USD",
    valid_from: ~D[2026-12-01],
    price_valid_until: ~D[2027-12-31],
    availability: SchemaOrg.ItemAvailability.in_stock(),
    item_condition: SchemaOrg.OfferItemCondition.new_condition(),
    shipping_details: %SchemaOrg.OfferShippingDetails{
      shipping_rate: %SchemaOrg.MonetaryAmount{value: 9.99, currency: "USD"},
      shipping_destination: %SchemaOrg.DefinedRegion{address_country: "US"},
      delivery_time: %SchemaOrg.ShippingDeliveryTime{
        handling_time: %SchemaOrg.QuantitativeValue{min_value: 0, max_value: 1, unit_code: "DAY"},
        transit_time: %SchemaOrg.QuantitativeValue{min_value: 1, max_value: 5, unit_code: "DAY"}
      }
    },
    has_merchant_return_policy: %SchemaOrg.MerchantReturnPolicy{
      applicable_country: "US",
      return_policy_category:
        SchemaOrg.MerchantReturnEnumeration.merchant_return_finite_return_window(),
      merchant_return_days: 30,
      return_method: SchemaOrg.ReturnMethodEnumeration.return_by_mail(),
      return_fees: SchemaOrg.ReturnFeesEnumeration.free_return()
    }
  },
  aggregate_rating: %SchemaOrg.AggregateRating{rating_value: 4.6, review_count: 89},
  review: %SchemaOrg.Review{
    author: %SchemaOrg.Person{name: "Jane Doe"},
    review_rating: %SchemaOrg.Rating{rating_value: 5, best_rating: 5},
    review_body: "Best chair I've owned."
  }
}

SchemaOrg.to_json_ld(product)
```

produces:

```json
{
  "@context": "https://schema.org",
  "@type": "Product",
  "name": "Acme Desk Chair",
  "description": "Ergonomic office chair with adjustable arms.",
  "image": [
    "https://example.com/chair-16x9.jpg",
    "https://example.com/chair-4x3.jpg",
    "https://example.com/chair-1x1.jpg"
  ],
  "sku": "CHAIR-001",
  "gtin": "0614141000012",
  "brand": { "@type": "Brand", "name": "Acme" },
  "offers": {
    "@type": "Offer",
    "url": "https://example.com/chair",
    "price": 249.99,
    "priceCurrency": "USD",
    "validFrom": "2026-12-01",
    "priceValidUntil": "2027-12-31",
    "availability": "https://schema.org/InStock",
    "itemCondition": "https://schema.org/NewCondition",
    "shippingDetails": {
      "@type": "OfferShippingDetails",
      "shippingRate": { "@type": "MonetaryAmount", "value": 9.99, "currency": "USD" },
      "shippingDestination": { "@type": "DefinedRegion", "addressCountry": "US" },
      "deliveryTime": {
        "@type": "ShippingDeliveryTime",
        "handlingTime": {
          "@type": "QuantitativeValue",
          "minValue": 0,
          "maxValue": 1,
          "unitCode": "DAY"
        },
        "transitTime": {
          "@type": "QuantitativeValue",
          "minValue": 1,
          "maxValue": 5,
          "unitCode": "DAY"
        }
      }
    },
    "hasMerchantReturnPolicy": {
      "@type": "MerchantReturnPolicy",
      "applicableCountry": "US",
      "returnPolicyCategory": "https://schema.org/MerchantReturnFiniteReturnWindow",
      "merchantReturnDays": 30,
      "returnMethod": "https://schema.org/ReturnByMail",
      "returnFees": "https://schema.org/FreeReturn"
    }
  },
  "aggregateRating": {
    "@type": "AggregateRating",
    "ratingValue": 4.6,
    "reviewCount": 89
  },
  "review": {
    "@type": "Review",
    "author": { "@type": "Person", "name": "Jane Doe" },
    "reviewRating": { "@type": "Rating", "ratingValue": 5, "bestRating": 5 },
    "reviewBody": "Best chair I've owned."
  }
}
```

## Product snippets and merchant listings

Google has two kinds of product results, with different rules (checked on 2026-12-22):

| | [Merchant listing](https://developers.google.com/search/docs/appearance/structured-data/merchant-listing) | [Product snippet](https://developers.google.com/search/docs/appearance/structured-data/product-snippet) |
|---|---|---|
| For | Pages where people can buy the product | Pages where they can't, such as a review |
| Required | `name`, `image` and `offers` | `name`, and one of `offers`, `review` or `aggregate_rating` |
| Offer | An `Offer` with a price above zero and a currency | An `Offer` or an `AggregateOffer` |

The example above has everything a merchant listing needs. Also:

- `gtin` is the number under the barcode. It holds digits only.
- `valid_from` is the first day of the price. It is optional, but the Rich Results Test
  reports a missing one as a non-critical issue.
- Google may hide the listing once `price_valid_until` has passed. Leave the field out if the
  price has no end date.
- Mark up ratings and reviews only if visitors can see them on the page.
- Put the markup in the HTML that the server sends, not in HTML added later by JavaScript.

If a product comes in several sizes or colours, see [Product variants](product-variants.md).

## Sale prices

During a sale, put the price that people pay in `price`, and the higher regular price in a
`UnitPriceSpecification` marked as the strikethrough price:

```elixir
sale = %SchemaOrg.Offer{
  price: 199.99,
  price_currency: "USD",
  valid_from: "2027-11-26T00:00:00-05:00",
  price_valid_until: "2027-11-29T23:59:59-05:00",
  price_specification: %SchemaOrg.UnitPriceSpecification{
    price_type: SchemaOrg.PriceTypeEnumeration.strikethrough_price(),
    price: 249.99,
    price_currency: "USD"
  }
}

SchemaOrg.to_json_ld(sale)
```

produces:

```json
{
  "@context": "https://schema.org",
  "@type": "Offer",
  "price": 199.99,
  "priceCurrency": "USD",
  "validFrom": "2027-11-26T00:00:00-05:00",
  "priceValidUntil": "2027-11-29T23:59:59-05:00",
  "priceSpecification": {
    "@type": "UnitPriceSpecification",
    "priceType": "https://schema.org/StrikethroughPrice",
    "price": 249.99,
    "priceCurrency": "USD"
  }
}
```

[Google's rules for sale prices](https://developers.google.com/search/docs/appearance/structured-data/merchant-listing#pricing-examples)
(checked on 2026-12-22):

- Don't give the sale price a `price_type`, not even `sale_price()`. Google takes the price
  without a type as the current one.
- Give both the start and the end of the sale, with the time and time zone.

When the sale ends, put the regular price back in `price`, and remove the `price_specification`
and the sale's dates. Google may hide a listing whose `price_valid_until` has passed.

## Unit prices

For products sold by volume, length or weight, you can also give the price per unit.
[Google calls this particularly important](https://developers.google.com/search/docs/appearance/structured-data/merchant-listing#unit-pricing-example)
in the EU, Australia and New Zealand (checked on 2026-12-22). Here a 200 ml bottle costs €18,
which is €9 per 100 ml:

```elixir
bottle = %SchemaOrg.Offer{
  price_specification: %SchemaOrg.UnitPriceSpecification{
    price: 18.00,
    price_currency: "EUR",
    reference_quantity: %SchemaOrg.QuantitativeValue{
      value: 200,
      unit_code: "ML",
      value_reference: %SchemaOrg.QuantitativeValue{value: 100, unit_code: "ML"}
    }
  }
}

SchemaOrg.to_json_ld(bottle)
```

produces:

```json
{
  "@context": "https://schema.org",
  "@type": "Offer",
  "priceSpecification": {
    "@type": "UnitPriceSpecification",
    "price": 18.0,
    "priceCurrency": "EUR",
    "referenceQuantity": {
      "@type": "QuantitativeValue",
      "value": 200,
      "unitCode": "ML",
      "valueReference": { "@type": "QuantitativeValue", "value": 100, "unitCode": "ML" }
    }
  }
}
```

- `price` is what the customer pays for the whole bottle, not the price per 100 ml.
- `value` is the amount in the bottle, and `value_reference` the amount to compare by.
- Put the price only in the `price_specification`. If the offer also has a `price`, Google
  ignores the `price_specification`.

## Policies for the whole shop

If all products ship and return the same way, Google recommends that you describe the policies
once, as shown in [Organization and site name](organization-and-site-name.md), and put them in
an offer only when a product differs. An offer can point to the shop-wide policies by `id`:

```elixir
offer = %SchemaOrg.Offer{
  price: 249.99,
  price_currency: "USD",
  has_merchant_return_policy: SchemaOrg.ref("https://example.com/#returns"),
  shipping_details: %SchemaOrg.OfferShippingDetails{
    has_shipping_service: SchemaOrg.ref("https://example.com/#shipping")
  }
}

SchemaOrg.to_json_ld(offer)
```

produces:

```json
{
  "@context": "https://schema.org",
  "@type": "Offer",
  "price": 249.99,
  "priceCurrency": "USD",
  "hasMerchantReturnPolicy": { "@id": "https://example.com/#returns" },
  "shippingDetails": {
    "@type": "OfferShippingDetails",
    "hasShippingService": { "@id": "https://example.com/#shipping" }
  }
}
```

## Embed it in a page

`to_script_tag/1` returns a complete, HTML-safe `<script>` tag (a value
containing `</script>` cannot break out of it):

```elixir
SchemaOrg.to_script_tag(product)
#=> ~s(<script type="application/ld+json">{…}</script>)
```

In a Phoenix HEEx template, use the component (needs `:phoenix_live_view`):

```heex
<SchemaOrg.HTML.json_ld data={@product} />
```
