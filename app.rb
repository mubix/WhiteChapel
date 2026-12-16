#!/usr/bin/env ruby

# Rack reads this limit when its multipart parser is loaded. It also applies
# when the request has no declared length.
ENV["RACK_MULTIPART_PARSER_BYTESIZE_LIMIT"] ||= (16 * 1024 * 1024).to_s

require_relative "environment"
require "sinatra"

# Keep worker-only libraries out of web startup.
autoload :EnqueuePasswords, File.expand_path("importer", __dir__)
autoload :EnqueueBulk, File.expand_path("importer", __dir__)

configure do
  set :run, $PROGRAM_NAME == __FILE__
  set :bind, "127.0.0.1"
  set :public_folder, File.join(__dir__, "static")
  set :per_page, 25
  set :protection, reaction: :deny
  extra_hosts = ENV.fetch("ALLOWED_HOSTS", "").split(",").map(&:strip).reject(&:empty?)
  set :host_authorization, permitted_hosts: %w[localhost 127.0.0.1 [::1]] + extra_hosts
  disable :logging, :dump_errors, :show_exceptions, :method_override
end

# Reject unsafe requests before Sinatra parses any form fields.
class FormGuard
  MAX_BYTES = Integer(ENV.fetch("RACK_MULTIPART_PARSER_BYTESIZE_LIMIT"))
  raise ArgumentError, "Upload limit must be positive" unless MAX_BYTES.positive?

  def initialize(app)
    @app = app
  end

  def call(env)
    request = Rack::Request.new(env)
    if request.post?
      return [403, {}, ["Same-origin requests only"]] unless env["HTTP_ORIGIN"] == request.base_url
      return [413, {}, ["Request too large"]] if request.content_length.to_i > MAX_BYTES
      return [400, {}, ["Submit form fields in the request body"]] unless request.query_string.empty?
    end
    @app.call(env)
  end
end

use FormGuard

before do
  headers "Cache-Control" => "no-store",
          "Referrer-Policy" => "same-origin",
          "X-Content-Type-Options" => "nosniff",
          "Content-Security-Policy" => "default-src 'self'; object-src 'none'; base-uri 'none'; frame-ancestors 'none'; form-action 'self'"
end

helpers do
  def escape(value)
    Rack::Utils.escape_html(value.to_s)
  end

  def uploaded_file(name)
    part = params[name]
    return part[:tempfile] if part.is_a?(Hash) && part[:tempfile].respond_to?(:read)

    @error = "Choose a file before uploading."
    halt 400, erb(:upload)
  end

  def search_field(name)
    value = params[name]
    return value if value.is_a?(String) && !value.strip.empty? && params[:p].to_s.match?(/\A\d{0,6}\z/)

    @error = "Check your search and try again."
    halt 400, erb(:index)
  end
end

def parse_file(filedata)
	lines = filedata.split("\n") #split out file into separate lines
	lines.collect! {|x| x.chomp } # deal with Windows' stupid \r\n
	return lines
end

def parse_pwdump(lines)
	results = {}
	results['found'] = []
	results['unknown'] = []
	lines.delete_if {|x| x =~ /^((?!:::).)*$/ }
	lines.each do |line|
		parts = line.split(':')
		if parts.size == 4
			if parts[2].upcase != 'AAD3B435B51404EEAAD3B435B51404EE' then

				lm = Tire.search( 'whitechapel-hashes' ) do |search|
					search.query { |query| query.string "hash:#{parts[2]}" }
				end
				lm.filter :terms, :hashtype => ["lm"]

				if lm.results.size > 0 then
					results['found'] << {'username' => parts[0], 'password' => lm.results[0]['password'], 'hash' => parts[2], 'hashtype' => 'lm' }
				else
					results['unknown'] << {'username' => parts[0], 'hash' => parts[2], 'hashtype' => 'lm' }
				end
			end

			ntlm = Tire.search( 'whitechapel-hashes' ) do |search|
				search.query { |query| query.string "hash:#{parts[3]}" }
			end
			ntlm.filter :terms, :hashtype => ["ntlm"]

			if ntlm.results.size > 0 then
				results['found'] << {'username' => parts[0], 'password' => ntlm.results[0]['password'], 'hash' => parts[3], 'hashtype' => 'ntlm' }
			else
				results['unknown'] << {'username' => parts[0], 'hash' => parts[3], 'hashtype' => 'ntlm' }
			end
		end
	end
	puts 'Finished parsing pwdump file'
	return results
end

get '/' do
	erb :index
end

post '/search/pass' do
	q = search_field(:q)
	f = params[:p].to_i*settings.per_page

	Resque.enqueue(EnqueuePasswords, q)

	@s = Tire.search( 'whitechapel-hashes' ) do |search|
		search.query { |query| query.string "password:\"#{q}\"" }
		search.size settings.per_page
		search.from f
	end

	erb :search
end

post '/search/hash' do
	h = search_field(:h)
	f = params[:p].to_i*settings.per_page

	@s = Tire.search( 'whitechapel-hashes' ) do |search|
		search.query { |query| query.string "hash:#{h}" }
		search.size settings.per_page
		search.from f
	end

	erb :search
end

# Handle GET-request (Show the upload form)
get "/upload" do
  erb :upload
end

post "/upload/dictionary" do
	counter = 0
	queue = []
	dictionaryfile = uploaded_file("dictionary").read.split("\n")

	dictionaryfile.each do |x|
		queue << "#{x.chomp.force_encoding('UTF-8')}"
		if counter == 1000 then
			Resque.enqueue(EnqueueBulk, queue)
			counter = 0
			queue = []
		end
		counter += 1
	end
	Resque.enqueue(EnqueueBulk, queue)
	@notice = "File added to the import queue."
	erb :upload
end

# Handle POST-request (Receive and save the uploaded file)
post "/upload/pwdump" do
	pwdumpoutput = uploaded_file("pwdump").read
	lines = parse_file(pwdumpoutput)
	@results = parse_pwdump(lines)
	erb :uploadprocessing
end

not_found do
  @error = "Page not found."
  erb :index
end
