# enrichkit

The provider-neutral core of [EnrichKit](https://github.com/alec-c4/enrichkit): a client for
data validation, normalization, suggestion and enrichment operations, immutable value objects,
an error taxonomy and a small provider contract. It has no runtime dependencies and does not
know about any particular provider or framework.

Install a provider package such as `enrichkit-dadata` to make requests.

## Usage

```ruby
require "enrichkit"

client = EnrichKit::Client.new(provider: my_provider)
result = client.companies.find("7707083893", country: "RU")
result.value       # => [EnrichKit::Company, ...]
result.empty?      # => false
result.metadata    # => provider, operation, country, raw (only when requested)
```

### Client options

| Option | Default | Meaning |
|--------|---------|---------|
| `provider:` | required | an object implementing the provider contract |
| `logger:` | `nil` | receives one line per call: provider, operation, outcome, duration. Never inputs or results |
| `cache:` | `nil` | an `EnrichKit::Cache`; nothing is cached without it |
| `instrumenter:` | `nil` | responds to `instrument(name, payload) { }`, e.g. `ActiveSupport::Notifications` |
| `include_raw:` | `false` | keep the provider's parsed response in `result.metadata.raw` |

### Operations

| Group | Methods |
|-------|---------|
| `client.addresses` | `suggest`, `normalize`, `geocode`, `reverse_geocode`, `find`, `locate_ip` |
| `client.companies` | `find`, `suggest` |
| `client.banks` | `find`, `suggest` |
| `client.names` | `suggest`, `normalize` |
| `client.phones` | `normalize` |
| `client.emails` | `suggest`, `normalize` |

Each accepts `country:` (ISO 3166-1 alpha-2, where relevant) and `options:` (a Hash passed to
the provider verbatim). Inputs are validated before the provider is called.

### Value objects

`Address`, `Company`, `Bank`, `PersonName`, `PhoneNumber`, `EmailAddress`, `DocumentExtraction`
and `Suggestion` are deep-frozen `Data` objects. They expose common fields plus:

- `identifiers` — jurisdiction-specific codes keyed by their own names (`inn`, `ogrn`, `unp`, `bin`, `bic`, `fias_id`...);
- `quality` — the provider's own quality codes, verbatim; EnrichKit never invents a score;
- `details` — the provider's complete item, including fields EnrichKit does not map.

### Caching

```ruby
cache = EnrichKit::Cache.new(store: my_store, operations: %w[banks.find], expires_in: 3600)
EnrichKit::Client.new(provider:, cache:)
```

Only the listed operations are cached. Keys are SHA-256 digests, so inputs do not appear in them,
but cached values are full results. Results with raw responses are never cached.

### Provider contract

A provider responds to `id`, `capabilities`, `supports?(operation, country:)` and `call(request)`.
Include `EnrichKit::Provider` for `supports?` and `ensure_supported!`, and use the shared specs:

```ruby
require "enrichkit/testing/provider_contract"

RSpec.describe MyProvider do
  it_behaves_like "an EnrichKit provider" do
    let(:provider) { MyProvider.new(api_key: "test-key") }
    let(:secrets) { ["test-key"] }
  end
end
```

See [docs/providers.md](https://github.com/alec-c4/enrichkit/blob/master/docs/providers.md).

## License

MIT. See LICENSE.txt.
