# frozen_string_literal: true

require "bundler/setup"
require "rake/testtask"
require "resque/tasks"

task "resque:setup" do
  require_relative "importer"
  ENV["QUEUE"] ||= "passque,bulkque"
end

desc "Start the Resque worker"
task "jobs:work" => "resque:work"

Rake::TestTask.new do |test|
  test.pattern = "test/**/*_test.rb"
end

task default: :test

# Preserve the original mapping for existing installations. Never mutate
# Elasticsearch just because a web process started.
desc "Create the legacy index only if it is missing"
task "db:prepare" do
  require_relative "environment"
  Tire.index 'whitechapel-hashes' do
    next if exists?
    created = create :mappings => {
      :document => {
        :properties => {
          :password  => { :type => 'string', :index => 'not_analyzed', :include_in_all => false },
          :hash      => { :type => 'string', :analyzer => 'snowball'  },
          :type      => { :type => 'string'},
          :hashtype  => { :type => 'string'}
        }
      }
    }
    abort "Index creation failed" unless created
  end
end
