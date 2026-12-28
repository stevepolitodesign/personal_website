# frozen_string_literal: true

source "https://rubygems.org"
ruby "4.1.0"

gem "bigdecimal" # Liquid needs this, and Ruby 3.4 no longer includes it by default
gem "csv" # Jekyll needs this, and Ruby 3.4 no longer includes it by default
# Jekyll needs this. 1.2.7, the latest release, does not compile on Ruby 4.1, but this commit does.
# Remove this line once there is a newer release: https://github.com/eventmachine/eventmachine/issues/1032
gem "eventmachine", github: "eventmachine/eventmachine", ref: "e4f55083c576148e97c50cfdb6714b32eff224f6"
gem "fastimage", "~> 2.4"
gem "jekyll"
gem "mdl", "~> 0.12.0"
gem "prettier", "~> 3.2"
gem "rake", "~> 13.0"

group :jekyll_plugins do
  gem "jekyll-archives", "~> 2.2"
  gem "jekyll-feed", "~> 0.17.0"
  gem "jekyll-sitemap", "~> 1.4"
  gem "jekyll-youtube", "~> 1.0"
end

group :test do
  gem "axe-core-api", "~> 4.5"
  gem "capybara", "~> 3.38"
  gem "minitest", "~> 5.16"
  gem "minitest-hooks", "~> 1.5"
  gem "minitest-rg", "~> 5.2"
  gem "ostruct" # axe-core-api and json need this, and Ruby 4.0 no longer includes it by default
  gem "rack", "~> 3.2"
  gem "rackup", "~> 2.2" # Capybara needs this to run WEBrick with Rack 3
  gem "selenium-webdriver", "~> 4.7"
  gem "standard", "~> 1.19"
end
