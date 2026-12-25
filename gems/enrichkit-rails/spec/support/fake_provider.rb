# frozen_string_literal: true

class RailsFakeProvider
  include EnrichKit::Provider

  attr_reader :calls

  def initialize
    @calls = Queue.new
  end

  def id = :fake

  def capabilities
    @capabilities ||= EnrichKit::Capabilities.new(EnrichKit::Operations::ALL.to_h { |operation| [operation, :unknown] })
  end

  def call(request)
    ensure_supported!(request)
    @calls << request.operation
    EnrichKit::Result.new(value: [request.params[:id]].compact,
      metadata: EnrichKit::Metadata.new(provider: id, operation: request.operation))
  end
end
