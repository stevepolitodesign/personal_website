require "test_helper"
require "fileutils"
require "json"
require "open3"
require "tmpdir"

class BuildTest < IntegrationTestCase
  def test_excluded_files
    refute_exist("Rakefile")
    refute_exist("test")
    refute_exist("README.md")
    refute_exist("CLAUDE.md")
    refute_exist("REVIEW.md")
    refute_exist("bin")
    refute_exist("biome.json")
    refute_exist("node_modules")
    refute_exist("package.json")
    refute_exist("yarn.lock")
    refute_exist(".husky")
    refute_exist("lib")
    refute_exist("scripts")
  end

  def test_included_files
    assert_exist("_redirects")
    assert_exist("404.html")
    assert_exist("sitemap.xml")
    assert_exist("apple-touch-icon.png")
    assert_exist("favicon-32x32.png")
    assert_exist("favicon-16x16.png")
    assert_exist("site.webmanifest")
    assert_exist("safari-pinned-tab.svg")
    assert_exist("feed.xml")
  end

  def test_redirects
    expected = <<~TEXT
      /categories/ja-mstack /categories/jamstack
      /categories/word-press /categories/wordpress
      /portfolio /
      /tags/blue-host /tags/bluehost
      /tags/flex-slider /tags/flexslider
      /tags/r-spec /tags/rspec
      /blog/encrypy-files-with-ruby-and-active-support /blog/encrypt-files-with-ruby-and-active-support
      /blog/encrypy-files-with-ruby-and-active-support.html /blog/encrypt-files-with-ruby-and-active-support
      /categories/artificle-intelligence /categories/artificial-intelligence
      /blog/use-htmlentities-to-format-alt-tags /blog/use-esc_attr-to-format-alt-tags
    TEXT
    actual = read_file("_redirects")

    assert_equal expected, actual
  end

  def test_config
    config = YAML.load_file("_config.yml")

    assert_equal "/", config["baseurl"]
    assert_equal "Steve Polito Design", config["title"]
  end

  def test_sitemap
    sitemap = read_file("sitemap.xml")

    refute sitemap.include?("stevepolito.design/open-graph/")
  end

  def test_every_version_file_names_the_same_ruby
    version = Bundler.definition.ruby_version.versions.first

    assert_equal version, File.read("Gemfile.lock")[/^RUBY VERSION\n\s+ruby (\d+\.\d+\.\d+)/, 1], "Gemfile.lock"
    assert_equal version, File.read(".tool-versions")[/^ruby (\S+)/, 1], ".tool-versions"
    # Netlify reads this file, and its docs ask for no trailing newline
    assert_equal version, File.read(".ruby-version"), ".ruby-version"
  end

  def test_ci_uses_the_version_files
    refute_match(/^\s*ruby-version:/, File.read(".github/workflows/ci.yml"))
  end

  # Netlify builds in production mode, but the other tests use a site built in test mode
  def test_production_build
    Dir.mktmpdir do |site|
      env = {"JEKYLL_ENV" => "production"}

      assert system(env, "bundle", "exec", "jekyll", "build", "-d", site, out: File::NULL), "jekyll build failed"
      assert_path_exists File.join(site, "index.html")
      refute_path_exists File.join(site, "open-graph")
      refute_path_exists File.join(site, "fixtures")
    end
  end
end

class HtmlClassesTest < IntegrationTestCase
  # Prism uses these, so they don't belong to a component
  PRISM = /\A(line-numbers|language-[a-z]+)\z/

  def test_every_class_belongs_to_a_component
    components = Dir["_sass/components/_*.scss"].map { |path| File.basename(path, ".scss").delete_prefix("_") }
    styled = read_file("assets/css/main.css").scan(/\.([a-z][\w-]*)/).flatten.uniq
    # A block doesn't need styles of its own, but its elements and modifiers do
    allowed = components + styled.select { |name| components.include?(name[/\A.+?(?=__|--)/]) }

    unknown = classes_by_page.filter_map do |name, page|
      "#{name} (#{page})" unless name.match?(PRISM) || allowed.include?(name)
    end

    assert_empty unknown, "Add these to a file in _sass/components, or remove them from the HTML"
  end

  private

  # Each class, with the first page that uses it
  def classes_by_page
    Dir["_site/**/*.html"].sort.each_with_object({}) do |path, classes|
      Nokogiri::HTML(File.read(path)).css("[class]").each do |element|
        element["class"].split.each { |name| classes[name] ||= path }
      end
    end
  end
