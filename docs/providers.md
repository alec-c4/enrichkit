# Writing a provider

Providers are separate gems named `enrichkit-<name>` that depend on `enrichkit` only.

## 1. Generate the package

```sh
bin/new-provider melissa
```

This renders `templates/provider/` into `gems/enrichkit-melissa/`:

```
gems/enrichkit-melissa/
├── enrichkit-melissa.gemspec
├── lib/enrichkit/melissa.rb               # require "enrichkit/melissa"
├── lib/enrichkit/melissa/version.rb
├── lib/enrichkit/providers/melissa.rb     # EnrichKit::Providers::Melissa
├── spec/spec_helper.rb
├── spec/enrichkit/providers/melissa_spec.rb  # shared contract specs
├── README.md
├── LICENSE.txt
└── .rspec
```

The generator refuses to overwrite an existing directory, does not edit the Gemfile and never
builds or publishes anything. Names must match `/\A[a-z][a-z0-9_]*\z/`.

## 2. Add it to the development bundle

```ruby
# root Gemfile
gem "enrichkit-melissa", path: "gems/enrichkit-melissa", require: false
```

```sh
bundle install
cd gems/enrichkit-melissa && bundle exec rspec
```

`bundle exec rake spec` picks up every `gems/*/spec` automatically.

## 3. Declare capabilities

```ruby
CAPABILITIES = EnrichKit::Capabilities.new(
  "addresses.normalize" => %w[US CA],  # documented coverage
  "emails.normalize" => :any,          # not jurisdiction-specific
  "phones.normalize" => :unknown       # coverage not documented
)
```

Only declare operations you implement. Capabilities reject unknown operations and malformed
country codes when the class loads.

## 4. Implement an operation test-first

1. Write a spec that stubs the provider's HTTP endpoint with WebMock using a small, synthetic fixture,
   calls the operation through `EnrichKit::Client`, and asserts the request (path, headers, body)
   and the mapped value object. Run it and see it fail.
2. Dispatch the operation in `call`:

   ```ruby
   def call(request)
     ensure_supported!(request)
     case request.operation
     when "addresses.normalize" then normalize_address(request)
     end
   end
   ```

3. Map the response into core value objects and return a `Result`:

   ```ruby
   EnrichKit::Result.new(
     value: EnrichKit::Address.new(value: data["formatted"], country_code: data["country"],
       identifiers: {"provider_id" => data["id"]}, quality: data.slice("verification_code"), details: data),
     metadata: EnrichKit::Metadata.new(provider: id, operation: request.operation,
       country: request.country, raw: request.include_raw ? payload : nil)
   )
   ```

   Request params use the provider-neutral names (`query`, `text`, `id`, `phone`, `email`,
   `latitude`, `longitude`, `radius`, `limit`, `ip`). `request.options` holds provider-specific
   fields passed by the caller.

## 5. Map responses and errors

- Copy quality or verification codes verbatim into `quality`. Do not invent scores.
- Keep jurisdiction-specific identifiers under their own names in `identifiers`.
- Keep the provider item in `details`.
- Validate the response shape; raise `InvalidResponseError` if it does not match the documentation.
- Map HTTP statuses according to the provider's documentation: 401 `AuthenticationError`,
  403 `AccessDeniedError` (do not assume bad credentials), 429 `RateLimitError`,
  400/413 `ValidationError`, 5xx `ProviderError`, network failures `TransportError`/`TimeoutError`.
- Build error messages from safe values only. Raise with `cause: nil` so library exceptions that
  may contain URLs, headers or bodies are not attached.
- Do not retry billable requests.

## 6. Credentials

Accept credentials as constructor arguments, never from global state. Validate them, keep them in
instance variables, and override `inspect`/`to_s` so they never appear. Do not put them in
connection default headers; add them per request.

## 7. Provider-specific methods

Add public methods to the provider class for functionality that has no neutral operation. Return
the provider's parsed JSON or a core value object, validate inputs, and document them in the
package README. Do not add entries to `EnrichKit::Operations` for one provider.

## 8. Build the gem

```sh
cd gems/enrichkit-melissa
gem build enrichkit-melissa.gemspec
```

or `bundle exec rake build` from the root to build every package into `pkg/`.
`bundle exec rake verify:install` installs the built packages into an isolated bundle.

## Reference implementation and fake provider

- `gems/enrichkit-dadata` is a complete provider.
- `gems/enrichkit/spec/support/fake_provider.rb` satisfies the contract without any HTTP or DaData code.

## Providers outside this repository

A provider does not have to live in this monorepo. Any gem that depends on `enrichkit`,
implements the contract and passes `it_behaves_like "an EnrichKit provider"` works with
`EnrichKit::Client` and `enrichkit-rails`. Copy `templates/provider/` (or run
`bin/new-provider` in a checkout and move the result) as a starting point.

## Checklist

- [ ] `bin/new-provider <name>` output added to the root `Gemfile`; `bundle exec rake spec` is green.
- [ ] Every declared capability has an operation spec: request path, headers, body, mapped value, empty result.
- [ ] Country coverage comes from the provider's documentation (`:unknown` if it says nothing).
- [ ] HTTP errors mapped per the provider's documentation, each status covered by a spec.
- [ ] No retries of billable requests; timeouts raise `TimeoutError`.
- [ ] Credentials never appear in `inspect`, error messages, logs or fixtures (spec it).
- [ ] Fixtures are synthetic; WebMock blocks the network.
- [ ] Package README lists coverage, limits and unofficial status if applicable.
- [ ] `CHANGELOG.md` updated; `bundle exec rubocop`, `bundle exec rake build` and `bundle exec rake verify:install` pass.
