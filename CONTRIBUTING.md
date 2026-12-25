# Contributing

Thanks for helping. EnrichKit aims to stay small, explicit and safe with personal data.

## Setup

```sh
bin/setup                  # bundle install + appraisal install
bundle exec rake spec      # all package and tooling specs (no network)
bundle exec rubocop        # Standard + rubocop-rspec + rubocop-performance
bundle exec rake build     # build gems into pkg/
```

Rails integration against a specific Rails version:

```sh
cd gems/enrichkit-rails
BUNDLE_GEMFILE=../../gemfiles/rails_7.2.gemfile bundle exec rspec
```

Example Rails app (WebMock, no network):

```sh
cd examples/rails && bundle install && bin/rails test
```

[lefthook](https://github.com/evilmartians/lefthook) runs RuboCop and the specs before commits
(`bundle exec lefthook install`).

## Repository layout

```
gems/enrichkit/          core (no runtime dependencies)
gems/enrichkit-dadata/   unofficial DaData provider
gems/enrichkit-rails/    Rails integration
templates/provider/      provider scaffold used by bin/new-provider
examples/                script and Rails app for manual checks with real keys
tasks/                   Rake helpers (OpenAPI snapshot, provider generator)
spec/tooling/            specs for the scaffold and packaging
docs/                    product documentation
```

## Guidelines

- Write the failing spec first. Specs are deterministic and offline: WebMock blocks the network.
- Use synthetic fixtures only. Never commit real keys, real personal data or recorded API traffic.
- Keep provider knowledge (hosts, endpoints, auth, response formats) inside the provider gem.
- Do not invent scores or confidence values; preserve provider codes verbatim.
- Error messages must never include credentials, inputs or response bodies.
- Do not add automatic retries for billable requests.
- Update `docs/dadata-api.md` when DaData coverage changes, and `CHANGELOG.md` for user-visible changes.
- Commits follow [Conventional Commits](https://www.conventionalcommits.org/).

Do not commit planning notes, assistant scratchpads or tool logs; only product documentation
belongs in the repository.

## New providers

See [docs/providers.md](docs/providers.md). Start with `bin/new-provider <name>`.

## Releases

All three gems share one version. Releasing requires the maintainer's approval; nothing in this
repository publishes gems automatically.
