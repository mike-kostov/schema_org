# Profile page

Use `ProfilePage` for a page about one person or organization that belongs to your site: an
author page, an "About me" page or a user profile on a forum.

```elixir
page = %SchemaOrg.ProfilePage{
  date_created: ~U[2024-03-01 09:00:00Z],
  date_modified: ~U[2026-06-30 08:00:00Z],
  main_entity: %SchemaOrg.Person{
    id: "https://example.com/authors/jane#person",
    name: "Jane Doe",
    alternate_name: "janedoe",
    description: "Writes about Elixir and structured data.",
    image: "https://example.com/authors/jane.jpg",
    same_as: ["https://social.example/@jane", "https://code.example/jane"],
    interaction_statistic: %SchemaOrg.InteractionCounter{
      interaction_type: "https://schema.org/FollowAction",
      user_interaction_count: 1520
    },
    agent_interaction_statistic: %SchemaOrg.InteractionCounter{
      interaction_type: "https://schema.org/WriteAction",
      user_interaction_count: 48
    }
  }
}

SchemaOrg.to_json_ld(page)
```

produces:

```json
{
  "@context": "https://schema.org",
  "@type": "ProfilePage",
  "dateCreated": "2024-03-01T09:00:00Z",
  "dateModified": "2026-06-30T08:00:00Z",
  "mainEntity": {
    "@type": "Person",
    "@id": "https://example.com/authors/jane#person",
    "name": "Jane Doe",
    "alternateName": "janedoe",
    "description": "Writes about Elixir and structured data.",
    "image": "https://example.com/authors/jane.jpg",
    "sameAs": ["https://social.example/@jane", "https://code.example/jane"],
    "interactionStatistic": {
      "@type": "InteractionCounter",
      "interactionType": "https://schema.org/FollowAction",
      "userInteractionCount": 1520
    },
    "agentInteractionStatistic": {
      "@type": "InteractionCounter",
      "interactionType": "https://schema.org/WriteAction",
      "userInteractionCount": 48
    }
  }
}
```

[Google's rules for profile pages](https://developers.google.com/search/docs/appearance/structured-data/profile-page)
(checked on 2026-12-22):

- `main_entity` is required: a `Person` or an `Organization` with a `name`. Put a social media
  handle in `alternate_name`, unless it is the only name you have.
- `interaction_statistic` counts what others do, such as the followers of this person.
  Count only what happens on your own site, not followers on a social network.
  `agent_interaction_statistic` counts what the person does, such as the posts they wrote.
- Don't use it for the home page of a shop.

Point to the page from your articles with the `url` of the author, as in
[Single article](blog-article.md).

## Embed it in a page

Use `SchemaOrg.to_script_tag(page)`, or in a Phoenix HEEx template (needs `:phoenix_live_view`):

```heex
<SchemaOrg.HTML.json_ld data={@page} />
```
