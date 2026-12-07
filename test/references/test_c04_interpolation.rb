# frozen_string_literal: true

require "test_helper"
require_relative "../support/reference_comparison"

class TestC04Interpolation < Minitest::Test
  include ReferenceComparison

  COMPARISON = Accuracy::C04Interpolation.new
  FIXTURE = COMPARISON.fixture

  def test_the_fixture_lists_cases_and_their_daily_values
    refute_empty FIXTURE["cases"]
    assert_operator FIXTURE["c04_0h"].size, :>=, FIXTURE["cases"].size * 4
  end

  def test_linear_interpolation_against_c04_at_noon
    assert_check_within(COMPARISON.check(:linear))
  end

  def test_lagrange_order_4_interpolation_against_c04_at_noon
    assert_check_within(COMPARISON.check(:lagrange_4))
  end

  def test_lagrange_order_6_interpolation_against_c04_at_noon
    assert_check_within(COMPARISON.check(:lagrange_6))
  end

  def test_lagrange_order_8_interpolation_against_c04_at_noon
    assert_check_within(COMPARISON.check(:lagrange_8))
  end

  def test_the_default_lagrange_beats_linear_on_ut1
    linear = summarize(COMPARISON.differences(:linear, nil)[:ut1_utc])
    lagrange = summarize(COMPARISON.differences(:lagrange, 4)[:ut1_utc])

    assert_operator lagrange[:rms], :<, linear[:rms] / 2
  end

  def test_the_noons_around_leap_seconds_stay_within_the_ut1_tolerance
    leap_cases = FIXTURE["cases"].select do |mjd, *|
      ReferenceComparison::LEAP_SECOND_MJDS.any? { |l| (mjd - l).abs < 1 }
    end

    refute_empty leap_cases

    with_finals(FIXTURE["c04_0h"]) do
      leap_cases.each do |mjd, _x, _y, ut1_utc|
        actual = IERS::UT1.at(mjd: mjd).ut1_utc

        assert_in_delta ut1_utc, actual, 60e-6, "UT1-UTC at MJD #{mjd}"
      end
    end
  end
end
