# frozen_string_literal: true

require "bridgetown"
require_relative "bridgetown-html-to-markdown/version"
require_relative "bridgetown-html-to-markdown/builder"

module BridgetownHtmlToMarkdown
end

Bridgetown.initializer :"bridgetown-html-to-markdown" do |config|
  config.builder BridgetownHtmlToMarkdown::Builder
end
