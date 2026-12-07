# frozen_string_literal: true

require "test_helper"
require_relative "../support/reference_comparison"

class TestCdtEra < Minitest::Test
  include ReferenceComparison

  COMPARISON = Accuracy::CdtEra.new

  def test_the_fixture_lists_every_day_of_the_year
    assert_equal 368, COMPARISON.fixture["cases"].size
  end

  def test_earth_rotation_angle_matches_the_connaissance_des_temps
    assert_check_within(COMPARISON.check)
  end
end
