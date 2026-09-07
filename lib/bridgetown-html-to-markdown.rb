# frozen_string_literal: true

require "bridgetown"
require_relative "bridgetown-html-to-markdown/version"
require_relative "bridgetown-html-to-markdown/builder"

begin
  require "rack/mime"
  Rack::Mime::MIME_TYPES[".md"] = "text/markdown; charset=utf-8"
  Rack::Mime::MIME_TYPES[".markdown"] = "text/markdown; charset=utf-8"
rescue LoadError
  # Rack not present
end

module BridgetownHtmlToMarkdown
end

Bridgetown.initializer :"bridgetown-html-to-markdown" do |config, **options|
  if defined?(Rack::Mime)
    Rack::Mime::MIME_TYPES[".md"] = "text/markdown; charset=utf-8"
    Rack::Mime::MIME_TYPES[".markdown"] = "text/markdown; charset=utf-8"
  end

  if config.respond_to?(:set)
    config.set :html_to_markdown, options
  elsif config.respond_to?(:[]=)
    config[:html_to_markdown] = options
  end
  config.builder(BridgetownHtmlToMarkdown::Builder) if config.respond_to?(:builder)
end

