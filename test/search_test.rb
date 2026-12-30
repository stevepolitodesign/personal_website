require "test_helper"
require "cgi"
require "json"

# https://github.com/stevepolitodesign/personal_website/issues/88
class SearchIndexTest < Minitest::Test
  FIELDS = %w[categories excerpt tags title type url]

  def setup
    assert_exist "search.json"
    @entries = JSON.parse(File.read("_site/search.json"))
  end

  # Exact, so a draft, a fixture, /thanks or /404 can't slip in and nothing can go missing
  def test_everything_that_should_be_found_is_in_once
    expected = {
      "post" => posts.map { |post| post["canonical_url"] || "/blog/#{post["slug"]}" },
      "category" => archives("categories"),
      "tag" => archives("tags"),
      "page" => ["/contact", "/worcester-turtle-boy-t-shirt"]
    }
    actual = @entries.group_by { |entry| entry["type"] }
      .transform_values { |entries| entries.map { |entry| CGI.unescape(entry["url"]).chomp("/").delete_suffix(".html") } }

    assert_equal expected.transform_values(&:sort), actual.transform_values(&:sort)
  end

  def test_every_entry_is_clean
    @entries.each do |entry|
      assert_equal FIELDS, entry.keys.sort
      refute_empty entry["title"].strip, entry["url"]
      # Leftover HTML or entities would be shown as they are
      refute_match(/<\/?[a-z][^>]*>|&#?\w+;/i, entry["title"] + entry["excerpt"], entry["url"])

      assert_equal "", entry["excerpt"], entry["url"] if %w[category tag].include?(entry["type"])
      assert_equal [[], []], entry.values_at("categories", "tags"), entry["url"] unless entry["type"] == "post"
    end
  end

  def test_posts_list_their_categories_and_tags_by_name
    entry = @entries.find { |candidate| candidate["title"] == "Introducing Top Secret" }

    assert_equal [["Artificial Intelligence", "Ruby"], ["Security"]], entry.values_at("categories", "tags").map(&:sort)
  end

  private

  def posts
    Dir["_posts/*.md"].map do |path|
      front_matter = YAML.safe_load(File.read(path)[/\A---\n(.+?)^---$/m, 1], permitted_classes: [Date, Time])
      front_matter.merge("slug" => File.basename(path, ".md")[11..])
    end
  end

  def archives(type)
    Dir["_site/#{type}/*/index.html"].map { |path| "/#{type}/#{File.basename(File.dirname(path))}" }
  end
end

class SearchTest < SystemTestCase
  RESULT = "dialog[open] a[href]"
  INPUT = "dialog[open] input"

  def setup
    Capybara.current_driver = :selenium_chrome_headless_offline
    visit "/contact.html"
  end

  # A new browser each time, because some tests change its size, platform or network
  def teardown
    page.quit
    super
  end

  def test_opening_and_closing
    assert_equal 0, times_index_was_loaded

    open_search
    assert_selector "#{INPUT}:focus"
    assert_no_selector RESULT
    page.send_keys :escape
    assert_no_selector "dialog"

    page.send_keys [:control, "k"]
    assert_selector "#{INPUT}:focus"
    click_button "Close"
    assert_no_selector "dialog"

    page.send_keys [:control, "k"]
    search "drupal"
    assert_selector RESULT
    assert_equal 1, times_index_was_loaded
  end

  # On a Mac, Ctrl+K deletes the rest of the line in a text field
  def test_shortcut_on_a_mac
    cdp "Emulation.setUserAgentOverride", userAgent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)",
      platform: "MacIntel", userAgentMetadata: {platform: "macOS", platformVersion: "15", architecture: "arm", model: "", mobile: false}
    visit "/contact.html"

    page.send_keys [:control, "k"]
    assert_no_selector "dialog"
    page.send_keys [:meta, "k"]
    assert_selector "#{INPUT}:focus"
  end

  def test_button_is_hidden_without_javascript
    assert_button "Search", enable_aria_label: true

    cdp "Emulation.setScriptExecutionDisabled", value: true
    visit "/contact.html"

    assert_link "Blog"
    assert_no_button "Search", enable_aria_label: true
  end

  def test_typos_still_find_posts
    open_search

    {
      "tubro" => "Process slow network requests with Turbo and Active Model",
      "drupl views" => "Drupal Smartqueue Taxonomy Tutorial",
      "raisl form" => "Create a Nested Form in Rails from Scratch"
    }.each do |query, title|
      search query
      assert_selector RESULT, text: title
    end

    search "rails"
    assert_selector RESULT, count: 10
  end

  # "views" is in the first one's title, the second one's tags and the third one's excerpt
  def test_title_matches_come_first_then_tags_then_excerpts
    open_search
    search "views"

    assert_selector RESULT, text: "Conditionally render a Turbo Frame"
    titles = page.all(RESULT).map(&:text)
    order = ["Conditionally render a Turbo Frame", "Drupal Smartqueue Taxonomy Tutorial", "Display Field Values in an Accordion"]
      .map { |title| titles.index { |text| text.include?(title) } }

    refute_includes order, nil, titles.inspect
    assert_equal order.sort, order, titles.inspect
  end

  # Enter comes straight after the last letter, so it can't open a result for "drupal"
  def test_enter_opens_the_first_result_of_what_was_just_typed
    open_search
    search "drupal"
    assert_selector RESULT

    search "nested form scratch", :enter

    assert_current_path %r{\A/blog/create-a-nested-form-in-rails-from-scratch}
  end

  def test_arrow_keys_choose_which_result_opens
    # Too short for ten results, so they have to scroll
    cdp "Emulation.setDeviceMetricsOverride", width: 375, height: 500, deviceScaleFactor: 1, mobile: false
    open_search
    search "drupal"
    assert_selector RESULT, count: 10
    links = page.all(RESULT).to_a

    assert_selected links[0]
    page.send_keys(*[:down] * 9)
    assert_selected links[9]
    assert_in_view links[9]
    assert_in_view find(INPUT)

    page.send_keys :up
    assert_selected links[8]
    url = links[8][:href]
    page.send_keys :enter
    assert_current_path url, url: true
  end

  def test_results_show_their_excerpt_and_type
    open_search

    search "nested form scratch"
    assert_selector "dialog", text: /The Rails Guides give a great example of how to create nested forms.*post/m
    search "jamstack"
    assert_selector "dialog", text: /JAMstack.*category/m
  end

  # Our page for these posts only redirects
  def test_posts_on_other_sites_open_there
    open_search
    search "slow network requests turbo"

    assert_selector RESULT, text: "Process slow network requests with Turbo"
    assert_text "opens another site"
    page.send_keys :enter
    assert_current_path "https://thoughtbot.com/blog/process-network-requests-with-turbo", url: true
  end

  def test_no_results
    open_search
    search "<b>zzqx</b>"

    # As it was typed, not as HTML
    assert_text(/No results for ['‘]<b>zzqx<\/b>['’]/)
    assert_no_selector RESULT

    search ""
    assert_no_text "No results"
  end

  def test_index_fails_to_load
    cdp "Network.enable"
    cdp "Network.setBlockedURLs", urls: ["*search.json*"]
    open_search
    search "rails"

    assert_text "Search didn't load. See every post instead."
    assert_link "See every post", href: "/blog"
    assert_no_text "No results"
  end

  def test_every_state_is_accessible
    {"phone" => [375, 812], "desktop" => [1280, 900]}.each_value do |width, height|
      cdp "Emulation.setDeviceMetricsOverride", width: width, height: height, deviceScaleFactor: 1, mobile: false
      visit "/contact.html"
      assert_accessible page

      open_search
      assert_accessible page
      search "turbo"
      assert_selector RESULT
      assert_accessible page
      search "zzqx"
      assert_text "No results"
      assert_accessible page
    end
  end

  private

  def open_search
    within("header[role='banner']") { click_button "Search", enable_aria_label: true }
    assert_selector INPUT
  end

  # Replaces the query one key at a time, the way someone types it
  def search(query, *keys)
    find(INPUT).send_keys [:control, "a"], :backspace, query, *keys
  end

  # Focus stays in the input, so this attribute is how a screen reader knows which result is selected
  def assert_selected(link)
    assert_selector "#{INPUT}:focus"
    selected = page.evaluate_script(<<~JS, link)
      ((link) => {
        const active = document.getElementById(document.activeElement.getAttribute("aria-activedescendant"));
        return !!active && (active.contains(link) || link.contains(active));
      })(arguments[0])
    JS
    assert selected, "Expected #{link.text.inspect} to be the selected result"
  end

  def assert_in_view(element)
    in_view = page.evaluate_script(<<~JS, element)
      ((element) => {
        const box = element.getBoundingClientRect();
        const top = document.elementFromPoint(box.left + box.width / 2, box.top + box.height / 2);
        return !!top && (element.contains(top) || top.contains(element)) && box.top >= 0 && box.bottom <= innerHeight;
      })(arguments[0])
    JS
    assert in_view, "Expected #{element.tag_name} to be in view"
  end

  def times_index_was_loaded
    page.evaluate_script("performance.getEntriesByType('resource').filter(({ name }) => name.includes('search.json')).length")
  end

  def cdp(command, **options)
    page.driver.browser.execute_cdp(command, **options)
  end
end
