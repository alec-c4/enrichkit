# Architecture

EnrichKit 0.1 is an explicit single-provider SDK. A client talks to exactly one provider that
the application configured; there is no routing, fallback or provider selection.

## Packages and dependency direction

```
enrichkit-dadata ──► enrichkit ◄── enrichkit-rails
      │                                   │
      └── faraday 2                       └── railties, activesupport
```

- `enrichkit` (core) has no runtime dependencies. It must never require a provider, Faraday or Rails;
  `spec/tooling/packaging_spec.rb` and `gems/enrichkit/spec/enrichkit/isolation_spec.rb` enforce this.
- Providers depend on the core only. HTTP details, hosts, authentication and response formats stay
  inside the provider package.
- `enrichkit-rails` depends on the core and Rails components, never on a provider.

The monorepo has one root `Gemfile`, `Gemfile.lock` and `Rakefile`. Local development uses Bundler
path dependencies; published gemspecs use normal versioned dependencies (`enrichkit ~> 0.1.0`).

## Core building blocks

| Object | Role |
|--------|------|
| `EnrichKit::Client` | Validates input, checks capabilities, calls the provider; optional logger, cache and instrumenter |
| `EnrichKit::Resources::*` | `addresses`, `companies`, `banks`, `names`, `phones`, `emails`: one method per business operation |
| `EnrichKit::Operations::ALL` | The catalog of provider-neutral operation names, e.g. `"addresses.normalize"` |
| `EnrichKit::Request` | A validated call: operation, params, country, provider options, `include_raw` |
| `EnrichKit::Result` / `Metadata` | `value` plus provider, operation, country and optional raw response |
| Value objects | `Address`, `Company`, `Bank`, `PersonName`, `PhoneNumber`, `EmailAddress`, `DocumentExtraction`, `Suggestion` |
| `EnrichKit::Capabilities` | Declared operations and their country coverage |
| `EnrichKit::Provider` | Mixin implementing `supports?` and `ensure_supported!` |
| Errors | `EnrichKit::Error` and its subclasses |

### Call flow

```
client.companies.find("7707083893", country: "RU")
  └─ Resources::Companies#find          validates "id" (non-blank String)
      └─ Client#call                    builds Request, normalizes country
          ├─ provider.supports?          → UnsupportedOperationError if not
          ├─ instrumenter / logger       metadata only
          ├─ cache (opt-in)              per operation allowlist
          └─ provider.call(request)      → EnrichKit::Result
```

## Provider contract

A provider is any object responding to:

| Method | Contract |
|--------|----------|
| `id` | Stable Symbol, e.g. `:dadata` |
| `capabilities` | `EnrichKit::Capabilities` listing supported operations and coverage |
| `supports?(operation, country: nil)` | `true` unless the operation is undeclared or its coverage explicitly excludes the country |
| `call(request)` | Returns `EnrichKit::Result` or raises an `EnrichKit::Error`; raises `UnsupportedOperationError` for undeclared operations |

There is no base class. Including `EnrichKit::Provider` is optional and only adds `supports?` and
`ensure_supported!`. The shared RSpec examples in `enrichkit/testing/provider_contract` check the
contract for any provider.

### Coverage

Each capability lists the countries a provider documents (`%w[RU BY KZ]`), `:any` for operations that
are not tied to a jurisdiction (email syntax) or `:unknown` when the provider does not document it.
Unknown coverage never blocks an explicit call; explicit exclusion does.

### Results and errors

- `normalize`, `geocode` and `locate_ip` return one value or `nil`; `suggest`, `find` and
  `reverse_geocode` return an Array. `nil` and `[]` are successful empty results.
- Provider quality codes are copied into `quality` verbatim. EnrichKit never computes a confidence
  or maps different providers' codes onto one scale.
- Identifiers are jurisdiction-specific (`inn`, `ogrn`, `unp`, `bin`...). There is no "tax_id"
  field that pretends they are equivalent.
- The complete provider item stays in `details`, so nothing provider-specific is lost.

## Provider-specific functionality

Operations without a provider-neutral equivalent are ordinary public methods of the provider object
(`client.provider.find_brand(...)`, `client.provider.clean_record(...)`). They do not appear in the
operation catalog and do not change the core API.

## Concurrency and tenancy

Clients, providers, capabilities, requests and results are frozen. Credentials live only inside a
provider instance. Build one provider and one client per credential set and share them between
threads; the Rails integration memoizes one default client per process for convenience only.
