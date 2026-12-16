# frozen_string_literal: true

require_relative "app"

# Never publish an unauthenticated queue dashboard. Jobs can contain sensitive data.
password = ENV["RESQUE_WEB_PASSWORD"].to_s
unless password.strip.empty?
  require "resque/server"
  Resque::Server.set :host_authorization, Sinatra::Application.host_authorization
  Resque::Server.disable :show_exceptions, :dump_errors

  map "/resque" do
    use Rack::Protection::HostAuthorization, Sinatra::Application.host_authorization
    use Rack::Auth::Basic, "Resque" do |user, supplied|
      user == "admin" && Rack::Utils.secure_compare(supplied, password)
    end
    run Resque::Server
  end
end

map "/" do
  run Sinatra::Application
end
