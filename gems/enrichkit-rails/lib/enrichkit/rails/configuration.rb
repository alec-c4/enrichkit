# frozen_string_literal: true

module EnrichKit
  module Rails
    # config.enrichkit
    #
    # * +provider+ - a provider object, or a callable returning one (built lazily).
    # * +log+ - write one metadata-only line per call to Rails.logger. Default: false.
    # * +cache+ - nil (default) or {operations: [...], expires_in: ..., store: ...};
    #   the store defaults to Rails.cache.
    # * +instrument+ - publish "request.enrichkit" notifications. Default: true.
    # * +include_raw+ - keep raw provider responses in results. Default: false.
    class Configuration
      attr_accessor :provider, :log, :cache, :instrument, :include_raw

      def initialize
        reset!
      end

      def reset!
        @provider = nil
        @log = false
        @cache = nil
        @instrument = true
        @include_raw = false
      end

      def resolve_provider
        raise ConfigurationError, "Set config.enrichkit.provider in config/initializers/enrichkit.rb" if provider.nil?

        (provider.respond_to?(:call) && !Provider.implemented_by?(provider)) ? provider.call : provider
      end

      def build_cache(default_store)
        return nil if cache.nil?

        options = cache.to_h
        EnrichKit::Cache.new(
          store: options.fetch(:store, default_store),
          operations: options.fetch(:operations, []),
          expires_in: options[:expires_in]
        )
      end
    end
  end
end
