# frozen_string_literal: true

require "test_helper"
require_relative "../../accuracy/all"

class TestAccuracyQuantity < Minitest::Test
  def test_statistics_of_the_differences
    quantity = build_quantity([3.0, -4.0, 0.0])

    assert_equal 3, quantity.count
    assert_in_delta 4.0, quantity.max
    assert_in_delta Math.sqrt(25.0 / 3), quantity.rms
    assert_in_delta 4.0, quantity.p99
  end

  def test_within_tolerance_needs_both_the_max_and_the_rms
    assert_predicate build_quantity([1.0, -1.0], max: 1.0, rms: 1.0),
      :within_tolerance?
    refute_predicate build_quantity([2.0], max: 1.0, rms: 5.0),
      :within_tolerance?
    refute_predicate build_quantity([1.0, 1.0], max: 5.0, rms: 0.5),
      :within_tolerance?
  end

  def test_no_differences_is_not_within_tolerance
    quantity = build_quantity([])

    assert_nil quantity.max
    assert_nil quantity.rms
    assert_nil quantity.p99
    refute_predicate quantity, :within_tolerance?
  end

  private

  def build_quantity(differences, max: 10.0, rms: 10.0)
    Accuracy::Quantity.new(
      name: :era,
      unit: "µas",
      differences: differences,
      max_tolerance: max,
      rms_tolerance: rms
    )
  end
end
