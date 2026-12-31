# frozen_string_literal: true

require "fileutils"
require "html_to_markdown"

module BridgetownHtmlToMarkdown
  class Builder < Bridgetown::Builder
    DEFAULT_EXCLUDED_FILES = [
      "google*.html",
      "404.html",
      "500.html",
      "yandex_*.html",
      "BingSiteAuth.xml"
    ].freeze

    VOID_ELEMENTS = %w[area base br col embed hr img input link meta source track wbr].freeze
    ARIA_HIDDEN_TAG = /<([a-z][a-z0-9-]*)\b[^>]*?\baria-hidden\s*=\s*(["'])true\2[^>]*>/i
    META_REFRESH_TAG = /<meta\b[^>]*?\bhttp-equiv\s*=\s*["']?refresh\b/i

    def initialize(name = nil, current_site = nil)
      current_site ||= Bridgetown::Current.site || Struct.new(:config).new(Bridgetown::Configuration.new)
      super(name, current_site)
    end

    def build
      hook :site, :post_write do |site|
        convert_site_html(site)
      end
    end

    def convert_site_html(site, converter: HtmlToMarkdown)
      options = html_to_markdown_options(site)
      html_files = Dir.glob(File.join(site.dest, "**", "*.html"))

      html_files.each do |html_path|
        next if excluded_file?(html_path, dest_dir: site.dest, options: options)

        convert_html_file(html_path, dest_dir: site.dest, converter: converter, options: options)
      end

      copy_files(site.dest, options[:copy_files] || {})
    end

    def copy_files(dest_dir, copies)
      copies.flat_map do |source, targets|
        source_path = File.join(dest_dir, source.to_s)
        unless File.exist?(source_path)
          Bridgetown.logger.warn("HtmlToMarkdown:", "Cannot copy missing #{source}") if Bridgetown.respond_to?(:logger)
          next []
        end

        Array(targets).map do |target|
          target_path = File.join(dest_dir, target.to_s)
          FileUtils.mkdir_p(File.dirname(target_path))
          FileUtils.cp(source_path, target_path)
          Bridgetown.logger.info("HtmlToMarkdown:", "Copied #{source} to #{target}") if Bridgetown.respond_to?(:logger)
          target_path
        end
      end
    end

    def convert_html_file(html_path, dest_dir: nil, converter: HtmlToMarkdown, options: {})
      md_paths = destination_md_paths(html_path, dest_dir: dest_dir)
      html_content = File.read(html_path, encoding: "UTF-8")
      return [] if options.fetch(:skip_redirects, true) && redirect_page?(html_content)

      markdown = convert_string(html_content, converter: converter, options: options)

      md_paths.each do |md_path|
        File.write(md_path, markdown, encoding: "UTF-8")

        if Bridgetown.respond_to?(:logger)
          rel_path = dest_dir ? md_path.delete_prefix(dest_dir.to_s) : md_path
          Bridgetown.logger.info("HtmlToMarkdown:", "Generated #{rel_path}")
        end
      end

      md_paths
    rescue StandardError => e
      Bridgetown.logger.error("HtmlToMarkdown:", "Failed to convert #{html_path}: #{e.message}") if Bridgetown.respond_to?(:logger)
      nil
    end

    def convert_string(html, converter: HtmlToMarkdown, options: {})
      cleaned_html = clean_html(html, options: options)

      result = if defined?(HtmlToMarkdown::ConversionOptions) && converter == HtmlToMarkdown
                 conv_opts = HtmlToMarkdown::ConversionOptions.new(strip_tags: ["svg"])
                 converter.convert(cleaned_html, conv_opts)
               else
                 converter.convert(cleaned_html)
               end

      result.respond_to?(:content) ? result.content : result.to_s
    end

    def clean_html(html, options: {})
      cleaned = html.to_s

      # Custom replacements first
      replacements = options[:replacements] || {}
      replacements.each do |target, replacement|
        pattern = if target.is_a?(Regexp)
                    target
                  elsif target.is_a?(String) && target =~ /\A\(\?([a-z-]*):(.*)\)\z/m
                    flags = 0
                    active_flags = Regexp.last_match(1).split("-").first || ""
                    flags |= Regexp::MULTILINE if active_flags.include?("m")
                    flags |= Regexp::IGNORECASE if active_flags.include?("i")
                    Regexp.new(Regexp.last_match(2), flags)
                  else
                    target
                  end

        cleaned = cleaned.gsub(pattern, replacement)
      end

      # Clean dialogs if exclude_dialogs is enabled (default true)
      if options.fetch(:exclude_dialogs, true)
        preserve_selectors = Array(options[:preserve_dialog_selectors])
        cleaned = clean_dialogs(cleaned, preserve_selectors: preserve_selectors)
      end

      # Strip elements hidden from assistive technology (default true)
      cleaned = strip_aria_hidden(cleaned) if options.fetch(:strip_aria_hidden, true)

      # Extract or strip SVGs if enabled (default true)
      cleaned = extract_or_strip_svgs(cleaned) if options.fetch(:extract_svg_labels, true)

      # Clean spacing between adjacent tags if enabled (default true)
      cleaned = clean_spacing(cleaned) if options.fetch(:clean_spacing, true)

      cleaned
    end

    def clean_dialogs(html, preserve_selectors: [])
      html.to_s.gsub(%r{<dialog\b([^>]*?)>(.*?)</dialog>}mi) do |match|
        attrs = Regexp.last_match(1) || ""
        preserved = preserve_selectors.any? do |sel|
          if sel.start_with?("#")
            attrs =~ /\bid\s*=\s*["']#{Regexp.escape(sel[1..])}["']/i
          elsif sel.start_with?(".")
            attrs =~ /\bclass\s*=\s*["'][^"']*\b#{Regexp.escape(sel[1..])}\b[^"']*["']/i
          else
            attrs.include?(sel)
          end
        end

        preserved ? match : ""
      end
    end

    def strip_aria_hidden(html)
      html = html.to_s
      output = +""
      pos = 0

      while (match = ARIA_HIDDEN_TAG.match(html, pos))
        output << html[pos...match.begin(0)]
        pos = aria_hidden_element_end(html, match)
      end

      output << html[pos..]
    end

    def clean_spacing(html)
      # Ensure whitespace between adjacent inline formatting tags
      cleaned = html.to_s.gsub(%r{(</(?:strong|b|em|i|small)>)\s*(<(?:strong|b|em|i|small)>)}i, '\1 \2')
      # Ensure whitespace between an inline element and a link that follows it
      cleaned = cleaned.gsub(%r{(</(?:strong|b|em|i|small|span)>)\s*(<a\b)}i, '\1 \2')
      # Ensure line break between adjacent anchor tags in navigation/headers
      cleaned.gsub(%r{(</a>)\s*(<a\b)}i, "\\1<br>\\2")
    end

    def redirect_page?(html)
      html.to_s.match?(META_REFRESH_TAG)
    end

    def excluded_file?(html_path, dest_dir: nil, options: {})
      file_name = File.basename(html_path)
      rel_path = dest_dir ? html_path.delete_prefix(dest_dir.to_s).delete_prefix("/") : file_name

      include_patterns = Array(options[:include_files])
      return false if include_patterns.any? { |pat| File.fnmatch?(pat, file_name) || File.fnmatch?(pat, rel_path) }

      exclude_patterns = options.key?(:exclude_files) ? Array(options[:exclude_files]) : DEFAULT_EXCLUDED_FILES
      exclude_patterns.any? { |pat| File.fnmatch?(pat, file_name) || File.fnmatch?(pat, rel_path) }
    end

    def html_to_markdown_options(target_site = nil)
      target_site ||= site
      opts = {}
      if target_site.respond_to?(:config) && target_site.config
        init_params = target_site.config.dig(:init_params, :"bridgetown-html-to-markdown") ||
                      target_site.config.dig(:init_params, "bridgetown-html-to-markdown")
        opts = target_site.config[:html_to_markdown] || init_params || {}
      end
      opts.transform_keys(&:to_sym)
    end

    def extract_or_strip_svgs(html)
      html.to_s.gsub(%r{<svg\b([^>]*?)(?:/>|>(.*?)</svg>)}mi) do
        attrs = Regexp.last_match(1) || ""
        inner = Regexp.last_match(2) || ""

        if attrs =~ /\baria-hidden\s*=\s*["']true["']/i
          ""
        elsif attrs =~ /\b(?:aria-label|alt)\s*=\s*["']([^"']+)["']/i
          " #{::Regexp.last_match(1).strip} "
        elsif inner =~ %r{<title\b[^>]*>(.*?)</title>}mi
          " #{::Regexp.last_match(1).strip} "
        else
          ""
        end
      end
    end

    def aria_hidden_element_end(html, match)
      tag = match[1].downcase
      return match.end(0) if VOID_ELEMENTS.include?(tag) || match[0].end_with?("/>")

      tag_pattern = %r{<(/?)#{Regexp.escape(tag)}(?![a-z0-9-])[^>]*?(/?)>}i
      depth = 1
      pos = match.end(0)

      while depth.positive? && (tag_match = tag_pattern.match(html, pos))
        pos = tag_match.end(0)
        next if tag_match[2] == "/"

        depth += tag_match[1].empty? ? 1 : -1
      end

      # Unbalanced markup: drop only the opening tag and keep the rest
      depth.zero? ? pos : match.end(0)
    end

    def destination_md_paths(html_path, dest_dir: nil)
      primary_path = destination_md_path(html_path)
      paths = [primary_path]

      if File.basename(html_path) == "index.html"
        dir = File.dirname(html_path)
        is_root = if dest_dir
                    File.expand_path(dir) == File.expand_path(dest_dir)
                  else
                    [".", "/", ""].include?(dir)
                  end

        paths << "#{dir}.md" unless is_root
      end

      paths
    end

    def destination_md_path(html_path)
      html_path.sub(/\.html\z/, ".md")
    end
  end
end