end

class ComponentStylesTest < Minitest::Test
  VALID = <<~'SCSS'
    .post-card {
      color: $gray-700;
      border-color: rgba($black, 0.5);
      --accent: #{$red-500};

      &:hover {
        color: currentColor;
      }

      &__title {
        color: var(--accent);
      }

      &--is-featured {
        @media (min-width: 40rem) {
          color: $red-500;
        }
      }
    }

    .post-card__title--large,
    .post-card--is-featured .post-card__title {
      color: $red-500;
    }

    .post-card__title {
      &--small {
        color: $red-500;
      }
    }
  SCSS

  # Each of these is one violation, on its own
  INVALID = {
    "another component's class" => ".header { color: $red; }",
    "a block that starts with this one's name" => ".post-cards { color: $red; }",
    "another component's class inside this one" => ".post-card { .header__nav { color: $red; } }",
    "a class that isn't kebab-case" => ".post-card__mainTitle { color: $red; }",
    "an element of an element" => ".post-card__title__link { color: $red; }",
    "a nested name that isn't kebab-case" => ".post-card { &__mainTitle { color: $red; } }",
    "a nested name that isn't BEM" => ".post-card { &-title { color: $red; } }",
    "a nested element of an element" => ".post-card__title { &__link { color: $red; } }",
    "a nested element of a modifier" => ".post-card--big { &__link { color: $red; } }",
    "a nested modifier of a modifier" => ".post-card--big { &--red { color: $red; } }",
    "an interpolated class" => ".post-card { \#{$self}__title { color: $red; } }",
    "two levels of nesting" => ".post-card { &__title { &:hover { color: $red; } } }",
    "@extend" => ".post-card { @extend %card; }",
    "an ID" => "#post-card { color: $red; }",
    "an element" => ".post-card > a { color: $red; }",
    "!important" => ".post-card { color: $red !important; }",
    "a hex color" => ".post-card { color: #fff; }",
    "a named color" => ".post-card { border: 1px solid white; }",
    "a color function" => ".post-card { color: rgb(0 0 0); }",
    "a hex color in a custom property" => ".post-card { --accent: #fff; }",
    "a named color in a custom property" => ".post-card { --accent: white; }",
    "a color function in a custom property" => ".post-card { --accent: rgb(0 0 0); }"
  }

  def test_valid_component
    assert_empty lint("components/_post-card.scss", VALID)
  end

  INVALID.each do |name, scss|
    define_method("test_rejects_#{name.gsub(/\W+/, "_")}") do
      assert_equal 1, lint("components/_post-card.scss", scss).size, "Expected one error for: #{scss}"
    end
  end

  def test_rejects_a_file_name_that_is_not_kebab_case
    refute_empty lint("components/_PostCard.scss", ".PostCard { color: $red; }")
  end

  def test_other_styles_are_exempt
    assert_empty lint("_base.scss", "a { color: #fff; }")
  end

  private

  # Lints a stylesheet with this site's rules, and returns the errors
  def lint(path, scss)
    Dir.mktmpdir do |dir|
      FileUtils.mkdir_p File.join(dir, "lib")
      FileUtils.cp ["biome.json", ".gitignore"], dir
      FileUtils.cp_r "lib/biome", File.join(dir, "lib")
      file = File.join(dir, "_sass", path)
      FileUtils.mkdir_p File.dirname(file)
      File.write(file, scss)

      output, _ = Open3.capture2(File.expand_path("node_modules/.bin/biome"), "lint", "--reporter=json", chdir: dir, err: File::NULL)
      JSON.parse(output).fetch("diagnostics")
    end
  end
end

