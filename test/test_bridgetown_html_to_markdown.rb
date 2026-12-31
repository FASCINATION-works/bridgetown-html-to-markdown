# frozen_string_literal: true

require "test_helper"
require "tmpdir"

class TestBridgetownHtmlToMarkdown < Minitest::Test
  def setup
    @builder = BridgetownHtmlToMarkdown::Builder.new
  end

  def test_that_it_has_a_version_number
    refute_nil ::BridgetownHtmlToMarkdown::VERSION
  end

  def test_destination_md_path
    assert_equal "output/index.md", @builder.destination_md_path("output/index.html")
    assert_equal "output/categories/paints/index.md",
                 @builder.destination_md_path("output/categories/paints/index.html")
  end

  def test_destination_md_paths_for_root_and_nested
    assert_equal ["/dest/index.md"], @builder.destination_md_paths("/dest/index.html", dest_dir: "/dest")
    assert_equal ["/dest/about.md"], @builder.destination_md_paths("/dest/about.html", dest_dir: "/dest")

    nested = @builder.destination_md_paths("/dest/categories/index.html", dest_dir: "/dest")
    assert_equal ["/dest/categories/index.md", "/dest/categories.md"], nested

    deep_nested = @builder.destination_md_paths("/dest/categories/paints/index.html", dest_dir: "/dest")
    assert_equal ["/dest/categories/paints/index.md", "/dest/categories/paints.md"], deep_nested
  end

  def test_convert_string
    html = "<h1>Art on Main</h1><p>Craft store in <strong>Gqeberha</strong>.</p>"
    markdown = @builder.convert_string(html)

    assert_match(/# Art on Main/, markdown)
    assert_match(/Craft store in \*\*Gqeberha\*\*/, markdown)
  end

  def test_extract_or_strip_svgs_with_aria_hidden
    html = '<p>Search: <svg aria-hidden="true" viewBox="0 0 24 24"><path d="M0 0"/></svg></p>'
    cleaned = @builder.extract_or_strip_svgs(html)
    assert_equal "<p>Search: </p>", cleaned
  end

  def test_extract_or_strip_svgs_with_aria_label
    html = '<p><svg aria-label="Fascination Works" viewBox="0 0 100 100"><path d="M0 0"/></svg></p>'
    cleaned = @builder.extract_or_strip_svgs(html)
    assert_equal "<p> Fascination Works </p>", cleaned
  end

  def test_extract_or_strip_svgs_with_alt
    html = '<p><svg alt="Store Icon" viewBox="0 0 100 100"><path d="M0 0"/></svg></p>'
    cleaned = @builder.extract_or_strip_svgs(html)
    assert_equal "<p> Store Icon </p>", cleaned
  end

  def test_extract_or_strip_svgs_with_title
    html = '<p><svg viewBox="0 0 100 100"><title>Close dialog</title><path d="M0 0"/></svg></p>'
    cleaned = @builder.extract_or_strip_svgs(html)
    assert_equal "<p> Close dialog </p>", cleaned
  end

  def test_extract_or_strip_svgs_unlabeled
    html = '<p>Icon: <svg viewBox="0 0 24 24"><path d="M0 0"/></svg></p>'
    cleaned = @builder.extract_or_strip_svgs(html)
    assert_equal "<p>Icon: </p>", cleaned
  end

  def test_convert_string_strips_svg_noise_and_preserves_labels
    html = <<~HTML
      <a href="/"><svg aria-hidden="true" viewBox="0 0 24 24"><path d="M0 0"/></svg> Instagram</a>
      <a href="https://fascination.works"><svg aria-label="Fascination Works"><path d="M0 0"/></svg></a>
    HTML

    markdown = @builder.convert_string(html)

    refute_match(%r{data:image/svg\+xml}, markdown)
    refute_match(/!\[SVG Image\]/, markdown)
    assert_match(/Instagram/, markdown)
    assert_match(/Fascination Works/, markdown)
  end

  def test_convert_html_file
    Dir.mktmpdir do |dir|
      html_file = File.join(dir, "sample.html")
      File.write(html_file, "<h2>Brushes</h2><p>Fine detail brushes.</p>")

      md_files = @builder.convert_html_file(html_file, dest_dir: dir)

      assert_equal [File.join(dir, "sample.md")], md_files
      assert File.exist?(File.join(dir, "sample.md"))
      content = File.read(File.join(dir, "sample.md"))
      assert_match(/## Brushes/, content)
      assert_match(/Fine detail brushes/, content)
    end
  end

  def test_convert_nested_index_html_file_creates_both_files
    Dir.mktmpdir do |dir|
      sub_dir = File.join(dir, "categories")
      Dir.mkdir(sub_dir)
      html_file = File.join(sub_dir, "index.html")
      File.write(html_file, "<h2>All Categories</h2>")

      md_files = @builder.convert_html_file(html_file, dest_dir: dir)

      assert_equal [File.join(sub_dir, "index.md"), File.join(dir, "categories.md")], md_files
      assert File.exist?(File.join(sub_dir, "index.md"))
      assert File.exist?(File.join(dir, "categories.md"))
      assert_match(/## All Categories/, File.read(File.join(dir, "categories.md")))
    end
  end

  def test_convert_site_html_converts_all_html_files
    Dir.mktmpdir do |dir|
      page1 = File.join(dir, "index.html")
      page2 = File.join(dir, "about.html")
      sub_dir = File.join(dir, "categories")
      Dir.mkdir(sub_dir)
      page3 = File.join(sub_dir, "index.html")

      File.write(page1, "<h1>Home</h1>")
      File.write(page2, "<h1>About</h1>")
      File.write(page3, "<h1>Categories</h1>")

      mock_site = Struct.new(:dest).new(dir)
      @builder.convert_site_html(mock_site)

      assert File.exist?(File.join(dir, "index.md"))
      assert File.exist?(File.join(dir, "about.md"))
      assert File.exist?(File.join(sub_dir, "index.md"))
      assert File.exist?(File.join(dir, "categories.md"))

      assert_match(/# Home/, File.read(File.join(dir, "index.md")))
      assert_match(/# About/, File.read(File.join(dir, "about.md")))
      assert_match(/# Categories/, File.read(File.join(sub_dir, "index.md")))
      assert_match(/# Categories/, File.read(File.join(dir, "categories.md")))
    end
  end

  def test_initializer_registered
    initializers = Bridgetown::Current.preloaded_configuration.initializers
    assert initializers.key?(:"bridgetown-html-to-markdown")
  end

  def test_initializer_options_merging
    init = Bridgetown::Current.preloaded_configuration.initializers[:"bridgetown-html-to-markdown"]
    config = Bridgetown::Configuration.new
    init.block.call(config, exclude_dialogs: false, custom_opt: 123)

    assert_equal false, config[:html_to_markdown][:exclude_dialogs]
    assert_equal 123, config[:html_to_markdown][:custom_opt]
  end

  def test_handles_conversion_error_gracefully
    mock_converter = Class.new do
      def self.convert(_)
        raise StandardError, "conversion error"
      end
    end

    Dir.mktmpdir do |dir|
      html_file = File.join(dir, "broken.html")
      File.write(html_file, "<bad>")
      result = @builder.convert_html_file(html_file, converter: mock_converter)
      assert_nil result
      refute File.exist?(File.join(dir, "broken.md"))
    end
  end

  def test_clean_dialogs_strips_by_default
    html = '<div><p>Visible</p><dialog class="lightbox"><button>&times;</button></dialog></div>'
    cleaned = @builder.clean_dialogs(html)
    assert_equal "<div><p>Visible</p></div>", cleaned
  end

  def test_clean_dialogs_preserves_matching_selector
    html = '<div><dialog id="contact-dialog"><p>Contact Us</p></dialog><dialog class="lightbox"><button>X</button></dialog></div>'
    cleaned = @builder.clean_dialogs(html, preserve_selectors: ["#contact-dialog"])
    assert_includes cleaned, 'id="contact-dialog"'
    refute_includes cleaned, 'class="lightbox"'
  end

  def test_strip_aria_hidden_removes_element_and_contents
    html = '<div class="review"><span class="avatar" aria-hidden="true">ES</span><p>Great work</p></div>'
    cleaned = @builder.strip_aria_hidden(html)
    assert_equal '<div class="review"><p>Great work</p></div>', cleaned
  end

  def test_strip_aria_hidden_handles_nested_same_tag
    html = "<div aria-hidden='true'><div>Inner</div><div>More</div></div><p>Kept</p>"
    cleaned = @builder.strip_aria_hidden(html)
    assert_equal "<p>Kept</p>", cleaned
  end

  def test_strip_aria_hidden_handles_void_and_self_closing
    html = '<p><img src="a.png" aria-hidden="true">Text<svg aria-hidden="true" /></p>'
    cleaned = @builder.strip_aria_hidden(html)
    assert_equal "<p>Text</p>", cleaned
  end

  def test_strip_aria_hidden_keeps_aria_hidden_false
    html = '<span aria-hidden="false">Visible</span>'
    assert_equal html, @builder.strip_aria_hidden(html)
  end

  def test_strip_aria_hidden_keeps_content_when_unbalanced
    html = '<span aria-hidden="true">Broken<p>Kept</p>'
    assert_equal "Broken<p>Kept</p>", @builder.strip_aria_hidden(html)
  end

  def test_clean_html_can_disable_strip_aria_hidden
    html = '<span aria-hidden="true">ES</span>'
    assert_equal html, @builder.clean_html(html, options: { strip_aria_hidden: false })
    assert_equal "", @builder.clean_html(html)
  end

  def test_clean_spacing_separates_inline_tags
    html = "<figcaption><strong>Welcome</strong><small>The Shop</small></figcaption>"
    cleaned = @builder.clean_spacing(html)
    assert_equal "<figcaption><strong>Welcome</strong> <small>The Shop</small></figcaption>", cleaned
  end

  def test_clean_spacing_separates_inline_element_and_link
    html = '<p><span>On Yelp</span><a href="/more">Read more</a></p>'
    cleaned = @builder.clean_spacing(html)
    assert_equal '<p><span>On Yelp</span> <a href="/more">Read more</a></p>', cleaned
  end

  YELP_EMBED_HTML = '<span class="yelp-review" data-review-id="abc" data-hostname="www.yelp.com">' \
                    'Read <a href="https://www.yelp.com/user_details?userid=u1">Mason W.</a>’s ' \
                    '<a href="https://www.yelp.com/biz/pelle?hrid=abc">review</a> of ' \
                    '<a href="https://www.yelp.com/biz/b1">Pelle Construction</a> on ' \
                    '<a href="https://www.yelp.com">Yelp</a></span>'

  def test_readme_yelp_replacement_example
    replacements = {
      %r{<span class="yelp-review" data-review-id[^>]*>.*?<a\b[^>]*>(.*?)</a>.*?<a href="([^"]*hrid=[^"]*)".*?</span>}m =>
        '<span><a href="\2">\1’s review on Yelp</a></span>'
    }
    html = %(<div class="review">#{YELP_EMBED_HTML}<a href="https://www.yelp.com/biz/pelle?hrid=abc">Read more on Yelp</a></div>)
    markdown = @builder.convert_string(html, options: { replacements: replacements })

    assert_equal "[Mason W.’s review on Yelp](https://www.yelp.com/biz/pelle?hrid=abc) " \
                 "[Read more on Yelp](https://www.yelp.com/biz/pelle?hrid=abc)", markdown.strip
  end

  def test_clean_spacing_separates_adjacent_links
    html = '<nav><a href="/">Home</a><a href="/contact">Contact</a></nav>'
    cleaned = @builder.clean_spacing(html)
    assert_equal '<nav><a href="/">Home</a><br><a href="/contact">Contact</a></nav>', cleaned
  end

  def test_excluded_file_matches_defaults
    assert @builder.excluded_file?("/site/dest/googlef634671c0a4d2f65.html")
    assert @builder.excluded_file?("/site/dest/404.html")
    assert @builder.excluded_file?("/site/dest/500.html")
    refute @builder.excluded_file?("/site/dest/index.html")
    refute @builder.excluded_file?("/site/dest/categories/index.html")
  end

  def test_excluded_file_can_be_included_via_options
    options = { include_files: ["404.html"] }
    refute @builder.excluded_file?("/site/dest/404.html", options: options)
    assert @builder.excluded_file?("/site/dest/500.html", options: options)
  end

  def test_clean_html_with_custom_replacements
    html = '<section class="stock-search"><table><tr><td>Loading...</td></tr></table></section>'
    options = {
      replacements: {
        %r{<section class="stock-search">.*?</section>}m => "<p>See products.json for full data.</p>"
      }
    }
    cleaned = @builder.clean_html(html, options: options)
    assert_equal "<p>See products.json for full data.</p>", cleaned
  end

  def test_redirect_page_detection
    assert @builder.redirect_page?('<head><meta http-equiv="refresh" content="0; url=/contact/"></head>')
    assert @builder.redirect_page?("<META content='0;url=/x/' HTTP-EQUIV='Refresh'>")
    refute @builder.redirect_page?('<head><meta charset="utf-8"></head><p>Redirecting soon</p>')
  end

  def test_convert_html_file_skips_redirect_pages
    Dir.mktmpdir do |dir|
      html_file = File.join(dir, "old.html")
      File.write(html_file, '<meta http-equiv="refresh" content="0; url=/contact/"><p>Redirecting to /contact/</p>')

      assert_equal [], @builder.convert_html_file(html_file, dest_dir: dir)
      refute File.exist?(File.join(dir, "old.md"))

      @builder.convert_html_file(html_file, dest_dir: dir, options: { skip_redirects: false })
      assert File.exist?(File.join(dir, "old.md"))
    end
  end

  def test_copy_files_copies_to_single_and_multiple_targets
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, "llms.txt"), "# Site\n\n> Summary")

      copied = @builder.copy_files(dir, { "llms.txt" => ["agents.md", "docs/AGENTS.md"] })

      assert_equal [File.join(dir, "agents.md"), File.join(dir, "docs/AGENTS.md")], copied
      assert_equal "# Site\n\n> Summary", File.read(File.join(dir, "agents.md"))
      assert_equal "# Site\n\n> Summary", File.read(File.join(dir, "docs/AGENTS.md"))
    end
  end

  def test_copy_files_skips_missing_source
    Dir.mktmpdir do |dir|
      assert_equal [], @builder.copy_files(dir, { "llms.txt" => "agents.md" })
      refute File.exist?(File.join(dir, "agents.md"))
    end
  end

  def test_convert_site_html_copies_files
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, "llms.txt"), "# Site")

      mock_site = Struct.new(:dest, :config).new(dir, { html_to_markdown: { copy_files: { "llms.txt" => "agents.md" } } })
      @builder.convert_site_html(mock_site)

      assert_equal "# Site", File.read(File.join(dir, "agents.md"))
    end
  end

  def test_convert_site_html_skips_excluded_files
    Dir.mktmpdir do |dir|
      page1 = File.join(dir, "index.html")
      page2 = File.join(dir, "404.html")
      page3 = File.join(dir, "google123.html")

      File.write(page1, "<h1>Home</h1>")
      File.write(page2, "<h1>Not Found</h1>")
      File.write(page3, "google-site-verification")

      mock_site = Struct.new(:dest, :config).new(dir, {})
      @builder.convert_site_html(mock_site)

      assert File.exist?(File.join(dir, "index.md"))
      refute File.exist?(File.join(dir, "404.md"))
      refute File.exist?(File.join(dir, "google123.md"))
    end
  end

  def test_registers_markdown_mime_types
    assert_equal "text/markdown; charset=utf-8", Rack::Mime.mime_type(".md")
    assert_equal "text/markdown; charset=utf-8", Rack::Mime.mime_type(".markdown")
  end

  def test_convert_html_file_preserves_utf8
    Dir.mktmpdir do |dir|
      html_file = File.join(dir, "unicode.html")
      File.write(html_file, '<p><a href="/maps">Get directions in Google Maps &rarr;</a> © 2026</p>', encoding: "UTF-8")

      md_paths = @builder.convert_html_file(html_file, dest_dir: dir)

      assert_equal 1, md_paths.size
      content = File.read(md_paths.first, encoding: "UTF-8")
      assert_includes content, "Get directions in Google Maps →"
      assert_includes content, "© 2026"
      refute_includes content, "â†’"
      refute_includes content, "Â©"
    end
  end
end
