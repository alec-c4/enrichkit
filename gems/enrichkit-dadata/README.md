# enrichkit-dadata

An **unofficial** [EnrichKit](https://github.com/alec-c4/enrichkit) provider for the
[DaData.ru](https://dadata.ru/api/) API. Not affiliated with or endorsed by DaData.

Coverage is listed in [docs/dadata-api.md](https://github.com/alec-c4/enrichkit/blob/master/docs/dadata-api.md);
anything not listed there is not implemented.

## Installation

```ruby
gem "enrichkit-dadata"
```

## Configuration

```ruby
require "enrichkit/dadata"

provider = EnrichKit::Providers::Dadata.new(
  api_key: ENV.fetch("DADATA_API_KEY"),
  secret_key: ENV["DADATA_SECRET_KEY"],
  timeout: 10,            # seconds, JSON endpoints
  open_timeout: 5,        # seconds
  document_timeout: 600,  # seconds, document recognition uploads
  adapter: :net_http      # any Faraday adapter, e.g. [:net_http_persistent] if you add that gem
)
client = EnrichKit::Client.new(provider:)
```

| Key | Needed for |
|-----|------------|
| `api_key` | every request |
| `secret_key` | standardization (`clean/*`), profile balance and stats, company by email, brand, document recognition |

A call that needs the secret key raises `EnrichKit::ConfigurationError` before any request if it is missing.
Base URLs are fixed HTTPS hosts; redirects are never followed and certificates are always verified.

## Business operations

| EnrichKit operation | DaData endpoint | Countries |
|---------------------|-----------------|-----------|
| `addresses.suggest` | `suggest/address` | RU by default; other countries via `country:` (reduced field set) |
| `addresses.normalize`, `addresses.geocode` | `clean/address` | RU |
| `addresses.reverse_geocode` | `geolocate/address` | RU |
| `addresses.find` | `findById/address` | RU |
| `addresses.locate_ip` | `iplocate/address` | RU |
| `companies.find` | `findById/party`, `party_by`, `party_kz` | RU, BY, KZ |
| `companies.suggest` | `suggest/party`, `party_by`, `party_kz` | RU, BY, KZ |
| `banks.find`, `banks.suggest` | `findById/bank`, `suggest/bank` | RU |
| `names.suggest`, `names.normalize` | `suggest/fio`, `clean/name` | RU |
| `phones.normalize` | `clean/phone` | any |
| `emails.suggest`, `emails.normalize` | `suggest/email`, `clean/email` | any |

Pass DaData request fields through `options:`, e.g.
`client.addresses.suggest("samara", options: {language: "en"})`. Explicit options override the
fields EnrichKit derives (for example a `locations` filter overrides `country:`).

## DaData-specific methods

These return DaData's parsed JSON (deep-frozen, string keys), except document recognition,
which returns `EnrichKit::DocumentExtraction`.

```ruby
provider.suggest(:fms_unit, "772-053")                      # any dictionary: country, currency, okved2, court, metro...
provider.find_by_id(:delivery, "3100400100000")             # delivery, postal_unit, fias, forwarder...
provider.geolocate(:postal_unit, lat: 55.878, lon: 37.653, radius_meters: 1000)
provider.iplocate("46.226.227.20", language: "en")
provider.find_affiliated("7736207543", scope: ["FOUNDERS"])  # "Maximum" plan only
provider.find_company_by_email("info@example.com")          # paid per request
provider.clean(:passport, "4509 235857")                    # address phone passport name email birthdate vehicle
provider.clean_record(structure: %w[NAME ADDRESS PHONE], record: ["...", "...", "..."])
provider.balance                                            # => 9922.3
provider.daily_stats
provider.versions
provider.find_brand("560404424247")                         # paid per request
provider.extract(File.open("details.png", "rb"), schema: {"properties" => {"inn" => {"type" => "string"}}})
provider.extract_document(:driver_license, File.open("licence.jpg", "rb"))
```

`clean` and `clean_record` send exactly one record per request, as DaData requires.
Document recognition accepts PDF, JPG and PNG up to 20 MB, as an IO object (never a path).

## Errors and retries

- 401 → `AuthenticationError`; 403 → `AccessDeniedError` with the causes DaData documents for that endpoint
  (for suggestions this includes an unknown key and an exhausted daily limit);
  429 → `RateLimitError`; 400/413 → `ValidationError`; 5xx → `ProviderError` (`temporary?`).
- Malformed or unexpected responses → `InvalidResponseError`.
- Timeouts → `TimeoutError`; connection failures → `TransportError`.
- **No automatic retries.** Most endpoints are billed per request and a timeout may happen after
  DaData processed and charged it. Retry in your own code only where that is acceptable.

Error messages never include keys, inputs or response bodies.

## Limits

See [docs/dadata-api.md](https://github.com/alec-c4/enrichkit/blob/master/docs/dadata-api.md):
for example 30 requests/s for suggestions, 20 requests/s for standardization, 10 requests/min
for document recognition, 300 characters per query (checked locally).

## License

MIT. See LICENSE.txt. DaData is a trademark of its owner.