class SystemTest < SystemTestCase
  def test_image_paths
    visit_all_paths do |path|
      check_for_broken_images(current_url)
    end
  end

  def test_contact_form
    visit "/contact.html"

    within "form[name='contact'][data-netlify='true'][method='POST'][action='/thanks/']" do
      assert_field "name"
      assert_field "email"
      assert_field "message"
    end
  end

  class OpenGraphTest < SystemTest
    def test_homepage
      visit "/"

      og_image = page.find("meta[property='og:image']", visible: false)[:content]
      assert_equal "https://stevepolito.design/assets/images/open-graph/index.png", og_image

      visit "/open-graph/index.html"

      assert_selector "style", visible: false
      within "#open-graph" do
        assert_text "Steve Polito is a full stack web developer in the Boston Area"
        assert_text "stevepolito.design"
      end

      visit "/assets/images/open-graph/index.png"
      assert_selector "img[src*='/assets/images/open-graph/index.png']"
    end

    def test_blog
      visit "/blog.html"

      og_image = page.find("meta[property='og:image']", visible: false)[:content]
      assert_equal "https://stevepolito.design/assets/images/open-graph/blog.png", og_image

      visit "/open-graph/blog.html"

      assert_selector "style", visible: false
      within "#open-graph" do
        assert_text "Latest posts from Steve Polito"
        assert_text "stevepolito.design"
      end

      visit "/assets/images/open-graph/blog.png"
      assert_selector "img[src*='/assets/images/open-graph/blog.png']"
    end

    def test_tag_archive
      visit "/tags/opinion/index.html"

      og_image = page.find("meta[property='og:image']", visible: false)[:content]
      assert_equal "https://stevepolito.design/assets/images/open-graph/tag/opinion.png", og_image

      visit "/open-graph/tag/opinion.html"

      assert_selector "style", visible: false
      within "#open-graph" do
        assert_text "Latest Opinion posts from Steve Polito"
        assert_text "stevepolito.design"
      end

      visit "/assets/images/open-graph/tag/opinion.png"
      assert_selector "img[src*='/assets/images/open-graph/tag/opinion.png']"
    end

    def test_category_archive
      visit "/categories/ruby-on-rails/index.html"

      og_image = page.find("meta[property='og:image']", visible: false)[:content]
      assert_equal "https://stevepolito.design/assets/images/open-graph/category/ruby-on-rails.png", og_image

      visit "/open-graph/category/ruby-on-rails.html"

      assert_selector "style", visible: false
      within "#open-graph" do
        assert_text "Latest Ruby on Rails posts from Steve Polito"
        assert_text "stevepolito.design"
      end

      visit "/assets/images/open-graph/category/ruby-on-rails.png"
      assert_selector "img[src*='/assets/images/open-graph/category/ruby-on-rails.png']"
    end

    def test_post
      visit "/blog/rails-setup-script-improvements.html"

      og_image = page.find("meta[property='og:image']", visible: false)[:content]
      assert_equal "https://stevepolito.design/assets/images/open-graph/blog/rails-setup-script-improvements.png", og_image

      visit "/open-graph/blog/rails-setup-script-improvements.html"

      assert_selector "style", visible: false
      within "#open-graph" do
        assert_text "Rails Setup Script Improvements"
        assert_text "stevepolito.design"
      end

      visit "/assets/images/open-graph/blog/rails-setup-script-improvements.png"
      assert_selector "img[src*='/assets/images/open-graph/blog/rails-setup-script-improvements.png']"
    end

    def test_all_pages_have_open_graph_image
      visit_all_paths do |path|
        og_image_contents = page.find("meta[property='og:image']", visible: false)[:content]
        assert_match "https://stevepolito.design/", og_image_contents

        og_image = og_image_contents.split("https://stevepolito.design").last
        visit og_image

        assert_equal 200, page.status_code
      end
    end
  end

  class MetaDataTest < SystemTest
    def test_all_pages_have_favicon
      visit_all_paths do |path|
        page.find("link[rel='apple-touch-icon'][sizes='180x180'][href='/apple-touch-icon.png']", visible: false)
        page.find("link[rel='icon'][sizes='32x32'][type='image/png'][href='/favicon-32x32.png']", visible: false)
        page.find("link[rel='icon'][sizes='16x16'][type='image/png'][href='/favicon-16x16.png']", visible: false)
        page.find("link[rel='manifest'][href='/site.webmanifest']", visible: false)
        page.find("link[rel='mask-icon'][href='/safari-pinned-tab.svg'][color='#dc3545']", visible: false)
        page.find("meta[name='msapplication-TileColor'][content='#da532c']", visible: false)
        page.find("meta[name='theme-color'][content='#ffffff']", visible: false)
      end
    end

    def test_all_pages_have_meta_data
      visit_all_paths do |path|
        description = page.find("meta[name='description']", visible: false)[:content]
        title = page.find("title", visible: false).native.text
        og_title = page.find("meta[property='og:title']", visible: false)[:content]
        og_image = page.find("meta[property='og:image']", visible: false)[:content]
        twitter_card = page.find("meta[property='twitter:card']", visible: false)[:content]
        twitter_title = page.find("meta[property='twitter:title']", visible: false)[:content]
        canonical_url = page.find("link[rel='canonical']", visible: false)[:href]

        refute_empty description
        refute_empty title
        refute_empty og_title
        refute_empty og_image
        refute_empty twitter_card
        refute_empty twitter_title
        refute_empty canonical_url
      end
    end

    def test_category_archive_meta_data
      visit "/categories/ruby-on-rails"
      description = page.find("meta[name='description']", visible: false)[:content]

      assert_match "Latest blog posts categorized in Ruby on Rails", description
    end

    def test_tag_archive_meta_data
      visit "/tags/opinion"
      description = page.find("meta[name='description']", visible: false)[:content]

      assert_match "Latest blog posts tagged as Opinion", description
    end

    def test_post_with_no_meta_data
      visit_post "post_with_no_meta_data"
      description = page.find("meta[name='description']", visible: false)[:content]
      title = page.find("title", visible: false).native.text
      og_title = page.find("meta[property='og:title']", visible: false)[:content]
      og_image = page.find("meta[property='og:image']", visible: false)[:content]
      twitter_card = page.find("meta[property='twitter:card']", visible: false)[:content]
      twitter_title = page.find("meta[property='twitter:title']", visible: false)[:content]

      assert_match "Post with no meta data", description
      assert_equal "Post with no meta data", title
      assert_match "Post with no meta data", og_title
      assert_match "https://stevepolito.design/assets/images/og_image.png", og_image
      assert_match "summary_large_image", twitter_card
      assert_match "Post with no meta data", twitter_title
    end

    def test_post_with_meta_data
      visit_post "post_with_meta_data"
      description = page.find("meta[name='description']", visible: false)[:content]
      og_image = page.find("meta[property='og:image']", visible: false)[:content]
      canonical_url = page.find("link[rel='canonical']", visible: false)[:href]
      title = page.find("title", visible: false).native.text

      assert_match "Custom excerpt", description
      assert_match "https://stevepolito.design/assets/images/posts/post-with-meta-data/custom_og_image.jpg", og_image
      assert_match "https://stevepolito.design/fixtures/post_with_meta_data", canonical_url
      assert_equal "Post with meta data", title
    end

    def test_page_titles
      visit_all_paths do |path|
        title = page.find("main h1.long-shadow").text

        refute_empty title
      end
    end
  end

  class HomePageTest < SystemTest
    def test_title
      visit "/"

      assert_accessible page
      assert_equal "Steve Polito is a full stack web developer in the Boston Area", page.title
      within "main" do
        page.assert_selector "h1", text: "Steve Polito is a full stack web developer in the Boston Area"
      end
    end

    def test_latest_posts
      visit "/"

      within "main section[role='region'][aria-labelledby='latest-posts']" do
        page.assert_selector "h2", text: "Latest Posts", id: "latest-posts"
        page.assert_selector "article", count: 3
        assert_link "View All Posts", href: "/blog"

        within "article:first-of-type" do
          page.assert_selector "header h2"
          page.assert_selector "header h2 ~ p", count: 1
          page.assert_selector "header h2 ~ a", count: 1, text: "Read More"
        end
      end
    end
  end

  class LayoutTest < SystemTest
    def test_navigation
      visit_all_paths do |path|
        within "body header[role='banner']" do
          assert_link href: "/"
        end
        within "body header[role='banner'] nav" do
          assert_link "Blog", href: "/blog"
          assert_link "Contact", href: "/contact"
          assert_selector "a[aria-label='Twitter'][href='https://twitter.com/stevepolitodsgn']"
          assert_selector "a[aria-label='GitHub'][href='https://github.com/stevepolitodesign']"
          assert_selector "a[aria-label='RSS'][href*='feed.xml']"
        end
      end
    end

    def test_sidebar
      visit "contact.html"

      within "main aside" do
        page.assert_selector "p", text: "References", count: 0
      end
    end
  end

  class BlogTest < SystemTest
    def test_blog
      visit "blog.html"

      assert_accessible page
      assert_equal "Latest posts from Steve Polito", page.title
      within "main section[role='region'][aria-labelledby='latest-posts']" do
        page.assert_selector "h2", text: "Latest Posts", id: "latest-posts"

        within "article:first-of-type" do
          page.assert_selector "header h2"
          page.assert_selector "header h2 ~ p", count: 1
          page.assert_selector "header h2 ~ a", count: 1, text: "Read More"
        end
      end
    end

    def test_video
      visit_post "post_with_video"
      description = page.find("meta[name='description']", visible: false)[:content]

      assert_match "Post with video", description
      within "div.video" do
        page.assert_selector "iframe[src='https://www.youtube.com/embed/123?rel=0']"
      end
    end

    def test_resources
      visit_post "post_with_resources"

      within "main aside" do
        page.assert_selector "p", text: "References"

        within "ul li" do
          assert_link "Resource One", href: "https://example.com"
        end
      end
    end

    def test_resources_as_json
      visit_post "post_with_resources_as_json"

      within "main aside" do
        page.assert_selector "p", text: "References"

        within "ul li" do
          assert_link "Resource One", href: "https://example.com"
        end
      end
    end

    def test_video_only_loads_the_player_when_played
      visit_post "post_with_video"

      placeholder = Nokogiri::HTML(page.find("iframe")[:srcdoc])
      assert_equal "https://www.youtube.com/embed/123?rel=0&autoplay=1", placeholder.at("a")[:href]
    end

    def test_code_blocks_are_styled_before_they_are_highlighted
      visit_post "post_with_code"

      assert_selector "pre.language-ruby.line-numbers[tabindex='0'] > code.language-ruby", text: 'puts "<b>Hello</b>"'
      assert_selector "script[src='/assets/js/prism.js']", visible: false
      assert_selector "script[src='/assets/js/highlight.js']", visible: false
    end

    def test_code_blocks_are_highlighted_without_changing_height
      visit "/fixtures/post_with_code.html"

      assert_selector "pre .token.string"
      heights = page.evaluate_script(<<~JS)
        (() => {
          const pre = document.querySelector("pre");
          const highlighted = pre.offsetHeight;
          const code = pre.querySelector("code");
          code.textContent = code.textContent;
          return [pre.offsetHeight, highlighted];
        })()
      JS
      assert_equal(*heights)
    end

    def test_pages_without_code_do_not_load_prism
      visit_post "post_with_video"

      assert_no_selector "script", visible: false
    end

    def test_images_have_dimensions
      visit "/worcester-turtle-boy-t-shirt.html"

      assert_selector "main img[width='1374'][height='1294']"
    end

    def test_no_resources
      visit_post "post_with_video"

      within "main aside" do
        page.assert_selector "p", text: "References", count: 0
      end
    end

    def test_tags_and_categories
      visit_post "post_with_tags"

      within "main aside" do
        assert_link "Ruby on Rails", href: "/categories/ruby-on-rails"
        assert_link "Tutorial", href: "/tags/tutorial"
      end
    end

    def test_tags_and_categories_on_post
      visit "blog.html"

      within "main aside" do
        assert_selector "p", text: "Categories"
        assert_selector "p", text: "Tags"
        assert_selector "ul li"
        assert_link "Ruby on Rails", href: "/categories/ruby-on-rails"
        assert_link "Tutorial", href: "/tags/tutorial"
      end
    end

    def test_post_navigation
      visit_post "post_with_no_meta_data"

      assert_selector "nav[aria-label='Post navigation']"
    end

    def test_image_links
      visit_post "post_with_image"

      within "a[href='./assets/some/image.png']" do
        assert_selector "img[src='./assets/some/image.png']"
        assert_selector "span", text: "Click to expand"
      end
      within "a[href='./assets/another/image.png']" do
        assert_selector "img[src='./assets/another/image.png']"
        assert_selector "span", text: "Click to expand"
      end
      assert_no_selector "a[href='./assets/existing/link/image.png']"
    end

    def test_headlines
      visit_post "post_with_headlines"

      within "h1#headline-1" do
        assert_selector "a[href='#headline-1'][aria-label='Headline 1']"
      end
      within "h2#headline-2" do
        assert_selector "a[href='#headline-2'][aria-label='Headline 2']"
      end
    end

    def test_post_redirect
      visit_post "post_with_redirect"
      canonical_url = page.find("link[rel='canonical']", visible: false)[:href]

      assert_selector "meta[http-equiv='refresh'][content='0;url=http://external.com']", visible: false
      assert_equal "http://external.com", canonical_url
      within("main") do
        assert_text "You are being redirected"
        assert_selector "a[href='http://external.com']"
      end
    end
  end

  class ArchiveTest < SystemTest
    def test_category
      visit "categories/ruby-on-rails"

      assert_accessible page
      assert_equal "Latest Ruby on Rails posts from Steve Polito", page.title
      within "main section[role='region'][aria-labelledby='latest-posts']" do
        page.assert_selector "h2", text: "Latest Posts", id: "latest-posts"

        within "article:first-of-type" do
          page.assert_selector "header h2"
          page.assert_selector "header h2 ~ p", count: 1
          page.assert_selector "header h2 ~ a", count: 1, text: "Read More"
        end
      end
    end

    def test_tag
      visit "tags/opinion"

      assert_accessible page
      assert_equal "Latest Opinion posts from Steve Polito", page.title
      within "main section[role='region'][aria-labelledby='latest-posts']" do
        page.assert_selector "h2", text: "Latest Posts", id: "latest-posts"

        within "article:first-of-type" do
          page.assert_selector "header h2"
          page.assert_selector "header h2 ~ p", count: 1
          page.assert_selector "header h2 ~ a", count: 1, text: "Read More"
        end
      end
    end
  end
