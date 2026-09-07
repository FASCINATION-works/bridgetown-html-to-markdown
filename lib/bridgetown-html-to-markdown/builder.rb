# frozen_string_literal: true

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
    end

    def convert_html_file(html_path, dest_dir: nil, converter: HtmlToMarkdown, options: {})
      md_paths = destination_md_paths(html_path, dest_dir: dest_dir)
      html_content = File.read(html_path, encoding: "UTF-8")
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

    def clean_spacing(html)
      # Ensure whitespace between adjacent inline formatting tags
      cleaned = html.to_s.gsub(%r{(</(?:strong|b|em|i|small)>)\s*(<(?:strong|b|em|i|small)>)}i, '\1 \2')
      # Ensure line break between adjacent anchor tags in navigation/headers
      cleaned.gsub(%r{(</a>)\s*(<a\b)}i, "\\1<br>\\2")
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
