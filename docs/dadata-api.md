# DaData API coverage

`enrichkit-dadata` is an **unofficial** adapter. This matrix lists what it implements and what it
deliberately leaves out. It was compiled in December 2026 from:

- the API index <https://dadata.ru/api/> and the per-method pages it links to;
- the OpenAPI specifications <https://dadata.ru/files/openapi/suggestions.yml>,
  [`cleaner.yml`](https://dadata.ru/files/openapi/cleaner.yml) and
  [`profile.yml`](https://dadata.ru/files/openapi/profile.yml);
- <https://dadata.ru/api/extract/> and <https://dadata.ru/api/find-brand/>.

A compact snapshot of the OpenAPI specifications (paths, methods, request fields) lives in
`gems/enrichkit-dadata/spec/fixtures/openapi.json`; contract specs check both directions: every
endpoint the adapter calls is declared there, and every declared operation is implemented.
Refresh it with `bundle exec rake dadata:openapi`. Brand and document endpoints are not in the
OpenAPI files and are tested against the HTML documentation.

## Authentication

| Header | Sent to |
|--------|---------|
| `Authorization: Token <api_key>` | every endpoint |
| `X-Secret: <secret_key>` | cleaner (`clean/*`, `clean`), profile `balance` and `stat/daily`, `findByEmail/company`, `findById/brand`, document recognition |

`version` (profile) and all other suggestion endpoints use the API key only. Calling an endpoint
that needs the secret key without one raises `ConfigurationError` before any request.

## Hosts

| Family | Base URL |
|--------|----------|
| Suggestions, find by ID, geolocation, IP location, affiliated, company by email | `https://suggestions.dadata.ru/suggestions/api/4_1/rs/` |
| Standardization | `https://cleaner.dadata.ru/api/v1/` |
| Profile | `https://dadata.ru/api/v2/` |
| Brand | `https://api.dadata.ru/` |
| Document recognition | `https://docs.dadata.ru/api/v1/` |

## Coverage matrix

Status: **implemented** = available and tested; **generic** = available through a generic
dictionary method; **deferred** = not implemented, reason given.

### Suggestions and lookups (API key)

| API | Endpoint | Status | EnrichKit | Notes |
|-----|----------|--------|-----------|-------|
| Address suggestions | `POST suggest/address` | implemented | `addresses.suggest`, `suggest(:address)` | Foreign cities with reduced fields via `country:` / `locations` |
| Company suggestions (RU) | `POST suggest/party` | implemented | `companies.suggest` | |
| Company suggestions (BY, KZ) | `POST suggest/party_by`, `suggest/party_kz` | implemented | `companies.suggest(country: "BY"/"KZ")` | |
| Bank suggestions | `POST suggest/bank` | implemented | `banks.suggest` | |
| Name suggestions | `POST suggest/fio` | implemented | `names.suggest` | |
| Email suggestions | `POST suggest/email` | implemented | `emails.suggest` | |
| FIAS suggestions | `POST suggest/fias` | generic | `suggest(:fias)` | |
| Other dictionaries | `POST suggest/{name}` | generic | `suggest(name)` | country, currency, postal_unit, fms_unit, fns_unit, fts_unit, court, metro, car_brand, mktu, okved2, okpd2, oktmo, okpdtr_profession, okpdtr_position, medical_position, private dictionaries |
| Address by ID (FIAS, KLADR, cadastral number) | `POST findById/address` | implemented | `addresses.find` | |
| Company by INN/OGRN | `POST findById/party` | implemented | `companies.find` | `kpp:` through `options:` or `find_by_id` |
| Company by UNP / BIN | `POST findById/party_by`, `findById/party_kz` | implemented | `companies.find(country:)` | |
| Bank by BIC, SWIFT, INN, reg. number | `POST findById/bank` | implemented | `banks.find` | |
| Other find-by-ID dictionaries | `POST findById/{name}` | generic | `find_by_id(name)` | fias, delivery (CDEK/Boxberry/DPD city IDs), postal_unit, country, forwarder (Maximum plan) |
| Reverse geocoding | `POST geolocate/address` | implemented | `addresses.reverse_geocode` | count ≤ 20, radius ≤ 1000 m (documented) |
| Nearest postal unit | `POST geolocate/postal_unit` | generic | `geolocate(:postal_unit, ...)` | |
| City by IP | `POST iplocate/address` | implemented | `addresses.locate_ip`, `iplocate` | Russia only; DaData also documents a GET form, the adapter uses POST per OpenAPI |
| Affiliated companies | `POST findAffiliated/party` | implemented | `find_affiliated` | "Maximum" plan only |
| Company by email | `POST findByEmail/company` | implemented | `find_company_by_email` | API key **and secret key**; paid per request |

### Standardization (API key + secret key, billed per record)

| API | Endpoint | Status | EnrichKit | Notes |
|-----|----------|--------|-----------|-------|
| Address | `POST clean/address` | implemented | `addresses.normalize`, `addresses.geocode`, `clean(:address)` | Russia only; also cadastral numbers (`house_cadnum`, `flat_cadnum`) |
| Name | `POST clean/name` | implemented | `names.normalize`, `clean(:name)` | |
| Phone | `POST clean/phone` | implemented | `phones.normalize`, `clean(:phone)` | Foreign numbers get `qc = 7` |
| Email | `POST clean/email` | implemented | `emails.normalize`, `clean(:email)` | |
| Passport (MVD invalid-passport registry) | `POST clean/passport` | implemented | `clean(:passport)` | |
| Birthdate | `POST clean/birthdate` | implemented | `clean(:birthdate)` | |
| Vehicle | `POST clean/vehicle` | implemented | `clean(:vehicle)` | |
| `AS_IS`, `SIMPLE_PARTY_NAME` as standalone types | `POST clean/{type}` | deferred | — | Listed in the OpenAPI enum but not documented as standalone methods; usable inside `clean_record` |
| Composite record | `POST clean` | implemented | `clean_record` | **One record per request.** Max per record: 1 NAME, 3 ADDRESS, 3 PHONE, 3 EMAIL, 1 BIRTHDATE, 1 PASSPORT, 1 VEHICLE (checked locally) |

Each cleaner request carries exactly one value; DaData documents that only one record is allowed.
There is no bulk API in this adapter.

### Profile

| API | Endpoint | Status | EnrichKit | Auth |
|-----|----------|--------|-----------|------|
| Balance | `GET profile/balance` | implemented | `balance` | key + secret |
| Daily usage | `GET stat/daily` | implemented | `daily_stats` | key + secret |
| Dictionary versions | `GET version` | implemented | `versions` | key |

### Paid API families (not part of the yearly subscription)

| API | Endpoint | Status | EnrichKit | Notes |
|-----|----------|--------|-----------|-------|
| Brand by INN | `POST https://api.dadata.ru/findById/brand` | implemented | `find_brand(inn)` | key + secret; 7 ₽ per request; returns DaData JSON (`logo_url` contains your API key, see security notes) |
| Universal document recognition | `POST https://docs.dadata.ru/api/v1/extract` (multipart: `file`, `schema`) | implemented | `extract(io, schema:)` | key + secret; PDF/JPG/PNG ≤ 20 MB; 10 requests/min; 3 ₽ per page |
| Document-specific recognition | `POST .../extract/{type}` (multipart: `file`) | implemented | `extract_document(type, io)` | types: passport, international_passport, vehicle_registration, driver_license, birth_certificate, passport_by, passport_kz, passport_uz, passport_tm, passport_kg, passport_tj, passport_am, passport_az |

Document results map to `EnrichKit::DocumentExtraction`: `fields` holds `data`, `field_metadata`
holds DaData's per-field `metadata` (including its own `confidence`), unchanged.

### Not implemented

| Item | Reason |
|------|--------|
| Company logos (`https://cdn.dadata.ru/logo/{domain}?token=...`) | Not a JSON API: an image URL with the API key in the query string, meant for browsers. Building such URLs would put credentials into HTML and logs; left to applications that accept that trade-off |
| Self-employed status by INN, INN by passport | Linked from DaData's API page as snippets for the Federal Tax Service's own API, not DaData endpoints |
| Duplicate search ("Поиск дублей"), masking ("Маскировщик"), MCP server | No public HTTP API documentation among the sources above |
| On-premise ("коробочная версия") base URLs | Base URLs are fixed to DaData's HTTPS hosts in 0.1 |

## Limits

| Family | Documented limit |
|--------|------------------|
| Suggestions and find by ID | 30 requests/s per IP, 60 new connections/min per IP, query ≤ 300 characters (checked locally), `locations` ≤ 10 conditions, daily quota per plan (10,000/day free) |
| Standardization | 20 requests/s per IP, 60 new connections/min per IP, one record per request; not callable from browser JavaScript |
| Document recognition | 10 requests/min per IP, files ≤ 20 MB (checked locally) |

The adapter does not throttle. Exceeding a limit raises `RateLimitError` (HTTP 429).

## HTTP error mapping

| Status | Error | Documented meaning |
|--------|-------|--------------------|
| 400 | `ValidationError` | malformed request |
| 401 | `AuthenticationError` | missing or unknown key |
| 403 (suggestions) | `AccessDeniedError` | unknown API key, unconfirmed email or exhausted daily limit |
| 403 (cleaner) | `AccessDeniedError` | unconfirmed email or insufficient balance |
| 403 (documents) | `AccessDeniedError` | unknown keys or insufficient limits/balance |
| 413 | `ValidationError` | query too long / too many conditions / file too large |
| 429 | `RateLimitError` | too many requests or new connections |
| 3xx | `InvalidResponseError` | redirects are never followed |
| 5xx | `ProviderError` (`temporary?`) | service error (documents: 502) |
