# Acceptance tests for the Ruby upgrade. scripts/check.sh runs them once the
# Gemfile moves off Ruby 3.1.2.
#
# Delete this folder and its step in scripts/check.sh after the upgrade is
# merged, because the next blog post will change the pages on purpose.
#
#   bundle exec ruby test/acceptance/ruby_upgrade.rb            # run the tests
#   bundle exec ruby test/acceptance/ruby_upgrade.rb --baseline # record the pages (Ruby 3.1.2 only)

require "bundler"
require "digest"
require "json"
require "nokogiri"
require "tmpdir"

module RubyUpgrade
  OLD_VERSION = "3.1.2"
  TARGET_SERIES = "3.4"
  BASELINE = File.expand_path("ruby_upgrade_baseline.json", __dir__)
  EXISTING_TESTS = "test/personal_site_test.rb"

  # Builds what Netlify publishes, and describes each page by what a reader or
  # search engine sees, so harmless changes in whitespace don't count.
  def self.snapshot
    Dir.mktmpdir do |site|
      env = {"JEKYLL_ENV" => "production", "TZ" => "UTC"}
      system(env, "bundle", "exec", "jekyll", "build", "-d", site, out: File::NULL) || abort("jekyll build failed")

      files = Dir.glob("**/*", base: site).select { |path| File.file?(File.join(site, path)) }.sort
      {
        "files" => files.reject { |path| path.start_with?("assets/images/") },
        "pages" => files.grep(/\.html\z/).to_h { |path| [path, describe_page(File.read(File.join(site, path)))] },
        "feed" => describe_feed(File.read(File.join(site, "feed.xml"))),
        "sitemap" => digest(Nokogiri::XML(File.read(File.join(site, "sitemap.xml"))).remove_namespaces!.css("loc").map(&:text).sort),
        "css_selectors" => digest(File.read(File.join(site, "assets/css/main.css")).scan(/([^{}]+)\{/).flatten.map { |selector| squish(selector) }.uniq.sort)
      }
    end
  end

  def self.describe_page(html)
    page = Nokogiri::HTML(html)
    {
      "text" => digest(squish(page.at("body").text)),
      "elements" => digest(page.css("body *").map(&:name)),
      "links" => digest(page.css("[href], [src]").map { |node| node["href"] || node["src"] }),
      "meta" => digest(page.css("title, meta").map { |node| [node["name"] || node["property"], node["content"] || squish(node.text)] })
    }
  end

  def self.describe_feed(xml)
    entries = Nokogiri::XML(xml).remove_namespaces!.css("entry")
    digest(entries.map { |entry| %w[id title published content].map { |name| squish(entry.at(name)&.text.to_s) } })
  end

  def self.squish(text) = text.gsub(/[[:space:]]+/, " ").strip

  def self.digest(value) = Digest::SHA256.hexdigest(JSON.generate(value))[0, 16]

  def self.record_baseline
    abort("Record the baseline on Ruby #{OLD_VERSION}, not #{RUBY_VERSION}") unless RUBY_VERSION == OLD_VERSION

    baseline = snapshot.merge("existing_tests" => Digest::SHA256.file(EXISTING_TESTS).hexdigest)
    File.write(BASELINE, JSON.pretty_generate(baseline) + "\n")
    puts "Recorded #{baseline["pages"].size} pages"
  end
end

if ARGV.include?("--baseline")
  RubyUpgrade.record_baseline
  exit
end

require "minitest/autorun"

class RubyUpgradeTest < Minitest::Test
  def self.baseline = @baseline ||= JSON.parse(File.read(RubyUpgrade::BASELINE))

  def self.current = @current ||= RubyUpgrade.snapshot

  def baseline = self.class.baseline

  def current = self.class.current

  def test_runs_on_the_new_ruby
    assert_equal RubyUpgrade::TARGET_SERIES, RUBY_VERSION[/\A\d+\.\d+/]
  end

  def test_every_version_file_names_the_same_ruby
    assert_equal [RUBY_VERSION], Bundler.definition.ruby_version.versions, "Gemfile"
    assert_equal RUBY_VERSION, File.read("Gemfile.lock")[/^RUBY VERSION\n\s+ruby (\d+\.\d+\.\d+)/, 1], "Gemfile.lock"
    assert_equal RUBY_VERSION, File.read(".tool-versions")[/^ruby (\S+)/, 1], ".tool-versions"
    # Netlify reads this file, and its docs ask for no trailing newline
    assert_path_exists ".ruby-version"
    assert_equal RUBY_VERSION, File.read(".ruby-version"), ".ruby-version"
  end

  def test_ci_uses_the_version_files
    refute_match(/^\s*ruby-version:/, File.read(".github/workflows/ci.yml"))
  end

  def test_existing_tests_are_unchanged
    assert_equal baseline["existing_tests"], Digest::SHA256.file(RubyUpgrade::EXISTING_TESTS).hexdigest
  end

  def test_same_files_are_published
    assert_empty baseline["files"] - current["files"], "No longer published"
    assert_empty current["files"] - baseline["files"], "Newly published"
  end

  def test_pages_are_the_same
    changed = baseline["pages"].filter_map do |path, expected|
      actual = current["pages"].fetch(path, {})
      parts = expected.keys.reject { |part| expected[part] == actual[part] }
      "#{path}: #{parts.join(", ")}" if parts.any?
    end

    assert_empty changed, "Pages that differ from Ruby #{RubyUpgrade::OLD_VERSION}"
  end

  def test_feed_sitemap_and_styles_are_the_same
    %w[feed sitemap css_selectors].each { |part| assert_equal baseline[part], current[part], part }
  end
end
