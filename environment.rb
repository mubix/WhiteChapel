# frozen_string_literal: true

require "bundler/setup"
require "resque"

Resque.redis = ENV.fetch("REDIS_URL", "redis://127.0.0.1:6379/0")

# Tire reads ELASTICSEARCH_URL on first use. Web startup and view tests
# should not load the legacy client or depend on a running cluster.
autoload :Tire, "tire"
config_path = File.join(__dir__, "elastic.conf")
url = ENV["ELASTICSEARCH_URL"]
url ||= File.open(config_path, &:gets)&.strip if File.file?(config_path)
ENV["ELASTICSEARCH_URL"] = url.delete_suffix("/") unless url.to_s.empty?
