# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).
The `enrichkit`, `enrichkit-dadata` and `enrichkit-rails` gems are versioned together.

## [Unreleased]

### Added

- `enrichkit` 0.1.0: `EnrichKit::Client` with `addresses`, `companies`, `banks`, `names`, `phones` and `emails` business operations; input validation; explicit ISO 3166-1 country context; immutable value objects (`Address`, `Company`, `Bank`, `PersonName`, `PhoneNumber`, `EmailAddress`, `DocumentExtraction`, `Suggestion`), `Result` and `Metadata`; `Capabilities` and the `EnrichKit::Provider` contract with shared RSpec examples; error taxonomy with `temporary?`; opt-in operation-allowlist cache; metadata-only logging and instrumentation hooks.
- `enrichkit-dadata` 0.1.0 (unofficial): all business operations on DaData suggestions, find-by-ID, geolocation, IP location and standardization endpoints, with RU/BY/KZ company registries; DaData-specific methods for generic dictionaries, affiliated companies, company by email, single-value and composite-record standardization, profile balance, daily stats and versions, brand by INN and document recognition (universal and 13 document types); per-endpoint authentication, documented 403 semantics, no automatic retries, credential and payload redaction; contract specs against DaData's OpenAPI specifications.
- `enrichkit-rails` 0.1.0: Railtie with `config.enrichkit`, `bin/rails generate enrichkit:install`, `EnrichKit::Rails.client`/`build_client`/`secret`, opt-in `Rails.logger` and `Rails.cache` integration and `request.enrichkit` notifications.
- Provider scaffold (`templates/provider/`, `bin/new-provider`), documentation, CI for Ruby 3.3–4.0 and Rails 7.2–8.1.
- Example command-line script and minimal Rails app in `examples/`, reading DaData keys from `examples/.env`.
