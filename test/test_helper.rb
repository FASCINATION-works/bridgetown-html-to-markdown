# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../lib", __dir__)
require "minitest/autorun"
require "bridgetown"

Bridgetown.begin!

require "bridgetown-html-to-markdown"
