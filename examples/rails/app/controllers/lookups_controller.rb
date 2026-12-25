# frozen_string_literal: true

class LookupsController < ApplicationController
  def new
    @form = {}
  end

  def create
    @form = params.expect(lookup: %i[operation query country limit paid]).to_h.symbolize_keys
    @result = Lookup.new.call(
      operation: @form[:operation].to_s, query: @form[:query], country: @form[:country], limit: @form[:limit],
      paid: @form[:paid] == "1"
    )
    render :new
  rescue Lookup::NotConfirmed, EnrichKit::Error, ArgumentError => e
    # EnrichKit messages never contain keys, inputs or response bodies.
    @error = e.is_a?(EnrichKit::Error) ? "#{e.class}: #{e.message}" : e.message
    render :new, status: :unprocessable_content
  end
end
