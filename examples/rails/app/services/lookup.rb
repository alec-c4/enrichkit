# frozen_string_literal: true

# Runs one EnrichKit operation chosen in the form. A plain service object:
# controllers, jobs and consoles call it the same way.
class Lookup
  Operation = Data.define(:label, :paid, :action)

  def self.operation(label, paid: false, &action) = Operation.new(label:, paid:, action:)

  # Each action receives the client, the input text and the options the
  # operation accepts. Billed operations need explicit confirmation.
  OPERATIONS = {
    "addresses.suggest" => operation("Address suggestions") { |c, q, o| c.addresses.suggest(q, **o.slice(:country, :limit)) },
    "addresses.normalize" => operation("Address standardization", paid: true) { |c, q, o| c.addresses.normalize(q, **o.slice(:country)) },
    "addresses.geocode" => operation("Geocoding", paid: true) { |c, q, o| c.addresses.geocode(q, **o.slice(:country)) },
    "addresses.reverse_geocode" => operation("Reverse geocoding (latitude, longitude)") do |c, q, o|
      latitude, longitude = q.split(",", 2).map { |part| Float(part.strip) }
      c.addresses.reverse_geocode(latitude:, longitude:, **o.slice(:country, :limit))
    end,
    "addresses.find" => operation("Address by FIAS/KLADR ID or cadastral number") { |c, q, o| c.addresses.find(q, **o.slice(:country)) },
    "addresses.locate_ip" => operation("City by IP address") { |c, q, _| c.addresses.locate_ip(q) },
    "companies.find" => operation("Company by INN/OGRN (UNP in BY, BIN in KZ)") { |c, q, o| c.companies.find(q, **o.slice(:country)) },
    "companies.suggest" => operation("Company suggestions") { |c, q, o| c.companies.suggest(q, **o.slice(:country, :limit)) },
    "banks.find" => operation("Bank by BIC, SWIFT or INN") { |c, q, o| c.banks.find(q, **o.slice(:country)) },
    "banks.suggest" => operation("Bank suggestions") { |c, q, o| c.banks.suggest(q, **o.slice(:country, :limit)) },
    "names.suggest" => operation("Name suggestions") { |c, q, o| c.names.suggest(q, **o.slice(:country, :limit)) },
    "names.normalize" => operation("Name standardization", paid: true) { |c, q, o| c.names.normalize(q, **o.slice(:country)) },
    "phones.normalize" => operation("Phone standardization", paid: true) { |c, q, o| c.phones.normalize(q, **o.slice(:country)) },
    "emails.suggest" => operation("Email suggestions") { |c, q, o| c.emails.suggest(q, **o.slice(:limit)) },
    "emails.normalize" => operation("Email standardization", paid: true) { |c, q, _| c.emails.normalize(q) },
    "dadata.balance" => operation("DaData balance (needs the secret key)") { |c, _, _| {"balance" => c.provider.balance} }
  }.freeze

  class NotConfirmed < StandardError; end

  def initialize(client: EnrichKit::Rails.client)
    @client = client
  end

  def call(operation:, query:, country: nil, limit: nil, paid: false)
    definition = OPERATIONS.fetch(operation) { raise EnrichKit::ValidationError, "unknown operation" }
    raise NotConfirmed, "#{definition.label} is billed by DaData per request: confirm it first" if definition.paid && !paid

    options = {country: country.presence, limit: limit.presence&.then { Integer(_1) }}.compact
    plain(definition.action.call(@client, query.to_s, options))
  end

  private

  # Results and value objects as JSON-ready Hashes and Arrays.
  def plain(object)
    case object
    when EnrichKit::Result then {"value" => plain(object.value), "metadata" => plain(object.metadata.to_h.except(:raw))}
    when Data then plain(object.to_h)
    when Hash then object.to_h { |key, value| [key.to_s, plain(value)] }
    when Array then object.map { plain(_1) }
    when Symbol then object.to_s
    else object
    end
  end
end
