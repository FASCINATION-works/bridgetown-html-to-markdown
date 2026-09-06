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
    assert_equal "output/categories/paints/index.md", @builder.destination_md_path("output/categories/paints/index.html")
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
end
