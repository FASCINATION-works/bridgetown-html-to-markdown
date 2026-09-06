# frozen_string_literal: true

require "html_to_markdown"

module BridgetownHtmlToMarkdown
  class Builder < Bridgetown::Builder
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
      html_files = Dir.glob(File.join(site.dest, "**", "*.html"))

      html_files.each do |html_path|
        convert_html_file(html_path, dest_dir: site.dest, converter: converter)
      end
    end

    def convert_html_file(html_path, dest_dir: nil, converter: HtmlToMarkdown)
      md_paths = destination_md_paths(html_path, dest_dir: dest_dir)
      html_content = File.read(html_path)
      markdown = convert_string(html_content, converter: converter)

      md_paths.each do |md_path|
        File.write(md_path, markdown)

        if Bridgetown.respond_to?(:logger)
          rel_path = dest_dir ? md_path.delete_prefix(dest_dir.to_s) : md_path
          Bridgetown.logger.info("HtmlToMarkdown:", "Generated #{rel_path}")
        end
      end

      md_paths
    rescue StandardError => e
      if Bridgetown.respond_to?(:logger)
        Bridgetown.logger.error("HtmlToMarkdown:", "Failed to convert #{html_path}: #{e.message}")
      end
      nil
    end

    def convert_string(html, converter: HtmlToMarkdown)
      result = converter.convert(html)
      result.respond_to?(:content) ? result.content : result.to_s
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
