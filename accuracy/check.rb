# frozen_string_literal: true

module Accuracy
  Check = Data.define(
    :name, :description, :fixture, :source, :configuration, :quantities
  ) do
    def within_tolerance?
      quantities.all?(&:within_tolerance?)
    end
  end
end
