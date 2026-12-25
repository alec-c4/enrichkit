# frozen_string_literal: true

Rails.application.routes.draw do
  root "lookups#new"
  post "lookup", to: "lookups#create", as: :lookup
end
