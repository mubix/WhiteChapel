# frozen_string_literal: true

ENV["APP_ENV"] = "test"
ENV["ALLOWED_HOSTS"] = "internal.example"
ENV.delete("RESQUE_WEB_PASSWORD")

require "minitest/autorun"
require "rack"
require "base64"

class WebTest < Minitest::Test
  APP = Rack::Builder.parse_file(File.expand_path("../config.ru", __dir__))
  HOST = { "HTTP_HOST" => "localhost" }.freeze
  ORIGIN = HOST.merge("HTTP_ORIGIN" => "http://localhost").freeze

  def setup
    @http = Rack::MockRequest.new(Rack::Lint.new(APP))
  end

  def test_home_uses_post_and_does_not_echo_query_strings
    response = @http.get("/?q=private-example", HOST)
    assert_equal 200, response.status
    assert_equal 2, response.body.scan('method="post"').length
    refute_includes response.body, "private-example"
    assert_equal "no-store", response["cache-control"]
    assert_equal "same-origin", response["referrer-policy"]
    assert_includes response["content-security-policy"], "form-action 'self'"
    refute_includes response.body, "/lib/"
  end

  def test_static_files_and_404
    assert_equal 200, @http.get("/app.css", HOST).status
    assert_equal 200, @http.get("/table.js", HOST).status
    assert_equal 404, @http.get("/missing", HOST).status
    assert_equal 404, @http.get("/search/pass", HOST).status
    assert_equal 404, @http.get("/search/hash", HOST).status
  end

  def test_templates_escape_untrusted_text_without_loading_the_backend
    preview = Class.new(Sinatra::Application) do
      get "/fixture" do
        @results = { "found" => [{ "username" => "<example>" }], "unknown" => [] }
        erb :uploadprocessing
      end

      get "/table" do
        rows = [{ "hashtype" => "<example>" }]
        def rows.total = size
        @s = Struct.new(:results).new(rows)
        erb :search
      end
    end
    http = Rack::MockRequest.new(preview)
    %w[/fixture /table].each do |path|
      response = http.get(path, HOST)
      assert_equal 200, response.status
      assert_includes response.body, "&lt;example&gt;"
      refute_includes response.body, "<example>"
    end
  end

  def test_host_and_forwarded_host
    assert_equal 200, @http.get("/", "HTTP_HOST" => "internal.example").status
    assert_equal 403, @http.get("/", "HTTP_HOST" => "other.example").status
    assert_equal 403, @http.get("/", HOST.merge("HTTP_X_FORWARDED_HOST" => "other.example")).status
  end

  def test_missing_or_untrusted_origin_is_rejected
    assert_equal 403, @http.post("/upload/dictionary", HOST).status
    foreign = HOST.merge("HTTP_ORIGIN" => "https://other.example")
    assert_equal 403, @http.post("/upload/dictionary", foreign).status
  end

  def test_size_limit_is_checked_before_body_parsing
    oversized = ORIGIN.merge("CONTENT_LENGTH" => (FormGuard::MAX_BYTES + 1).to_s)
    assert_equal 413, @http.post("/upload/dictionary", oversized).status
  end

  def test_missing_upload_and_empty_search_fail_without_external_services
    assert_equal 200, @http.get("/upload", HOST).status
    assert_equal 400, @http.post("/upload/dictionary", ORIGIN).status
    assert_equal 400, @http.post("/upload/pwdump", ORIGIN).status
    assert_equal 400, @http.post("/search/pass", ORIGIN).status
    assert_equal 400, @http.post("/search/hash", ORIGIN).status
    assert_equal 400, @http.post("/search/pass?q=example", ORIGIN).status
  end

  def test_dashboard_is_disabled_by_default
    assert_equal 404, @http.get("/resque/", HOST).status
  end

  def test_opt_in_dashboard_requires_authentication
    ENV["RESQUE_WEB_PASSWORD"] = "test-only"
    app = Rack::Builder.parse_file(File.expand_path("../config.ru", __dir__))
    http = Rack::MockRequest.new(Rack::Lint.new(app))
    assert_equal 401, http.get("/resque/", HOST).status
    bad = HOST.merge("HTTP_AUTHORIZATION" => "Basic #{Base64.strict_encode64('admin:wrong')}")
    assert_equal 401, http.get("/resque/", bad).status
    auth = HOST.merge("HTTP_AUTHORIZATION" => "Basic #{Base64.strict_encode64('admin:test-only')}")
    assert_equal 302, http.get("/resque/", auth).status
    assert_equal 302, http.get("/resque/", auth.merge("HTTP_HOST" => "internal.example")).status
    assert_equal 403, http.get("/resque/", auth.merge("HTTP_HOST" => "other.example")).status
  ensure
    ENV.delete("RESQUE_WEB_PASSWORD")
  end
end