end

class AccessibilityTest < SystemTestCase
  # Some violations, such as code that has to scroll, depend on the width
  SCREENS = {"phone" => [375, 812], "desktop" => [1280, 900]}
  BROWSERS = 4

  def test_every_page_in_the_sitemap_is_audited
    in_sitemap = YAML.load_file("_config.yml")["url"].then do |url|
      read_sitemap.map { |loc| loc.delete_prefix(url) }
    end
    audited = built_pages.map { |path| path.delete_suffix("index.html").delete_suffix(".html") }

    refute_empty in_sitemap
    assert_empty in_sitemap - audited
  end

  def test_no_page_has_violations
    pages = Queue.new(built_pages).close
    failures = Queue.new

    BROWSERS.times.map { Thread.new { audit_pages(pages, failures) } }.each(&:join)

    messages = Array.new(failures.size) { failures.pop }.sort
    assert messages.empty?, messages.join("\n\n")
  end

  private

  # The sitemap leaves out some pages, such as the 404 page, so look at what was
  # built. The open-graph pages are only used to take screenshots.
  def built_pages
    Dir.glob("**/*.html", base: "_site")
      .reject { |file| file.start_with?("open-graph/") }
      .map { |file| "/#{file}" }
  end

  def read_sitemap
    Nokogiri::XML(File.read("_site/sitemap.xml")).remove_namespaces!.xpath("//loc").map(&:text)
  end

  def audit_pages(pages, failures)
    browser = Capybara::Session.new(:selenium_chrome_headless_offline, BuiltSiteWithoutRedirects.new)

    while (path = pages.pop)
      browser.visit path
      # Code is highlighted as it scrolls into view, or all at once for printing.
      # Without this, the colors further down the page wouldn't be audited.
      browser.execute_script("dispatchEvent(new Event('beforeprint'))")

      SCREENS.each do |screen, (width, height)|
        browser.driver.browser.execute_cdp(
          "Emulation.setDeviceMetricsOverride", width: width, height: height, deviceScaleFactor: 1, mobile: false
        )
        result = audit(browser)

        failures << "#{path} (#{screen}) #{result.failure_message}" unless result.passed?
        failures << "#{path} went to #{browser.current_url}" unless browser.current_path == path
      end
    end
  ensure
    browser&.quit
  end
end
