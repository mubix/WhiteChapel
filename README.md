# White Chapel Password Auditing Framework

White Chapel is an internal Sinatra application for authorized password audits.
It handles sensitive data, including plaintext values in Redis jobs and
Elasticsearch documents. **Keep the app and both data stores private.** The
main application has no built-in user authentication. Require authenticated
access and TLS at the network boundary before allowing other users to connect.
Avoid logging request bodies, job arguments or search results.

## Upgrading an existing installation

Use the Ruby version in `.ruby-version` (3.4.13) and the Bundler version
recorded in `Gemfile.lock` (2.6.9). Install from the checked-in lockfile. It
contains SHA-256 checksums and includes the legacy integration by default.
Native gems require a C compiler and Ruby development headers.

```sh
BUNDLE_FROZEN=true bundle install
bundle check
bundle exec rake test
bundle exec bundle-audit check --update
```

The tests run without Redis, Elasticsearch or private data. The audit needs
Git and network access to refresh the Ruby Advisory Database. A clean audit
covers known gem advisories only. Test any data-store changes separately
against a disposable copy before upgrading a live installation.

### Changes to review

- The Procfile runs Puma on `127.0.0.1:4567` and a Resque worker. The old
  file watcher and standalone Resque web process have been removed.
- The web process no longer creates or deletes Elasticsearch indexes on
  startup. Existing indexes are left alone. The original mapping is preserved
  in the separate `db:prepare` task for legacy installations. It skips an
  existing index and does not migrate data.
- Search and pagination use POST. Old search URLs no longer submit values.
  The app rejects POSTs with a missing or mismatched Origin, query parameters,
  or a declared body larger than the configured limit. Configure a matching
  limit at your reverse proxy and overwrite forwarded headers at that boundary.
- The browser uses local CSS, native file controls and a small table sorter.
  There is no JavaScript build step. The two unfinished upload options are
  unavailable.
- The queue dashboard is off by default. When enabled, `/resque` in
  `config.ru` requires HTTP Basic authentication. It can display sensitive
  job data. Restrict it to administrators.

### Configuration

| Setting | Default and purpose |
| --- | --- |
| `ELASTICSEARCH_URL` | Overrides the first line of the ignored `elastic.conf` file. Otherwise Tire defaults to `http://localhost:9200`. See `elastic-example.conf`. |
| `REDIS_URL` | Defaults to `redis://127.0.0.1:6379/0`. The web and worker processes share this setting. |
| `ALLOWED_HOSTS` | Additional comma-separated hostnames, without schemes or ports. By default only `localhost`, `127.0.0.1` and `[::1]` are accepted. This checks the Host header. Authentication is still required at the network boundary. |
| `RACK_MULTIPART_PARSER_BYTESIZE_LIMIT` | Positive byte limit for the complete multipart request, including form overhead. Defaults to 16 MiB (16777216 bytes). |
| `RESQUE_WEB_PASSWORD` | When nonblank, enables the dashboard for the username `admin`. Supply a strong secret through the environment. |

### Compatibility limits

The web stack uses Sinatra 4, Rack 3 and Resque 3. The web tests can also run
with `BUNDLE_WITHOUT=legacy`. Keep the legacy group installed for the full
application.

Tire 0.6.2 still targets an old Elasticsearch API and depends on rest-client
1.x. That client restricts mime-types to versions below 3. The project uses
mime-types 2.5 because the later 2.x releases use argument names reserved
by Ruby 3. The original librex dependency is pinned because its latest
release is a placeholder. It emits warnings when loaded on Ruby 3.4.
A modern Elasticsearch cluster is **not** a drop-in upgrade for this mapping.
The dependency update does not migrate existing data or change the legacy
cryptographic routines.

## Maintenance

Dependabot checks Bundler dependencies weekly. Routine minor and patch
updates are grouped. Review changes to the legacy stack separately. Run the
tests and audit after updating the lockfile, and keep the checksums in Git.

## Credits

The original interface drew on Twitter Bootstrap, Jasny Bootstrap and
[sinatra-bootstrap](https://github.com/pokle/sinatra-bootstrap).
The project also credits [this MySQL example](https://gist.github.com/1290541)
and [Rubén Laguna’s Sublime Text and RVM notes](http://rubenlaguna.com/wp/2012/12/07/sublime-text-2-rvm-rspec-take-2/).
