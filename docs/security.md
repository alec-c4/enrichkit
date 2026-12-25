# Security and privacy

EnrichKit processes personal data (names, phone numbers, emails, addresses, passports, document
scans) and credentials. This page lists what the library does by default and what remains the
application's responsibility. It does not claim compliance with any law, including 152-FZ or GDPR.

## Credentials

- Credentials are constructor arguments of a provider instance. There is no global or class-level
  credential state, so multiple tenants can run in one process.
- Providers override `inspect`/`to_s`; keys are added to HTTP requests per call and are not stored
  in connection default headers.
- Keys containing whitespace or control characters are rejected (header injection).
- The Rails generator writes no secrets. `EnrichKit::Rails.secret` reads ENV or Rails credentials
  and never modifies credentials.
- DaData's secret key enables billable endpoints; DaData documents that standardization must not
  be called from browser JavaScript. Keep it server-side.
- DaData's brand response includes a `logo_url` containing your API key. Do not forward it to
  browsers unless you accept exposing that key.

## Network

- Fixed HTTPS base URLs; no user-supplied URLs are ever requested.
- TLS certificate verification is always on (`ssl: {verify: true}`).
- Redirects are not followed, so credentials cannot be forwarded to another host.
- Dictionary and document type names are validated (`/\A[a-z][a-z0-9_]*\z/` or a fixed list)
  before they become part of a path.
- Timeouts are configurable; document uploads have their own timeout.
- Document uploads accept IO objects only (never file paths) and are capped at 20 MB before upload.

## Retries

EnrichKit never retries. Standardization, company-by-email, brand and document recognition are
billed per request, and a timeout may occur after the provider processed and charged the request.
`EnrichKit::Error#temporary?` tells your own retry policy which failures may succeed later.

## Errors and logs

- Error messages and `inspect` contain only the provider id, operation, HTTP status and a fixed
  description. They never contain keys, request bodies, inputs or response bodies.
- Provider and Faraday exceptions are not attached as `cause`, because they can contain URLs,
  headers or payloads.
- `Request#inspect` and `Metadata#inspect` filter params, options and raw responses.
- The client logger (off by default) writes provider, operation, outcome, error class and duration only.
- `request.enrichkit` notifications carry metadata only.

Value objects (`Address`, `PersonName`, ...) intentionally show their data when inspected: they
are your data. Do not log them unless your policy allows it.

## Caching and raw responses

- No caching unless you pass an `EnrichKit::Cache` (or `config.enrichkit.cache`) with an explicit
  list of operations.
- Cache keys are SHA-256 digests of the inputs; cached values are full results and may contain
  personal data. Choose the store, encryption, access control and expiry accordingly.
- Raw provider responses are dropped unless `include_raw: true`; such results are never cached.

## Data residency and processing

Calling a provider sends the input to that provider. DaData processes data on its own
infrastructure under its own terms. Before sending personal data, check your legal basis, your
contract with the provider, cross-border transfer rules and retention requirements. EnrichKit does
not store, transmit elsewhere or analyze data on its own.

## Tests and fixtures

Specs use WebMock with network access disabled, synthetic credentials and synthetic fixtures.
Never commit real keys, recordings of real API traffic or real personal data.

## Reporting a vulnerability

Please report security issues privately via GitHub security advisories on the repository rather
than in public issues.
