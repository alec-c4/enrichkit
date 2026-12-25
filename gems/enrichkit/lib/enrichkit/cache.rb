# frozen_string_literal: true

require "digest"
require "json"

module EnrichKit
  # Opt-in result caching for an explicit list of operations.
  #
  # +store+ is any object with +fetch(key, **options) { ... }+, such as an
  # ActiveSupport::Cache::Store. Keys are SHA-256 digests, so inputs never
  # appear in them, but cached values are full results: only list operations
  # whose results you are allowed to store, and pick a store accordingly.
  class Cache
    KEY_VERSION = "v1"

    attr_reader :operations

    def initialize(store:, operations:, expires_in: nil, namespace: "enrichkit")
      raise ConfigurationError, "Cache store must respond to #fetch" unless store.respond_to?(:fetch)

      list = Array(operations).map(&:to_s)
      raise ConfigurationError, "Cache needs an explicit list of operations" if list.empty?

      unknown = list.reject { |operation| Operations.known?(operation) }
      raise ConfigurationError, "Cache lists unknown operations: #{unknown.join(", ")}" if unknown.any?

      @store = store
      @operations = list.uniq.freeze
      @fetch_options = expires_in ? {expires_in:} : {}
      @namespace = namespace
      freeze
    end

    def cacheable?(request)
      !request.include_raw && operations.include?(request.operation)
    end

    # Yields on a miss. Returns [result, hit?].
    def lookup(provider_id, request)
      hit = true
      result = @store.fetch(key(provider_id, request), **@fetch_options) do
        hit = false
        yield
      end
      [result, hit]
    end

    def key(provider_id, request)
      digest = Digest::SHA256.hexdigest(JSON.generate([request.country, request.params, request.options]))
      [@namespace, KEY_VERSION, provider_id, request.operation, digest].join(":")
    end

    def inspect
      "#<#{self.class.name} operations=#{operations.inspect}>"
    end
  end
end
