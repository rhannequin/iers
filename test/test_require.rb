# frozen_string_literal: true

require "test_helper"
require "open3"
require "rbconfig"

class TestRequire < Minitest::Test
  def test_loads_without_bundler_or_rubygems
    lib = File.expand_path("../lib", __dir__)

    _output, error, status = Open3.capture3(
      {"RUBYOPT" => nil},
      RbConfig.ruby, "--disable-gems", "-I", lib, "-e", 'require "iers"'
    )

    assert_predicate status, :success?, error
  end
end
