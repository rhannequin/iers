# frozen_string_literal: true

require "json"
require "pathname"

module Accuracy
  module Fixture
    DIRECTORY = Pathname(__dir__).join("..", "test", "fixtures", "references")
      .expand_path

    module_function

    # @param name [String] fixture name, without extension
    # @return [Hash]
    def load(name)
      JSON.parse(path(name).read).freeze
    end

    # @param name [String] fixture name, without extension
    # @return [Pathname]
    def path(name)
      DIRECTORY.join("#{name}.json")
    end
  end
end
