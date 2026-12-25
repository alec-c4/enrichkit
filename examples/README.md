# Examples

Two small apps for trying EnrichKit with the unofficial DaData provider against
your own DaData account. They use the gems from this repository (`path:`).

**They make real requests.** Suggestions and lookups are free up to DaData's
daily limit; standardization, company by email, brand and document recognition
are billed per request, so both apps refuse those until you confirm.

## Keys

```sh
cp examples/.env.example examples/.env
# edit examples/.env: DADATA_API_KEY and, for billed/profile calls, DADATA_SECRET_KEY
```

`examples/.env` is ignored by Git. Variables already set in the environment take
precedence over the file. The keys are on <https://dadata.ru/profile/#info>.

## Script

```sh
cd examples/script
bundle install
bundle exec ruby enrich.rb                                   # list commands
bundle exec ruby enrich.rb addresses.suggest "москва тверская"
bundle exec ruby enrich.rb --country KZ --limit 3 companies.suggest "казмунайгаз"
bundle exec ruby enrich.rb addresses.reverse_geocode 55.878 37.653
bundle exec ruby enrich.rb dadata.find_by_id delivery 3100400100000
bundle exec ruby enrich.rb dadata.balance
bundle exec ruby enrich.rb --paid phones.normalize "+7 916 123 45 67"
bundle exec ruby enrich.rb --paid dadata.extract_document passport scan.pdf
```

Results are printed as JSON. Its specs live in `spec/tooling/example_script_spec.rb`
and run with `bundle exec rake spec`.

## Rails app

A minimal Rails 8.1 app (ActionController and ActionView only, no database) set up
like a real one: `config/initializers/enrichkit.rb` was produced by
`bin/rails generate enrichkit:install`, and `app/services/lookup.rb` is a service
object around `EnrichKit::Rails.client`.

```sh
cd examples/rails
bundle install
bin/rails server        # http://localhost:3000
bin/rails test          # WebMock, never touches the network or examples/.env
```

Pick an operation, enter the input (for reverse geocoding: `55.878, 37.653`) and
run it. Each request is logged to the console as one metadata-only `enrichkit` line.
