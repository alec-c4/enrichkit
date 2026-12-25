# frozen_string_literal: true

require "test_helper"

class LookupsTest < ActionDispatch::IntegrationTest
  SUGGESTIONS = "https://suggestions.dadata.ru/suggestions/api/4_1/rs/"
  CLEANER = "https://cleaner.dadata.ru/api/v1/"

  setup { EnrichKit::Rails.reset_client! }

  def stub_dadata(url, response, body: nil)
    stub = stub_request(:post, url)
    stub = stub.with(body:) if body
    stub.to_return(status: 200, body: JSON.generate(response), headers: {"Content-Type" => "application/json"})
  end

  test "shows a labelled lookup form" do
    get root_path

    assert_response :success
    %w[operation query country limit paid].each do |field|
      assert_select "label[for=lookup_#{field}]"
      assert_select "#lookup_#{field}"
    end
    assert_select "select#lookup_operation option[value='companies.find']"
  end

  test "runs a free operation and shows the result" do
    stub = stub_dadata("#{SUGGESTIONS}findById/party",
      {"suggestions" => [{"value" => "ПАО СБЕРБАНК", "unrestricted_value" => "ПАО СБЕРБАНК", "data" => {"inn" => "7707083893"}}]},
      body: {query: "7707083893"})

    post lookup_path, params: {lookup: {operation: "companies.find", query: "7707083893", country: "RU"}}

    assert_response :success
    assert_requested stub
    assert_select "pre", /ПАО СБЕРБАНК/
  end

  test "passes country and limit" do
    stub = stub_dadata("#{SUGGESTIONS}suggest/party_by", {"suggestions" => []}, body: {query: "минск", count: 3})

    post lookup_path, params: {lookup: {operation: "companies.suggest", query: "минск", country: "BY", limit: "3"}}

    assert_response :success
    assert_requested stub
  end

  test "refuses a billed operation until it is confirmed" do
    post lookup_path, params: {lookup: {operation: "phones.normalize", query: "+7 916 000 00 00"}}

    assert_response :unprocessable_content
    assert_select "[role=alert]", /billed/
    assert_not_requested :any, /dadata/
  end

  test "runs a confirmed billed operation" do
    stub = stub_dadata("#{CLEANER}clean/phone", [{"source" => "+7 916 000 00 00", "phone" => "+7 916 000-00-00"}])

    post lookup_path, params: {lookup: {operation: "phones.normalize", query: "+7 916 000 00 00", paid: "1"}}

    assert_response :success
    assert_requested stub
    assert_select "pre", /\+7 916 000-00-00/
  end

  test "shows provider errors without credentials" do
    stub_request(:post, "#{SUGGESTIONS}suggest/bank").to_return(status: 403, body: "{}")

    post lookup_path, params: {lookup: {operation: "banks.suggest", query: "сбер"}}

    assert_response :unprocessable_content
    assert_select "[role=alert]", /AccessDeniedError/
    assert_not_includes response.body, "test-api-key"
  end

  test "rejects an unknown operation and blank input" do
    post lookup_path, params: {lookup: {operation: "addresses.teleport", query: "x"}}
    assert_response :unprocessable_content

    post lookup_path, params: {lookup: {operation: "banks.suggest", query: " "}}
    assert_response :unprocessable_content
    assert_select "[role=alert]", /query/
  end
end
