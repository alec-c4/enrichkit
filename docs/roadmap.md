# Roadmap

EnrichKit 0.1 is a single-provider SDK. Nothing on this page is implemented; it records how the
current design leaves room for it.

## Near term

- More providers as separate gems, built with `bin/new-provider` (each needs its own coverage
  matrix and contract specs).
- Opt-in ActiveModel validators in `enrichkit-rails`, with explicit network-failure behavior
  (for example `on_error: :skip | :invalid | :raise`) and no implicit remote calls.
- Optional persistent HTTP connections for the DaData adapter (any Faraday adapter can already be
  passed with `adapter:`).
- Configurable base URLs for DaData on-premise installations, restricted to HTTPS.

## Future routing (design notes only)

Routing would choose a provider per call instead of per client. The pieces already in place:

1. **Capability metadata.** Every provider declares `EnrichKit::Capabilities`: supported operations
   and per-operation country coverage (`%w[RU BY]`, `:any`, `:unknown`). A router can filter
   candidates with `provider.supports?(operation, country:)` without calling them.
2. **Explicit country context.** Every operation already accepts `country:`. A router must not infer
   the country from free text; callers pass it, or the router is configured with a default.
3. **Provider policies.** A future `Policy` would hold application rules per operation: allowed
   providers in order, countries, data residency constraints, whether fallback is allowed for
   billable operations, and budgets. Policies are configuration, not heuristics.
4. **Router.** A `Router` would implement the provider contract itself (`id`, `capabilities`,
   `supports?`, `call`), so `EnrichKit::Client.new(provider: router)` keeps the business-operation
   API unchanged. Its capabilities would be the union of its providers'.

Constraints any routing design must keep:

- No fallback after a billable request timed out (it may have been processed and charged).
- Results keep the provider id of the provider that answered (`result.metadata.provider`).
- Quality codes are never normalized across providers.
- No AI classification or cost scoring without an explicit, documented policy.

Until there is a real second provider and a concrete use case, none of this is built.
