# BridgetownHtmlToMarkdown

A [Bridgetown](https://www.bridgetownrb.com/) plugin that automatically generates a `.md` Markdown file for every rendered `.html` file during the site build process, powered by the fast Rust-backed [`html-to-markdown`](https://github.com/thewhodidthis/html-to-markdown) gem.

## Features

- Converts rendered HTML pages to Markdown on `:site, :post_write`.
- Generates dual paths for nested pages (e.g., `categories/index.html` creates both `categories/index.md` and `categories.md`).
- Skips redirect pages (any page with a `<meta http-equiv="refresh">` tag).
- Strips interactive dialogs/lightboxes while allowing selective preservation.
- Strips elements marked `aria-hidden="true"` (decorative avatars, icons, etc.).
- Extracts SVG accessibility labels (`aria-label`, `alt`, `<title>`) and strips noisy inline SVG vector data.
- Cleans spacing around inline formatting, links that follow inline elements, and adjacent navigation links.
- Copies output files to additional paths after the build (e.g. `llms.txt` to `agents.md`).
- Supports custom regex/string replacements prior to Markdown conversion.
- Registers `text/markdown; charset=utf-8` MIME type for Rack-based Bridgetown servers to prevent character encoding issues in browsers.

## Installation

Add the gem to your Bridgetown application:

```bash
bundle add bridgetown-html-to-markdown
```

Or add it directly to your `Gemfile`:

```ruby
gem "bridgetown-html-to-markdown", "~> 0.2.0"
```

## Usage

In your Bridgetown site's `config/initializers.rb`:

```ruby
init :"bridgetown-html-to-markdown"
```

### Configuration Options

You can pass options directly to `init`:

```ruby
init :"bridgetown-html-to-markdown",
  # Custom string or regex replacements before markdown conversion
  replacements: {
    /<section class="interactive-tool".*?<\/section>/m => "<p>Please see our catalog for details.</p>"
  },

  # Glob patterns of files to exclude (default includes 404.html, 500.html, search verification files)
  exclude_files: ["google*.html", "404.html", "500.html", "BingSiteAuth.xml"],

  # Glob patterns of files to include even if they match exclude_files
  include_files: ["404.html"],

  # Skip pages that redirect via <meta http-equiv="refresh"> (default: true)
  skip_redirects: true,

  # Strip <dialog> elements (default: true)
  exclude_dialogs: true,

  # Preserve specific dialogs by CSS selector (id or class)
  preserve_dialog_selectors: ["#contact-dialog"],

  # Strip elements marked aria-hidden="true" along with their contents (default: true)
  strip_aria_hidden: true,

  # Extract aria-label, alt, or <title> from SVGs and strip svg markup (default: true)
  extract_svg_labels: true,

  # Clean spacing between adjacent inline tags and links (default: true)
  clean_spacing: true,

  # Copy output files verbatim to one or more paths, relative to the output folder
  copy_files: { "llms.txt" => "agents.md" }
```

Alternatively, options can be set in `config/bridgetown.config.yml`:

```yaml
html_to_markdown:
  exclude_dialogs: true
  clean_spacing: true
```

### Example: Yelp review embeds

Yelp's embed code is a `span.yelp-review` that its script swaps for an iframe in the browser, so the built HTML only holds a "Read Mason W.'s review of … on Yelp" line with four links. This replacement reduces it to a single link to the review:

```ruby
init :"bridgetown-html-to-markdown",
  replacements: {
    %r{<span class="yelp-review" data-review-id[^>]*>.*?<a\b[^>]*>(.*?)</a>.*?<a href="([^"]*hrid=[^"]*)".*?</span>}m =>
      '<span><a href="\2">\1’s review on Yelp</a></span>'
  }
```

`\1` is the reviewer's name (the first link) and `\2` is the review URL (the link containing `hrid=`). The result is:

```markdown
[Mason W.’s review on Yelp](https://www.yelp.com/biz/pelle-construction-chandler-3?hrid=oeL_Ox2wDRdtEOBATX6xGw)
```

## Development

After checking out the repository, run `bin/setup` to install dependencies. Then run `bundle exec rake` to run tests and code style checks.

## License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).
