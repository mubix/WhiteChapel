source "https://rubygems.org"

ruby "~> 3.4.0"

gem "sinatra", "~> 4.2", ">= 4.2.2"
gem "rack", "~> 3.2", ">= 3.2.9"
gem "rackup", "~> 2.3"
gem "puma", "~> 8.2"
gem "resque", "~> 3.2"
gem "rake", "~> 13.4"
gem "foreman", "~> 0.90"

# Installed by default. The web security tests can run without these gems.
group :legacy do
  # Security floors for transitive dependencies of the legacy client.
  gem "activesupport", "~> 8.1", ">= 8.1.4.1"
  gem "concurrent-ruby", "~> 1.3", ">= 1.3.7"

  # Tire requires rest-client 1.x and mime-types < 3. Releases 2.6 through
  # 2.99 use argument names that Ruby 3 reserves for numbered parameters.
  gem "tire", "~> 0.6.2"
  gem "mime-types", "~> 2.5.0"

  # Keep the existing API. The newest librex release is a placeholder.
  gem "librex", "0.0.999"
end

group :test do
  gem "bundler-audit", "~> 0.9.3"
  gem "minitest", "~> 6.1"
end
