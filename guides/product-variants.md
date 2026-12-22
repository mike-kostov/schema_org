# Product variants

A product that comes in several sizes or colours is a `ProductGroup` with one `Product` per
variant. The shipping and return policies are the same for all variants, so they are separate
nodes that each offer points to by `id`:

```elixir
shipping = %SchemaOrg.OfferShippingDetails{
  id: "https://example.com/coat#shipping",
  shipping_rate: %SchemaOrg.MonetaryAmount{value: 4.99, currency: "USD"},
  shipping_destination: %SchemaOrg.DefinedRegion{address_country: "US"},
  delivery_time: %SchemaOrg.ShippingDeliveryTime{
    handling_time: %SchemaOrg.QuantitativeValue{min_value: 0, max_value: 1, unit_code: "DAY"},
    transit_time: %SchemaOrg.QuantitativeValue{min_value: 1, max_value: 5, unit_code: "DAY"}
  }
}

returns = %SchemaOrg.MerchantReturnPolicy{
  id: "https://example.com/coat#returns",
  applicable_country: "US",
  return_policy_category:
    SchemaOrg.MerchantReturnEnumeration.merchant_return_finite_return_window(),
  merchant_return_days: 60
}

variants =
  for {color, sku, gtin, price} <- [
        {"green", "COAT-GREEN", "0614141000029", 39.99},
        {"blue", "COAT-BLUE", "0614141000036", 44.99}
      ] do
    %SchemaOrg.Product{
      name: "Wool winter coat, #{color}",
      description: "A #{color} wool coat for cold weather.",
      image: "https://example.com/coat-#{color}.jpg",
      sku: sku,
      gtin: gtin,
      color: color,
      offers: %SchemaOrg.Offer{
        url: "https://example.com/coat?color=#{color}",
        price: price,
        price_currency: "USD",
        availability: SchemaOrg.ItemAvailability.in_stock(),
        item_condition: SchemaOrg.OfferItemCondition.new_condition(),
        shipping_details: SchemaOrg.ref(shipping),
        has_merchant_return_policy: SchemaOrg.ref(returns)
      }
    }
  end

group = %SchemaOrg.ProductGroup{
  name: "Wool winter coat",
  description: "Wool coat for cold weather.",
  url: "https://example.com/coat",
  brand: %SchemaOrg.Brand{name: "Acme"},
  product_group_id: "COAT",
  varies_by: ["https://schema.org/color"],
  has_variant: variants
}

SchemaOrg.to_json_ld([group, shipping, returns])
```

produces:

```json
{
  "@context": "https://schema.org",
  "@graph": [
    {
      "@type": "ProductGroup",
      "name": "Wool winter coat",
      "description": "Wool coat for cold weather.",
      "url": "https://example.com/coat",
      "brand": { "@type": "Brand", "name": "Acme" },
      "productGroupID": "COAT",
      "variesBy": ["https://schema.org/color"],
      "hasVariant": [
        {
          "@type": "Product",
          "name": "Wool winter coat, green",
          "description": "A green wool coat for cold weather.",
          "image": "https://example.com/coat-green.jpg",
          "sku": "COAT-GREEN",
          "gtin": "0614141000029",
          "color": "green",
          "offers": {
            "@type": "Offer",
            "url": "https://example.com/coat?color=green",
            "price": 39.99,
            "priceCurrency": "USD",
            "availability": "https://schema.org/InStock",
            "itemCondition": "https://schema.org/NewCondition",
            "shippingDetails": { "@id": "https://example.com/coat#shipping" },
            "hasMerchantReturnPolicy": { "@id": "https://example.com/coat#returns" }
          }
        },
        {
          "@type": "Product",
          "name": "Wool winter coat, blue",
          "description": "A blue wool coat for cold weather.",
          "image": "https://example.com/coat-blue.jpg",
          "sku": "COAT-BLUE",
          "gtin": "0614141000036",
          "color": "blue",
          "offers": {
            "@type": "Offer",
            "url": "https://example.com/coat?color=blue",
            "price": 44.99,
            "priceCurrency": "USD",
            "availability": "https://schema.org/InStock",
            "itemCondition": "https://schema.org/NewCondition",
            "shippingDetails": { "@id": "https://example.com/coat#shipping" },
            "hasMerchantReturnPolicy": { "@id": "https://example.com/coat#returns" }
          }
        }
      ]
    },
    {
      "@type": "OfferShippingDetails",
      "@id": "https://example.com/coat#shipping",
      "shippingRate": { "@type": "MonetaryAmount", "value": 4.99, "currency": "USD" },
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
    {
      "@type": "MerchantReturnPolicy",
      "@id": "https://example.com/coat#returns",
      "applicableCountry": "US",
      "returnPolicyCategory": "https://schema.org/MerchantReturnFiniteReturnWindow",
      "merchantReturnDays": 60
    }
  ]
}
```

[Google's rules for variants](https://developers.google.com/search/docs/appearance/structured-data/product-variants)
(checked on 2026-12-22):

- The group needs a `name` and an identifier: `product_group_id` on the group, or
  `in_product_group_with_id` on each variant.
- Each variant needs its own identifier (`sku` or `gtin`) and a URL that opens the page with
  that variant selected.
- `varies_by` takes the full URL of the property. Google supports `color`, `size`, `material`,
  `pattern`, `suggestedAge` and `suggestedGender`.
- Give each variant a more specific name than the group.
- Everything else about a variant follows the rules for
  [an ordinary product](ecommerce-product.md).

This markup is for a shop that shows all variants on one page. If each variant has its own
page, leave out the `url` of the group. Google's page shows an example.

## Embed it in a page

Use `SchemaOrg.to_script_tag([group, shipping, returns])`, or in a Phoenix HEEx template (needs `:phoenix_live_view`):

```heex
<SchemaOrg.HTML.json_ld data={[@group, @shipping, @returns]} />
```
