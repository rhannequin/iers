# frozen_string_literal: true

require "test_helper"
require_relative "../support/reference_comparison"

class TestErfaRotation < Minitest::Test
  include ReferenceComparison

  COMPARISON = Accuracy::ErfaRotation.new

  def test_the_fixture_lists_cases
    refute_empty COMPARISON.fixture["cases"]
  end

  def test_the_gem_reads_the_same_tai_utc_as_erfa
    COMPARISON.each_case do |reference|
      assert_equal reference["tai_utc"],
        IERS::LeapSecond.at(mjd: reference["mjd"]).to_f
    end
  end

  def test_the_gem_hands_each_case_its_own_ut1_utc_and_pole
    COMPARISON.each_case do |reference|
      mjd = reference["mjd"]
      pm = IERS::PolarMotion.at(mjd: mjd)

      assert_in_delta reference["ut1_utc"], IERS::UT1.at(mjd: mjd).ut1_utc, 1e-12
      assert_in_delta reference["x"], pm.x, 1e-12
      assert_in_delta reference["y"], pm.y, 1e-12
    end
  end

  def test_earth_rotation_angle_matches_era00
    assert_erfa_quantity_within(:era)
  end

  def test_gmst_matches_gmst06
    assert_erfa_quantity_within(:gmst)
  end

  def test_polar_motion_matrix_matches_pom00_including_s_prime
    assert_erfa_quantity_within(:polar_motion_matrix)
  end

  def test_terrestrial_rotation_matches_c2tcio
    assert_erfa_quantity_within(:terrestrial_rotation)
  end

  private

  def assert_erfa_quantity_within(name)
    check = COMPARISON.check
    quantity = check.quantities.find { |q| q.name == name }

    assert_quantity_within(check, quantity)
  end
end
