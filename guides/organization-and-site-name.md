# Organization and site name

The markup of a home page says who runs the site and what it is called. For a shop, it can
also hold the return and shipping policies that apply to every product.

```elixir
shop = %SchemaOrg.OnlineStore{
  id: "https://example.com/#organization",
  name: "Acme",
  legal_name: "Acme Inc.",
  url: "https://example.com/",
  logo: "https://example.com/logo.png",
  description: "Chairs and desks for home offices.",
  same_as: ["https://social.example/@acme", "https://video.example/@acme"],
  contact_point: %SchemaOrg.ContactPoint{
    contact_type: "customer service",
    telephone: "+1-401-555-1212",
    email: "support@example.com"
  },
  has_merchant_return_policy: %SchemaOrg.MerchantReturnPolicy{
    id: "https://example.com/#returns",
    applicable_country: "US",
    return_policy_country: "US",
    return_policy_category:
      SchemaOrg.MerchantReturnEnumeration.merchant_return_finite_return_window(),
    merchant_return_days: 30,
    return_method: SchemaOrg.ReturnMethodEnumeration.return_by_mail(),
    return_fees: SchemaOrg.ReturnFeesEnumeration.free_return(),
    refund_type: SchemaOrg.RefundTypeEnumeration.full_refund()
  },
  has_shipping_service: %SchemaOrg.ShippingService{
    id: "https://example.com/#shipping",
    name: "Standard shipping",
    fulfillment_type: SchemaOrg.FulfillmentTypeEnumeration.fulfillment_type_delivery(),
    handling_time: %SchemaOrg.ServicePeriod{
      duration: %SchemaOrg.QuantitativeValue{min_value: 0, max_value: 1, unit_code: "DAY"}
    },
    shipping_conditions: %SchemaOrg.ShippingConditions{
      shipping_destination: %SchemaOrg.DefinedRegion{address_country: "US"},
      shipping_rate: %SchemaOrg.MonetaryAmount{value: 9.99, currency: "USD"},
      transit_time: %SchemaOrg.ServicePeriod{
        duration: %SchemaOrg.QuantitativeValue{min_value: 1, max_value: 5, unit_code: "DAY"}
      }
    }
  }
}

site = %SchemaOrg.WebSite{
  id: "https://example.com/#website",
  name: "Acme",
  alternate_name: ["Acme Chairs", "example.com"],
  url: "https://example.com/",
  publisher: SchemaOrg.ref(shop)
}

SchemaOrg.to_json_ld([site, shop])
```

produces:

```json
{
  "@context": "https://schema.org",
  "@graph": [
    {
      "@type": "WebSite",
      "@id": "https://example.com/#website",
      "name": "Acme",
      "alternateName": ["Acme Chairs", "example.com"],
      "url": "https://example.com/",
      "publisher": { "@id": "https://example.com/#organization" }
    },
    {
      "@type": "OnlineStore",
      "@id": "https://example.com/#organization",
      "name": "Acme",
      "legalName": "Acme Inc.",
      "url": "https://example.com/",
      "logo": "https://example.com/logo.png",
      "description": "Chairs and desks for home offices.",
      "sameAs": ["https://social.example/@acme", "https://video.example/@acme"],
      "contactPoint": {
        "@type": "ContactPoint",
        "contactType": "customer service",
        "telephone": "+1-401-555-1212",
        "email": "support@example.com"
      },
      "hasMerchantReturnPolicy": {
        "@type": "MerchantReturnPolicy",
        "@id": "https://example.com/#returns",
        "applicableCountry": "US",
        "returnPolicyCountry": "US",
        "returnPolicyCategory": "https://schema.org/MerchantReturnFiniteReturnWindow",
        "merchantReturnDays": 30,
        "returnMethod": "https://schema.org/ReturnByMail",
        "returnFees": "https://schema.org/FreeReturn",
        "refundType": "https://schema.org/FullRefund"
      },
      "hasShippingService": {
        "@type": "ShippingService",
        "@id": "https://example.com/#shipping",
        "name": "Standard shipping",
        "fulfillmentType": "https://schema.org/FulfillmentTypeDelivery",
        "handlingTime": {
          "@type": "ServicePeriod",
          "duration": {
            "@type": "QuantitativeValue",
            "minValue": 0,
            "maxValue": 1,
            "unitCode": "DAY"
          }
        },
        "shippingConditions": {
          "@type": "ShippingConditions",
          "shippingDestination": { "@type": "DefinedRegion", "addressCountry": "US" },
          "shippingRate": { "@type": "MonetaryAmount", "value": 9.99, "currency": "USD" },
          "transitTime": {
            "@type": "ServicePeriod",
            "duration": {
              "@type": "QuantitativeValue",
              "minValue": 1,
              "maxValue": 5,
              "unitCode": "DAY"
            }
          }
        }
      }
    }
  ]
}
```

Google's rules below were checked on 2026-12-22.

## Site name

A `WebSite` node on the home page tells Google
[which site name you prefer](https://developers.google.com/search/docs/appearance/site-names).
Google also looks at the title, headings and `og:site_name` of that page, so use the same name
everywhere. It may still choose another one.

- `name` and `url` are required. The URL is that of the home page, such as
  `https://example.com/`.
- There is one name per domain or subdomain. A subdirectory such as `example.com/blog`
  can't have its own.
- `alternate_name` lists other names in order of preference, in case Google can't use the
  first one.

## Organization

- [Google requires no property](https://developers.google.com/search/docs/appearance/structured-data/organization),
  so add those that apply to you. Use the most specific type, such as `OnlineStore` for a
  web shop, and the same `name` as for the site.
- Put the node on the home page or on one page about the organization, not on every page.
- The logo must be at least 112 × 112 pixels.

## Shop-wide policies

- [A return policy](https://developers.google.com/search/docs/appearance/structured-data/return-policy)
  needs `applicable_country` and `return_policy_category`. A limited return window also needs
  `merchant_return_days`. Alternatively, give only `merchant_return_link`, the URL of the page
  with your policy.
- [A shipping policy](https://developers.google.com/search/docs/appearance/structured-data/shipping-policy)
  needs `shipping_conditions`. Pass a list for different countries or order values.
- An offer with its own policy overrides the shop-wide one. To refer to a shop-wide policy
  from an offer, see [E-commerce product page](ecommerce-product.md).

## Embed it in a page

Use `SchemaOrg.to_script_tag([site, shop])`, or in a Phoenix HEEx template (needs `:phoenix_live_view`):

```heex
<SchemaOrg.HTML.json_ld data={[@site, @shop]} />
```
