# enrichkit-rails

Optional Rails integration for [EnrichKit](https://github.com/alec-c4/enrichkit): a lightweight
Railtie (not an Engine). Provider-neutral; no models, tables, routes, controllers or callbacks.

## Installation

```ruby
gem "enrichkit-rails"
gem "enrichkit-dadata" # or another provider
```

```sh
bin/rails generate enrichkit:install
```

The generator writes `config/initializers/enrichkit.rb`. It contains no secrets: keys are read
from environment variables first, then Rails credentials, with `EnrichKit::Rails.secret`.

## Configuration

```ruby
Rails.application.configure do
  config.enrichkit.provider = lambda do
    require "enrichkit/dadata"
    EnrichKit::Providers::Dadata.new(
      api_key: EnrichKit::Rails.secret(env: "DADATA_API_KEY", credentials: %i[dadata api_key])
    )
  end
  config.enrichkit.log = true                                              # default: false
  config.enrichkit.cache = {operations: %w[banks.find], expires_in: 12.hours} # default: nil
  config.enrichkit.instrument = true                                       # default: true
end
```

## Usage

```ruby
EnrichKit::Rails.client.banks.find("044525225")
EnrichKit::Rails.build_client(provider: tenant_provider) # independent client, same options
```

The client is built on first use; booting the application never calls a provider.

`request.enrichkit` notifications carry `provider`, `operation`, `country`, `cached` and
`result_count` — never inputs or results.

See [docs/rails.md](https://github.com/alec-c4/enrichkit/blob/master/docs/rails.md) for service
object and ActiveJob examples.

## License

MIT. See LICENSE.txt.
