# frozen_string_literal: true

require_relative "lib/bridgetown-html-to-markdown/version"

Gem::Specification.new do |spec|
  spec.name = "bridgetown-html-to-markdown"
  spec.version = BridgetownHtmlToMarkdown::VERSION
  spec.authors = ["Marc Heiligers"]
  spec.email = ["marc@eternal.co.za"]

  spec.summary = "Bridgetown plugin to generate a .md file for every html file when building"
  spec.description = "A Bridgetown plugin that converts rendered HTML files into Markdown files alongside each HTML file using the html-to-markdown converter."
  spec.homepage = "https://github.com/marcheiligers/bridgetown-html-to-markdown"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.2.0"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage

  gemspec = File.basename(__FILE__)
  spec.files = IO.popen(%w[git ls-files -z], chdir: __dir__, err: IO::NULL) do |ls|
    ls.readlines("\x0", chomp: true).reject do |f|
      (f == gemspec) ||
        f.start_with?(*%w[bin/ Gemfile .gitignore test/ .github/ .rubocop.yml])
    end
  end
  spec.require_paths = ["lib"]

  spec.add_dependency "bridgetown", ">= 2.0.0"
  spec.add_dependency "html-to-markdown", ">= 3.0"
end
