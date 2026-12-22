# Article with a video clip

Put a `VideoObject` in the article's `video` property to describe a video on the page:

```elixir
article = %SchemaOrg.Article{
  headline: "Watch: building schema_org",
  date_published: ~U[2026-06-30 08:00:00Z],
  author: %SchemaOrg.Person{name: "Mike Kostov", url: "https://example.com/authors/mike"},
  video: %SchemaOrg.VideoObject{
    name: "Building schema_org",
    description: "A walkthrough of the code generator.",
    thumbnail_url: "https://example.com/thumb.jpg",
    upload_date: ~U[2026-06-30 08:00:00Z],
    duration: "PT8M30S",
    content_url: "https://example.com/video.mp4",
    embed_url: "https://example.com/embed/abc",
    has_part: [
      %SchemaOrg.Clip{
        name: "Reading the vocabulary",
        start_offset: 30,
        end_offset: 150,
        url: "https://example.com/building-schema-org?t=30"
      },
      %SchemaOrg.Clip{
        name: "Rendering the modules",
        start_offset: 150,
        end_offset: 510,
        url: "https://example.com/building-schema-org?t=150"
      }
    ]
  }
}

SchemaOrg.to_json_ld(article)
```

produces:

```json
{
  "@context": "https://schema.org",
  "@type": "Article",
  "headline": "Watch: building schema_org",
  "datePublished": "2026-06-30T08:00:00Z",
  "author": {
    "@type": "Person",
    "name": "Mike Kostov",
    "url": "https://example.com/authors/mike"
  },
  "video": {
    "@type": "VideoObject",
    "name": "Building schema_org",
    "description": "A walkthrough of the code generator.",
    "thumbnailUrl": "https://example.com/thumb.jpg",
    "uploadDate": "2026-06-30T08:00:00Z",
    "duration": "PT8M30S",
    "contentUrl": "https://example.com/video.mp4",
    "embedUrl": "https://example.com/embed/abc",
    "hasPart": [
      {
        "@type": "Clip",
        "name": "Reading the vocabulary",
        "startOffset": 30,
        "endOffset": 150,
        "url": "https://example.com/building-schema-org?t=30"
      },
      {
        "@type": "Clip",
        "name": "Rendering the modules",
        "startOffset": 150,
        "endOffset": 510,
        "url": "https://example.com/building-schema-org?t=150"
      }
    ]
  }
}
```

[Google's rules for videos](https://developers.google.com/search/docs/appearance/structured-data/video)
(checked on 2026-12-22):

- **Required:** `name`, `thumbnail_url` and `upload_date`. Include the time zone in the date.
- **Recommended:** `description`, `duration`, and `content_url` or `embed_url`. Google
  prefers `content_url`, the video file itself.

`duration` is an [ISO 8601 duration](https://en.wikipedia.org/wiki/ISO_8601#Durations)
(`PT8M30S` is 8 min 30 s), or an Elixir `Duration` such as `Duration.new!(minute: 8, second: 30)`.
For several videos, pass a list to `video`.

## Key moments

Google can show links to parts of a video. There are two ways to describe them:

- **You choose the moments:** add a `Clip` for each one, as above. `name`, `start_offset` (in
  seconds) and `url` are required. The URL is the page of the video plus the start time.
- **Google finds the moments:** use a `SeekToAction` to say how your URLs contain the time.
  Google must be able to fetch the video file:

```elixir
video = %SchemaOrg.VideoObject{
  name: "Building schema_org",
  thumbnail_url: "https://example.com/thumb.jpg",
  upload_date: ~U[2026-06-30 08:00:00Z],
  content_url: "https://example.com/video.mp4",
  potential_action: %SchemaOrg.SeekToAction{
    target: "https://example.com/building-schema-org?t={seek_to_second_number}",
    inputs: [start_offset: "required name=seek_to_second_number"]
  }
}

SchemaOrg.to_json_ld(video)
```

produces:

```json
{
  "@context": "https://schema.org",
  "@type": "VideoObject",
  "name": "Building schema_org",
  "thumbnailUrl": "https://example.com/thumb.jpg",
  "uploadDate": "2026-06-30T08:00:00Z",
  "contentUrl": "https://example.com/video.mp4",
  "potentialAction": {
    "@type": "SeekToAction",
    "target": "https://example.com/building-schema-org?t={seek_to_second_number}",
    "startOffset-input": "required name=seek_to_second_number"
  }
}
```

## Embed it in a page

```elixir
SchemaOrg.to_script_tag(article)   # HTML-safe <script type="application/ld+json"> string
```

In a Phoenix HEEx template (needs `:phoenix_live_view`):

```heex
<SchemaOrg.HTML.json_ld data={@article} />
```
