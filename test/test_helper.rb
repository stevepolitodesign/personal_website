require "minitest/autorun"
require "minitest/hooks/test"
require "minitest/rg"
require "capybara/minitest"
require "nokogiri"
require "rack"
require "selenium-webdriver"
require "yaml"
require "axe/matchers/be_axe_clean"

ENV["JEKYLL_ENV"] ||= "test"

system("bundle exec jekyll build", out: File::NULL) || abort("jekyll build failed, so there is no site to test")

# Serves the built site. A folder's URL works with or without a trailing slash.
class BuiltSite
  ROOT = File.expand_path("_site")

  def initialize
    @files = Rack::Files.new(ROOT)
  end

  def call(env)
    path = env["PATH_INFO"]
    path = File.join(path, "index.html") if File.directory?(File.join(ROOT, path))
    @files.call(env.merge("PATH_INFO" => path))
  end
end

# Posts with a canonical_url send the browser to another site straight away. This
# serves them without that redirect, so that our page is audited and not theirs.
# A redirect with a delay is an accessibility violation, so it's left for axe to find.
class BuiltSiteWithoutRedirects < BuiltSite
  REDIRECT = /<meta http-equiv="refresh" content="0;[^>]*>/

  def call(env)
    status, headers, body = super
    return [status, headers, body] unless headers["content-type"].to_s.start_with?("text/html")

    html = +""
    body.each { |chunk| html << chunk }
    body.close if body.respond_to?(:close)
    [status, headers.except("content-length"), [html.sub(REDIRECT, "")]]
  end
end

Capybara.app = BuiltSite.new
Capybara.default_driver = :selenium_chrome_headless
Capybara.server = :webrick

# Blocks other sites, so that results don't depend on Google Fonts or YouTube
Capybara.register_driver :selenium_chrome_headless_offline do |app|
  options = Selenium::WebDriver::Chrome::Options.new
  options.add_argument("--headless=new")
  options.add_argument("--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1")
  Capybara::Selenium::Driver.new(app, browser: :chrome, options: options)
end

# Audit in the page itself. The default opens a new tab for each audit and looks
# inside embedded videos, which we don't control.
Axe::Configuration.instance.legacy_mode = true
Axe::Configuration.instance.skip_iframes = true

module Minitest::Assertions
  def assert_exist(filename, msg = nil)
    msg = message(msg) { "Expected '#{filename}' to exist" }
    assert_path_exists("_site/#{filename}", msg)
  end

  def refute_exist(filename, msg = nil)
    msg = message(msg) { "Expected '#{filename}' not to exist" }
    refute_path_exists("_site/#{filename}", msg)
  end
end

module TestServer
  def kill_jekyll_test_server
    # On Linux the process is named "bundle", so match the whole command
    system("pkill", "-9", "-f", "jekyll serve --detach --port=1234")
  end

  def start_jekyll_test_server
    system("bundle exec jekyll serve --detach --port=1234", out: File::NULL)
  end
end

class IntegrationTestCase < Minitest::Test
  include Minitest::Hooks
  include TestServer

  def before_all
    start_jekyll_test_server
  end

  def after_all
    kill_jekyll_test_server
  end

  def read_file(path)
    File.read("_site/#{path}")
  end
end

class SystemTestCase < Minitest::Test
  include Capybara::DSL
  include Capybara::Minitest::Assertions

  def teardown
    Capybara.reset_sessions!
    Capybara.use_default_driver
  end

  def check_for_broken_images(current_path)
    Capybara.current_driver = :rack_test
    page.all("img").each do |img|
      path = img[:src]

      visit path
      assert_equal 200, page.status_code, "Expected image #{path} to exist on #{current_path}"
    end
  end

  def list_of_paths
    visit "sitemap.xml"

    page.all("loc").map { |item| item.text }.uniq.sort
  end

  def visit_all_paths
    Capybara.current_driver = :rack_test
    paths = list_of_paths

    paths.each do |path|
      visit path

      visit_html_path(path) if page.status_code != 200
      yield
    end
  end

  def visit_html_path(path)
    visit path.concat(".html")

    if page.status_code != 200
      flunk "Expected #{current_url} to exist."
    end
  end

  def visit_post(path)
    Capybara.current_driver = :rack_test
    visit_html_path("/fixtures/#{path}")
  end

  # axe tags each rule with the version of WCAG that added it, so WCAG 2.1 AA is all four
  AXE_TAGS = [:wcag2a, :wcag2aa, :wcag21a, :wcag21aa, "best-practice"]

  def audit(page)
    Axe::Matchers::BeAxeClean.new.according_to(*AXE_TAGS).with_options(iframes: false).audit(page)
  end

  def assert_accessible(page)
    result = audit(page)
    assert(result.passed?, result.failure_message)
  end
end
