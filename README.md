# EnrichKit

EnrichKit is a Ruby toolkit for data validation, normalization, suggestions and enrichment.
It gives Rails applications, plain Ruby services, background jobs, CLIs and MCP servers one
explicit API for data quality providers, starting with [DaData.ru](https://dadata.ru).

> **The DaData integration is unofficial.** `enrichkit-dadata` is not affiliated with,
> endorsed by or supported by DaData (ООО «Дейта Кью»). It covers the API families listed in
> [docs/dadata-api.md](docs/dadata-api.md), not the whole DaData API.

## Packages

| Gem | Purpose | Depends on |
|-----|---------|------------|
| [`enrichkit`](gems/enrichkit) | Provider-neutral core: client, operations, value objects, errors, provider contract | nothing |
| [`enrichkit-dadata`](gems/enrichkit-dadata) | Unofficial DaData provider | `enrichkit`, `faraday` 2 |
| [`enrichkit-rails`](gems/enrichkit-rails) | Optional Railtie, generator, Rails logger/cache/notifications | `enrichkit`, `railties`, `activesupport` |

The core never depends on a provider or on Rails, and the Rails gem works with any provider.

## Installation

```ruby
# Gemfile
gem "enrichkit-dadata"   # pulls in enrichkit
gem "enrichkit-rails"    # optional, for Rails applications
```

Ruby 3.3 or newer. Rails integration is tested with Rails 7.2, 8.0 and 8.1.

## Quick start

```ruby
require "enrichkit/dadata"

client = EnrichKit::Client.new(
  provider: EnrichKit::Providers::Dadata.new(
    api_key: ENV.fetch("DADATA_API_KEY"),
    secret_key: ENV["DADATA_SECRET_KEY"] # only for standardization, profile, brand and documents
  )
)

result = client.addresses.suggest("Москва, Тверская", limit: 5)
result.value.each { |suggestion| puts suggestion.value }

address = client.addresses.normalize("мск сухонска 11/-89").value
address.postal_code  # => "127642"
address.quality      # => {"qc" => 0, "qc_geo" => 0, ...} DaData's own codes, verbatim
```

## Business operations

Every call returns an `EnrichKit::Result` with `value`, `values`, `empty?` and `metadata`
(provider, operation, country and, if requested, the raw response).

```ruby
client.addresses.suggest("Москва, Тверская")                       # => [Suggestion(Address)]
client.addresses.normalize("мск тверская 15")                       # => Address or nil
client.addresses.geocode("мск сухонская 11")                        # => Address with latitude/longitude
client.addresses.reverse_geocode(latitude: 55.75, longitude: 37.61) # => [Address]
client.addresses.find("77:02:0004008:4143")                         # => [Address]
client.addresses.locate_ip("46.226.227.20")                         # => Address or nil
client.companies.find("7707083893", country: "RU")                  # => [Company]
client.companies.find("190000001", country: "BY")                   # Belarus registry (UNP)
client.companies.suggest("Сбербанк")                                # => [Suggestion(Company)]
client.banks.find("044525225")                                      # => [Bank]
client.banks.suggest("сбер")                                        # => [Suggestion(Bank)]
client.names.suggest("Викт")                                        # => [Suggestion(PersonName)]
client.names.normalize("Иванов Иван")                               # => PersonName or nil
client.phones.normalize("+7 916 123 45 67")                         # => PhoneNumber or nil
client.emails.suggest("anton@")                                     # => [Suggestion(EmailAddress)]
client.emails.normalize("serega@yandex/ru")                         # => EmailAddress or nil
```

Phones and emails use `normalize`, not `validate`: providers correct and standardize the input
and report their own verification codes in `quality`. EnrichKit does not turn those codes into
a yes/no answer or a universal score.

Countries are explicit ISO 3166-1 alpha-2 codes. If the provider's documented coverage excludes
a country, the call raises `EnrichKit::UnsupportedOperationError` before any request:

```ruby
client.supports?("companies.find", country: "KZ") # => true
client.addresses.normalize("Unter den Linden 1", country: "DE")
# => EnrichKit::UnsupportedOperationError: dadata does not support addresses.normalize for DE
```

## DaData-specific API

Functionality without a provider-neutral equivalent lives on the provider object:

```ruby
dadata = client.provider
dadata.suggest(:fms_unit, "772-053")                 # any documented dictionary
dadata.find_by_id(:party, "7707083893", kpp: "540602001")
dadata.geolocate(:postal_unit, lat: 55.878, lon: 37.653, radius_meters: 1000)
dadata.find_affiliated("7736207543", scope: ["FOUNDERS"])
dadata.find_company_by_email("info@example.com")
dadata.clean(:passport, "4509 235857")
dadata.clean_record(structure: %w[NAME PHONE], record: ["Иванов Иван", "8 916 000 00 00"])
dadata.balance
dadata.daily_stats
dadata.versions
dadata.find_brand("560404424247")
dadata.extract_document(:passport, File.open("scan.pdf", "rb"))
```

See [gems/enrichkit-dadata/README.md](gems/enrichkit-dadata/README.md).

## Errors

All errors inherit from `EnrichKit::Error` and carry only safe context
(`provider`, `operation`, `status`, `code`) and a `temporary?` hint:

| Error | Meaning |
|-------|---------|
| `ConfigurationError` | missing or invalid configuration, e.g. no secret key |
| `ValidationError` | input rejected locally or by the provider (HTTP 400/413) |
| `UnsupportedOperationError` | operation or country not supported by the provider |
| `AuthenticationError` | credentials missing or not recognized (HTTP 401) |
| `AccessDeniedError` | refused: unconfirmed account, balance, daily limit... (HTTP 403) |
| `RateLimitError` | too many requests (HTTP 429), `retry_after` when known |
| `ProviderError` | other provider failures; `temporary?` for 5xx |
| `InvalidResponseError` | malformed or undocumented response |
| `TransportError` / `TimeoutError` | network failure; the request may still have been billed |

An empty result (`result.empty?`) is a success, not an error. EnrichKit never retries requests.

## Multiple clients and tenants

Clients and providers are immutable and thread-safe. Build one per credential set:

```ruby
clients = tenants.to_h do |tenant|
  provider = EnrichKit::Providers::Dadata.new(api_key: tenant.dadata_api_key)
  [tenant.id, EnrichKit::Client.new(provider:)]
end
```

There is no global configuration and no default client in the core.

## Rails

```sh
bin/rails generate enrichkit:install
```

```ruby
EnrichKit::Rails.client.companies.find("7707083893", country: "RU")
```

See [docs/rails.md](docs/rails.md).

## Try it

[`examples/`](examples) has a command-line script and a minimal Rails app that read
your DaData keys from `examples/.env`.

## Documentation

- [Architecture](docs/architecture.md)
- [Writing a provider](docs/providers.md)
- [DaData API coverage](docs/dadata-api.md)
- [Rails integration](docs/rails.md)
- [Security and privacy](docs/security.md)
- [Roadmap](docs/roadmap.md)
- [Changelog](CHANGELOG.md) and [contributing](CONTRIBUTING.md)

## Development

```sh
bin/setup                    # bundle install + appraisal install
bundle exec rake spec        # every package's specs and the tooling specs
bundle exec rubocop          # lint (Standard + rubocop-rspec + rubocop-performance)
bundle exec rake build       # build all gems into pkg/
bundle exec rake verify:install  # install the built gems into an isolated bundle
```

Tests never touch the network. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT. See [LICENSE.txt](LICENSE.txt).
