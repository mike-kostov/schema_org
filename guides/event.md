# Event

For a concert, workshop, exhibition or anything else that happens at a set time, use `Event`
or one of its subtypes, such as `MusicEvent`, `TheaterEvent` or `EducationEvent`:

```elixir
concert = %SchemaOrg.MusicEvent{
  name: "Jazz in the Park",
  description: "The Acme Trio plays two sets of jazz standards on the open-air stage.",
  url: "https://example.com/events/jazz-in-the-park-2027-06-12",
  image: [
    "https://example.com/jazz-16x9.jpg",
    "https://example.com/jazz-4x3.jpg",
    "https://example.com/jazz-1x1.jpg"
  ],
  start_date: "2027-06-12T19:00:00-04:00",
  end_date: "2027-06-12T22:00:00-04:00",
  event_status: SchemaOrg.EventStatusType.event_scheduled(),
  location: %SchemaOrg.Place{
    name: "Acme Park Stage",
    address: %SchemaOrg.PostalAddress{
      street_address: "148 W 51st St",
      address_locality: "New York",
      address_region: "NY",
      postal_code: "10019",
      address_country: "US"
    }
  },
  offers: [
    %SchemaOrg.Offer{
      name: "Standard",
      url: "https://example.com/events/jazz-in-the-park-2027-06-12/tickets",
      price: 25,
      price_currency: "USD",
      availability: SchemaOrg.ItemAvailability.in_stock(),
      valid_from: "2027-03-01T10:00:00-05:00"
    },
    %SchemaOrg.Offer{
      name: "Front row",
      url: "https://example.com/events/jazz-in-the-park-2027-06-12/tickets",
      price: 60,
      price_currency: "USD",
      availability: SchemaOrg.ItemAvailability.sold_out(),
      valid_from: "2027-03-01T10:00:00-05:00"
    }
  ],
  performer: %SchemaOrg.PerformingGroup{name: "Acme Trio"},
  organizer: %SchemaOrg.Organization{name: "Acme Concerts", url: "https://example.com/"}
}

SchemaOrg.to_json_ld(concert)
```

produces:

```json
{
  "@context": "https://schema.org",
  "@type": "MusicEvent",
  "name": "Jazz in the Park",
  "description": "The Acme Trio plays two sets of jazz standards on the open-air stage.",
  "url": "https://example.com/events/jazz-in-the-park-2027-06-12",
  "image": [
    "https://example.com/jazz-16x9.jpg",
    "https://example.com/jazz-4x3.jpg",
    "https://example.com/jazz-1x1.jpg"
  ],
  "startDate": "2027-06-12T19:00:00-04:00",
  "endDate": "2027-06-12T22:00:00-04:00",
  "eventStatus": "https://schema.org/EventScheduled",
  "location": {
    "@type": "Place",
    "name": "Acme Park Stage",
    "address": {
      "@type": "PostalAddress",
      "streetAddress": "148 W 51st St",
      "addressLocality": "New York",
      "addressRegion": "NY",
      "postalCode": "10019",
      "addressCountry": "US"
    }
  },
  "offers": [
    {
      "@type": "Offer",
      "name": "Standard",
      "url": "https://example.com/events/jazz-in-the-park-2027-06-12/tickets",
      "price": 25,
      "priceCurrency": "USD",
      "availability": "https://schema.org/InStock",
      "validFrom": "2027-03-01T10:00:00-05:00"
    },
    {
      "@type": "Offer",
      "name": "Front row",
      "url": "https://example.com/events/jazz-in-the-park-2027-06-12/tickets",
      "price": 60,
      "priceCurrency": "USD",
      "availability": "https://schema.org/SoldOut",
      "validFrom": "2027-03-01T10:00:00-05:00"
    }
  ],
  "performer": { "@type": "PerformingGroup", "name": "Acme Trio" },
  "organizer": { "@type": "Organization", "name": "Acme Concerts", "url": "https://example.com/" }
}
```

[Google's rules for events](https://developers.google.com/search/docs/appearance/structured-data/event)
(checked on 2026-12-22):

- **Required:** `name`, `start_date` and a `location` with an `address`.
- **One page per event.** Each event needs its own URL, with the markup on that page. If a
  show plays on several days with separate tickets, each day is an event.
- **The name** is the title of the event, without the venue, performers, price or a
  promotion. Those have their own fields.
- **Tickets:** one `Offer` per kind of ticket, with the price including fees. For a free event,
  set `price: 0`. `valid_from` is the moment the sale starts.
- **Not eligible:** online-only events, events only for members or invited guests, school events
  where the participants and audience are mainly children, and things that aren't events, such
  as opening hours or discounts.

The other fields are optional. Leave out what doesn't apply, such as `performer` for a workshop.

## Where Google shows events

Google's event search
[isn't available everywhere](https://developers.google.com/search/docs/appearance/structured-data/event#region-availability)
(checked on 2026-12-22). It covers Australia, Brazil, Canada, Germany, India, Latin America,
Spain, the United Kingdom and the United States, each in one language, such as English in Canada
and India. The markup is valid in other countries too, but don't expect this result there.

In the European Economic Area and South Africa, a page that lists at least three events can
appear as a
[carousel, which is in beta](https://developers.google.com/search/docs/appearance/structured-data/carousels-beta)
(checked on 2026-12-22). Google asks you to fill in an interest form first; the page has the
links. [Collection page](collection-page.md) shows how to build the list: use an `Event` with a
`name`, `image` and `url` as the `item`.

## Dates and time zones

- **With a time:** include the offset from UTC, as above, or pass a `DateTime`. A
  `NaiveDateTime` has no offset, and Google then uses the time zone of the location.
- **Without a time:** if you know only the day, or the event lasts all day, pass a `Date` such as
  `~D[2027-06-12]`. Don't use midnight: Google reads it as the start time.

## Cancelled and moved events

Keep the page and all other fields, and change `event_status`:

| What happened | `event_status` | Dates |
|---|---|---|
| Cancelled | `SchemaOrg.EventStatusType.event_cancelled()` | Keep the original dates |
| Postponed, new date unknown | `SchemaOrg.EventStatusType.event_postponed()` | Keep the original dates |
| Moved to a new date | `SchemaOrg.EventStatusType.event_rescheduled()` | Set the new dates, and the old start as `previous_start_date` |

```elixir
rescheduled = %{
  concert
  | event_status: SchemaOrg.EventStatusType.event_rescheduled(),
    start_date: "2027-06-19T19:00:00-04:00",
    end_date: "2027-06-19T22:00:00-04:00",
    previous_start_date: concert.start_date
}
```

## Embed it in a page

Use `SchemaOrg.to_script_tag(concert)`, or in a Phoenix HEEx template (needs `:phoenix_live_view`):

```heex
<SchemaOrg.HTML.json_ld data={@concert} />
```
