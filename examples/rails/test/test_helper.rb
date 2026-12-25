# frozen_string_literal: true

ENV["RAILS_ENV"] = "test"
ENV["DADATA_API_KEY"] = "test-api-key"
ENV["DADATA_SECRET_KEY"] = "test-secret-key"

require_relative "../config/environment"
require "rails/test_help"
require "webmock/minitest"

WebMock.disable_net_connect!
