# BridgetownHtmlToMarkdown

A [Bridgetown](https://www.bridgetownrb.com/) plugin that automatically generates a `.md` Markdown file for every rendered `.html` file during the site build process, powered by the fast Rust-backed [`html-to-markdown`](https://github.com/thewhodidthis/html-to-markdown) gem.

## Installation

Add this gem to your Bridgetown site's `Gemfile`:

```ruby
# Gemfile
gem "bridgetown-html-to-markdown", path: "../bridgetown-html-to-markdown" # or from git / rubygems
```

And then execute:

```bash
bundle install
```

## Usage

In your Bridgetown site's `config/initializers.rb`, add:

```ruby
init :"bridgetown-html-to-markdown"
```

When you run `bridgetown build` (or `bridgetown start`), the plugin hooks into `:site, :post_write` to convert every generated `.html` file in `output/` into a matching `.md` file in the same directory (e.g. `output/index.html` -> `output/index.md`).

## Development

After checking out the repo, run `bin/setup` to install dependencies. Then, run `rake test` to run the tests.

## License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).
