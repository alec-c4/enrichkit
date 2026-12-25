# frozen_string_literal: true

# A provider that satisfies the EnrichKit contract without any network or
# DaData dependency. It records requests and answers from a block.
class FakeProvider
  include EnrichKit::Provider

  DEFAULT_CAPABILITIES = EnrichKit::Operations::ALL.to_h { |operation| [operation, :unknown] }.merge(
    "addresses.normalize" => ["RU"],
    "emails.normalize" => :any
  ).freeze

  attr_reader :id, :capabilities, :requests

  def initialize(id: :fake, capabilities: DEFAULT_CAPABILITIES, api_key: "fake-key", &responder)
    @id = id
    @capabilities = EnrichKit::Capabilities.new(capabilities)
    @api_key = api_key
    @responder = responder || ->(request) { request.operation.end_with?("normalize", "geocode", "locate_ip") ? nil : [] }
    @requests = Queue.new
  end

  def call(request)
    ensure_supported!(request)
    @requests << request
    value = @responder.call(request)
    EnrichKit::Result.new(
      value:,
      metadata: EnrichKit::Metadata.new(provider: id, operation: request.operation, country: request.country,
        raw: (request.include_raw ? {"echo" => request.operation} : nil))
    )
  end

  def recorded
    list = []
    list << @requests.pop until @requests.empty?
    list
  end

  def inspect
    "#<FakeProvider id=#{id}>"
  end
end
