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
      /tags/web-development /categories/web-development
      /tags/artificial-intelligence /categories/artificial-intelligence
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
  # The front matter of every post, newest first
  def posts
    @posts ||= Dir["_posts/*.md"].map { |path|
      front_matter = YAML.safe_load(File.read(path)[/\A---\n(.+?)^---$/m, 1], permitted_classes: [Date, Time])
      name = File.basename(path, ".md")
      front_matter["categories"] ||= front_matter["category"]
      front_matter.merge("date" => (front_matter["date"] || name[0, 10]).to_s[0, 10], "slug" => name[11..])
    }.sort_by { |post| post["date"] }.reverse
  end

  def link_to(post)
    post["canonical_url"] || "/blog/#{post["slug"]}"
  end

  # Titles and summaries have curly quotes on the page, but not in front matter
  def straight_quotes(text)
    text.tr("‘’“”", "''\"\"")
  end

  # Checks which posts are visible, and the total for each year
  def assert_lists_by_year(expected)
    years = expected.group_by { |post| post["date"][0, 4] }

    assert_equal years.map { |year, items| "#{year} #{items.size} post#{"s" if items.size != 1}" },
      page.all("main section h2").map { |heading| heading.text.split.join(" ") }
    assert_equal expected.map { |post| link_to(post) }.sort,
      page.all("main section li a").map { |link| link[:href].delete_prefix(page.server_url) }.sort
  end

  # Only images on this site, because the browser in this test can't open other sites
  def test_image_paths
    checked = 0

    visit_all_paths do |path|
      page_url = current_url
      paths = page.all("img").map { |img| img[:src] }.grep(%r{\A/(?!/)})

      paths.each do |image|
        visit image
        assert_equal 200, page.status_code, "Expected image #{image} to exist on #{page_url}"
      end
      checked += paths.size
    end

    assert_operator checked, :>, 100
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

    # The images are screenshots of these pages
    def test_background_is_drawn
      ["/open-graph/index.html", "/open-graph/blog/top-secret.html"].each do |path|
        visit path

        assert_selector "#open-graph canvas[style*='width']"
        assert page.evaluate_script("document.fonts.check('22px \"Departure Mono\"')")
      end
    end

    def test_image_sizes
      visit_all_paths do |path|
        og_image = page.find("meta[property='og:image']", visible: false)[:content].split("https://stevepolito.design").last

        # A PNG has its width and height at byte 16
        assert_equal [1600, 800], File.binread("_site#{og_image}", 8, 16).unpack("NN"), og_image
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
        title = page.find("body > header[role='banner'] h1").text

        refute_empty title
        assert_no_selector "main h1"
      end
    end
  end

  class HomePageTest < SystemTest
    def test_title
      visit "/"

      assert_accessible page
      assert_equal "Steve Polito is a full stack web developer in the Boston Area", page.title
      within "header[role='banner']" do
        page.assert_selector "h1", text: "Steve Polito is a full stack web developer in the Boston Area", count: 1
      end
    end

    def test_latest_posts
      visit "/"
      newest = posts.first(3)

      within "header[role='banner'] ul[aria-labelledby='latest-posts']" do
        page.assert_selector "li", count: 3

        newest.zip(page.all("li a")).each do |post, link|
          assert_equal post["title"], straight_quotes(link.text)
          assert_equal link_to(post), link[:href].delete_prefix(page.server_url)
        end
      end
      assert_selector "#latest-posts", text: "Latest"
    end

    def test_about_me
      visit "/"

      within "main section[aria-labelledby='about-me']" do
        assert_selector "h2#about-me", text: "About me"
        assert_text "Add about me section to homepage"
        assert_link "thoughtbot"
      end
    end

    def test_featured_post
      visit "/"
      post = posts.find { |front_matter| front_matter["featured_line"] }

      within "main section[aria-labelledby='featured-post']" do
        assert_selector "p", exact_text: post["featured_line"]
        assert_selector "h2#featured-post", text: post["title"]
        assert_includes straight_quotes(text), post["excerpt"]
        assert_link "Read the post", href: link_to(post)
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
          assert_link "GitHub", href: "https://github.com/stevepolitodesign"
          assert_link "RSS", href: "/feed.xml"
          assert_selector "a", count: 4
        end
      end
    end

    def test_footer
      visit_all_paths do |path|
        within "body > footer nav[aria-label='Footer']" do
          assert_link "Blog", href: "/blog"
          assert_link "Contact", href: "/contact"
          assert_link "GitHub", href: "https://github.com/stevepolitodesign"
          assert_link "RSS", href: "/feed.xml"
          assert_selector "a", count: 4
        end
      end
    end

    def test_pages_that_are_not_posts_have_no_post_details
      visit "contact.html"

      within "main" do
        assert_selector "h2", text: "Want to get in touch?"
        assert_no_selector "time"
        assert_no_text "References"
        assert_no_selector "h2", text: "Tags"
      end
    end

    def test_link_to_the_content
      visit "/blog/rails-setup-script-improvements.html"

      assert_selector "header[role='banner'] a[href='#content']", text: "Read the article"
      assert_selector "main#content"
    end
  end

  class BlogTest < SystemTest
    # All tests share one browser, so undo the window sizes and print mode that some of these set
    def teardown
      super
      browser = Capybara.current_session.driver.browser
      browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
      browser.execute_cdp("Emulation.setEmulatedMedia", media: "")
    end

    def test_blog
      visit "blog.html"

      assert_accessible page
      assert_equal "Latest posts from Steve Polito", page.title
      assert_lists_by_year posts
    end

    # The rules that hide posts are written for each category, in _includes/topic_styles.liquid
    def test_topics
      visit "blog.html"
      topics = posts.flat_map { |post| post["categories"] || [] }.tally

      within("fieldset") do
        assert_selector "legend", text: "Topics"
        assert_equal ["Everything (#{posts.size})"] + topics.map { |topic, count| "#{topic} (#{count})" }.sort,
          page.all("label").map(&:text).then { |first, *others| [first] + others.sort }
        assert page.find("label", text: "Everything").find("input", visible: :all).checked?
      end

      topics.each_key do |topic|
        page.all("fieldset label").find { |label| label.text.start_with?("#{topic} (") }.click

        assert_lists_by_year posts.select { |post| post["categories"]&.include?(topic) }
      end

      page.find("fieldset label", text: "Everything").click

      assert_lists_by_year posts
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

      within "main" do
        assert_selector "h2", text: "References", count: 1

        within "h2 + ul li" do
          assert_link "Resource One", href: "https://example.com"
        end
      end
    end

    def test_resources_as_json
      visit_post "post_with_resources_as_json"

      within "main" do
        assert_selector "h2", text: "References", count: 1

        within "h2 + ul li" do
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

      assert_equal ["/assets/js/pixels.js", "/assets/js/search.js"], page.all("script", visible: false).map { |script| script[:src] }
    end

    def test_images_have_dimensions
      visit "/worcester-turtle-boy-t-shirt.html"

      assert_selector "main img[width='1374'][height='1294']"
    end

    def test_no_resources
      visit_post "post_with_video"

      within "main" do
        assert_no_text "References"
        assert_no_selector "h2 + ul"
      end
    end

    def test_tags_and_categories
      visit_post "post_with_tags"

      within "main" do
        assert_selector "p", text: "Jan 3, 2022 in Ruby on Rails"
        assert_link "Ruby on Rails", href: "/categories/ruby-on-rails"
        assert_selector "h2", text: "Tags", count: 1

        within "h2 + ul li" do
          assert_link "Tutorial", href: "/tags/tutorial"
        end
      end
    end

    def test_no_tags
      visit_post "post_with_no_meta_data"

      assert_no_selector "main h2"
    end

    def test_navigation_on_posts
      visit_post "post_with_no_meta_data"

      assert_equal ["Main", "Footer"], page.all("nav").map { |nav| nav["aria-label"] }
    end

    def test_introduction
      visit_post "post_with_meta_data"

      assert_selector "main .introduction", exact_text: "Custom excerpt", count: 1
    end

    def test_introduction_is_never_bigger_than_the_headings
      font_size = "return parseFloat(getComputedStyle(document.querySelector(arguments[0])).fontSize)"
      visit "/fixtures/kitchen_sink.html"

      # Window width => sizes of the introduction, h2 and h3
      {1280 => [33, 44, 33], 700 => [33, 33, 22], 390 => [22, 33, 22], 320 => [22, 22, 22]}.each do |width, expected|
        resize_to width

        sizes = ["main .introduction", "main h2", "main h3"].map { |element| page.execute_script(font_size, element) }
        assert_equal expected, sizes, "#{width}px"
      end
    end

    # Jekyll makes the excerpt from the first paragraph, which would be there twice
    def test_generated_excerpts_are_not_introductions
      visit_post "post_with_no_meta_data"

      assert_no_selector ".introduction"
      assert_selector "main p", exact_text: "Post with no meta data", count: 1
    end

    def test_tables_can_be_scrolled_with_the_keyboard
      visit_post "kitchen_sink"

      assert_selector "main table", count: 3
      assert_no_selector "main table:not([tabindex='0'])"
    end

    def test_layout_of_every_element
      visit "/fixtures/kitchen_sink.html"

      [320, 390, 820, 1280].each do |width|
        resize_to width
        before = layout
        page.execute_script("dispatchEvent(new Event('beforeprint'))")
        assert_selector "pre .token.string"

        assert_equal before["window_width"], before["page_width"], "Scrolls sideways at #{width}px"
        assert_equal [[0, before["page_width"]]], before["code"].uniq, "Code doesn't reach both edges at #{width}px"
        assert_equal before, layout, "Highlighting moves the page at #{width}px"
        assert page.evaluate_script(<<~JS), "A copy button isn't inside its code at #{width}px"
          [...document.querySelectorAll(".code-toolbar")].every((block) => {
            const code = block.querySelector("pre").getBoundingClientRect();
            const button = block.querySelector("button").getBoundingClientRect();
            return button.top > code.top && button.bottom < code.bottom;
          })
        JS

        page.refresh
      end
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

    def test_code_gets_narrower_with_the_window
      scroll_widths = 'return [...document.querySelectorAll("pre")].map((pre) => pre.scrollWidth)'
      highlight = "dispatchEvent(new Event('beforeprint'))"
      visit "/fixtures/kitchen_sink.html"
      resize_to 390
      page.execute_script(highlight)
      assert_selector ".line-highlight", count: 2
      expected = page.execute_script(scroll_widths)

      resize_to 1280
      page.refresh
      page.execute_script(highlight)
      assert_selector ".line-highlight", count: 2
      resize_to 390

      assert_equal expected, page.execute_script(scroll_widths)
    end

    # They have the letters of the title in them, which would be printed twice
    def test_dithered_backgrounds_are_not_printed
      visit "/fixtures/kitchen_sink.html"
      assert_selector "canvas"

      page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", media: "print")

      assert_no_selector "canvas"
    end

    private

    def resize_to(width)
      page.driver.browser.execute_cdp(
        "Emulation.setDeviceMetricsOverride", width: width, height: 900, deviceScaleFactor: 1, mobile: false
      )
      # The browser tells the page about its new size just before it draws the next frame
      page.evaluate_async_script("requestAnimationFrame(() => requestAnimationFrame(arguments[0]))")
    end

    # Where everything on the page is, in whole pixels. Prism wraps code in a div, so that's left out.
    def layout
      page.evaluate_script(<<~JS)
        (() => {
          const box = (element) => element.getBoundingClientRect();
          return {
            window_width: document.documentElement.clientWidth,
            page_width: document.documentElement.scrollWidth,
            page_height: document.body.scrollHeight,
            code: [...document.querySelectorAll("pre")].map((pre) => [Math.round(box(pre).left), Math.round(box(pre).width)]),
            tops: [...document.querySelectorAll("main :is(h2, h3, h4, h5, p, pre, li, table, blockquote)")]
              .map((element) => Math.round(box(element).top + scrollY)),
          };
        })()
      JS
    end
  end

  # test/search_test.rb covers how search works
  class SearchDialogTest < SystemTest
    # All tests share one browser, so undo the size that one of these sets
    def teardown
      super
      Capybara.current_session.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
    end

    def test_only_results_on_other_sites_say_so
      visit "/contact.html"
      find("button[aria-label='Search']").click
      find("dialog input").send_keys "turbo"

      assert_selector "dialog [role='option']", text: "opens another site"
      page.all("dialog [role='option']").each do |result|
        external = !result[:href].start_with?(page.server_url)
        assert_equal external, result.text.include?("opens another site"), result[:href]
      end
    end

    def test_clicking_in_the_dialog_keeps_focus_in_the_input
      visit "/contact.html"
      find("button[aria-label='Search']").click
      find("dialog input").send_keys "zzz"
      find("dialog p", text: "No results").click

      assert_selector "dialog input:focus"
    end

    def test_enter_waits_for_search_to_load
      visit "/contact.html"
      execute_script <<~JS
        const load = window.fetch;
        window.fetch = async (...args) => {
          await new Promise((done) => { window.finishLoading = done; });
          return load(...args);
        };
      JS
      find("button[aria-label='Search']").click
      find("dialog input").send_keys "nested form scratch", :enter
      assert_no_selector "dialog [role='option']"
      execute_script "window.finishLoading()"

      assert_current_path %r{\A/blog/create-a-nested-form-in-rails-from-scratch}
    end

    def test_button_fits_beside_the_menu_on_the_smallest_phones
      page.driver.browser.execute_cdp(
        "Emulation.setDeviceMetricsOverride", width: 320, height: 600, deviceScaleFactor: 1, mobile: false
      )
      visit "/contact.html"

      logo = find(".site-header__logo").native.rect
      button = find("button[aria-label='Search']").native.rect
      assert_equal logo.y + logo.height / 2, button.y + button.height / 2
      assert_operator button.x + button.width, :<=, 320
    end
  end

  class ArchiveTest < SystemTest
    def test_category
      visit "categories/ruby-on-rails"

      assert_accessible page
      assert_equal "Latest Ruby on Rails posts from Steve Polito", page.title
      assert_lists_by_year posts.select { |post| post["categories"]&.include?("Ruby on Rails") }
    end

    def test_tag
      visit "tags/opinion"

      assert_accessible page
      assert_equal "Latest Opinion posts from Steve Polito", page.title
      assert_lists_by_year posts.select { |post| post["tags"]&.include?("Opinion") }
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
