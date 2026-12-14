# frozen_string_literal: true

require "test_helper"
require_relative "../support/reference_comparison"

class TestInterpF < Minitest::Test
  include ReferenceComparison

  COMPARISON = Accuracy::InterpF.new

  def test_the_fixture_lists_cases
    refute_empty COMPARISON.fixture["cases"]
  end

  def test_the_default_interpolation_matches_lagint
    assert_check_within(COMPARISON.lagint)
  end

  def test_leaving_out_the_sub_daily_corrections_costs_under_a_milliarcsecond
    assert_check_within(COMPARISON.sub_daily)
  end
end
