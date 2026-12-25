# Rails integration

`enrichkit-rails` is a Railtie, not an Engine. It adds `config.enrichkit`, an install generator,
a lazily built client and optional logger, cache and notification wiring. It does not require
ActiveRecord, create tables, add routes or controllers, or register model callbacks. It never
calls a provider during boot or on model validation/save.

## Install

```ruby
# Gemfile
gem "enrichkit-rails"
gem "enrichkit-dadata"
```

```sh
bin/rails generate enrichkit:install
```

## Configuration

`config/initializers/enrichkit.rb`:

```ruby
Rails.application.configure do
  config.enrichkit.provider = lambda do
    require "enrichkit/dadata"

    EnrichKit::Providers::Dadata.new(
      api_key: EnrichKit::Rails.secret(env: "DADATA_API_KEY", credentials: %i[dadata api_key]),
      secret_key: EnrichKit::Rails.secret(env: "DADATA_SECRET_KEY", credentials: %i[dadata secret_key], required: false)
    )
  end

  config.enrichkit.log = true
  config.enrichkit.cache = {operations: %w[banks.find companies.find], expires_in: 12.hours}
  config.enrichkit.instrument = true
  config.enrichkit.include_raw = false
end
```

| Option | Default | Effect |
|--------|---------|--------|
| `provider` | `nil` | provider object, or a callable returning one; called on first use |
| `log` | `false` | one metadata-only line per call to `Rails.logger` |
| `cache` | `nil` | `{operations:, expires_in:, store:}`; `store` defaults to `Rails.cache` |
| `instrument` | `true` | publish `request.enrichkit` via `ActiveSupport::Notifications` |
| `include_raw` | `false` | keep raw provider responses in results |

`EnrichKit::Rails.secret(env:, credentials:, required: true)` returns the environment variable if
set, otherwise the value from `Rails.application.credentials.dig(*credentials)`. It only reads;
it never writes credentials. Missing required secrets raise `EnrichKit::ConfigurationError`
naming the variable, never a value.

## Getting a client

```ruby
EnrichKit::Rails.client          # default client, built once per process on first use
EnrichKit::Rails.build_client    # a new client from the same configuration
EnrichKit::Rails.build_client(provider: tenant_provider)  # another tenant's credentials
```

The default client is reset on code reload (`to_prepare`).

## Notifications

```ruby
ActiveSupport::Notifications.subscribe("request.enrichkit") do |event|
  Rails.logger.info(
    "enrichkit #{event.payload[:provider]} #{event.payload[:operation]} " \
    "#{event.duration.round(1)}ms cached=#{event.payload[:cached]}"
  )
end
```

Payload keys: `provider`, `operation`, `country`, `cached`, `result_count`, plus `exception` and
`exception_object` (added by ActiveSupport) on failure. Inputs and results are never included.

## Caching

Caching is off by default. When enabled, only the listed operations are cached. Keys are SHA-256
digests (no inputs in keys), values are full results: they can contain personal data such as names,
phone numbers or addresses. Cache only what your privacy policy allows, in a store with suitable
access control and retention. Results requested with `include_raw` are never cached.

## Service object

```ruby
class CompanyLookup
  def initialize(client: EnrichKit::Rails.client)
    @client = client
  end

  def call(inn)
    @client.companies.find(inn, country: "RU").value.first
  rescue EnrichKit::ValidationError
    nil
  end
end
```

## ActiveJob

Run paid or slow calls in the background, and decide on retries yourself. Do not blindly retry
billable requests: a timeout may happen after the provider processed and charged the request.

```ruby
class NormalizeAddressJob < ApplicationJob
  queue_as :default

  # HTTP 429 means the request was rejected, not processed, so retrying cannot bill twice:
  retry_on EnrichKit::RateLimitError, wait: :polynomially_longer, attempts: 3
  # Do not retry configuration or access problems:
  discard_on EnrichKit::ConfigurationError, EnrichKit::AuthenticationError, EnrichKit::AccessDeniedError

  def perform(customer_id)
    customer = Customer.find(customer_id)
    address = EnrichKit::Rails.client.addresses.normalize(customer.raw_address).value
    return if address.nil?

    customer.update!(postal_code: address.postal_code, normalized_address: address.value,
      address_quality: address.quality["qc"])
  end
end
```

## Validations

EnrichKit 0.1 ships no ActiveModel validators. Remote calls on every `valid?` or `save` are slow,
can be billed and fail with the network; call EnrichKit explicitly from a service or job and store
the outcome. See [roadmap.md](roadmap.md).
