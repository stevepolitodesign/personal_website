require "test_helper"

class CategoryMergeTest < SystemTestCase
  MOVED_TO_CATEGORIES = {
    "artificial-intelligence" => [
      "rate limits in Rails",
      "Introducing Top Secret",
      "PII filtering for RubyLLM with Top Secret",
      "Introducing my Agent Skills",
      "A pragmatic guide to AI-assisted development"
    ],
    "web-development" => [
      "How to design a join code system",
      "Your chat bot needs a better rate limit strategy"
    ]
  }

  def setup
    Capybara.current_driver = :rack_test
  end

  # Compares slugs, so "Web development" and "Web Development" are the same name
  def test_no_name_is_both_a_category_and_a_tag
    categories = archives("categories")
    tags = archives("tags")

    refute_empty categories
    refute_empty tags
    assert_empty categories & tags
  end

  def test_edited_posts_keep_their_other_categories_and_tags
    posts = {
      "open-ai-rate-limits" => [["Artificial Intelligence", "Ruby on Rails"], []],
      "top-secret" => [["Artificial Intelligence", "Ruby"], ["Security"]],
      "ruby-llm-top-secret" => [["Artificial Intelligence", "Ruby"], ["Security"]],
      "join-code-system-design" => [["Ruby on Rails", "Web Development"], ["Design"]],
      "chat-bot-per-user-rate-limits" => [["Artificial Intelligence", "Ruby on Rails", "Web Development"], ["Chat Bot"]],
      "agent-skills" => [["Artificial Intelligence"], ["Tutorial"]],
      "a-pragmatic-guide-to-ai-assisted-development" => [["Artificial Intelligence"], ["Tutorial"]]
    }

    posts.each do |post, expected|
      visit_html_path("/blog/#{post}")
      assert_equal expected, [names_linked_to("categories"), names_linked_to("tags")], post
    end
  end

  MOVED_TO_CATEGORIES.each do |slug, posts|
    define_method("test_old_#{slug.tr("-", "_")}_tag_url_leads_to_its_posts") do
      # Netlify ignores a redirect if there's a page at the old URL
      refute_exist "tags/#{slug}/index.html"

      redirects = File.readlines("_site/_redirects").to_h { |line| line.split.first(2) }
      assert_includes redirects, "/tags/#{slug}"

      visit redirects["/tags/#{slug}"]
      assert_equal 200, page.status_code
      posts.each { |title| assert_link title }
    end
  end

  # The build only adds images, so these stay published until someone deletes them
  def test_old_tag_images_are_deleted
    MOVED_TO_CATEGORIES.each_key do |slug|
      refute_path_exists "assets/images/open-graph/tag/#{slug}.png"
    end
  end

  private

  def archives(type)
    Dir["_site/#{type}/*/index.html"].map { |path| File.basename(File.dirname(path)) }
  end

  def names_linked_to(type)
    page.all("main a[href^='/#{type}/']").map(&:text).sort
  end
end
