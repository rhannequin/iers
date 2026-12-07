# frozen_string_literal: true

require "test_helper"
require_relative "../../accuracy/all"

class TestAccuracyComparisons < Minitest::Test
  def test_each_comparison_describes_the_checks_it_runs
    Accuracy::Run::COMPARISONS.each do |comparison|
      checks = comparison.new.checks

      assert_equal comparison.descriptions.keys, checks.map(&:name)
      assert_equal comparison.descriptions.values, checks.map(&:description)
      assert_equal checks,
        comparison.descriptions.keys.map { |name| comparison.new.check_for(name) }
    end
  end
end
