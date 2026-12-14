# frozen_string_literal: true

require_relative "../../accuracy/all"

module ReferenceComparison
  LEAP_SECOND_MJDS = IERS::Parsers::LeapSecond
    .parse(Accuracy::Finals::LEAP_SECONDS).entries.map(&:mjd).freeze

  module_function

  # @param rows [Array<Array(Float, Float, Float, Float)>] MJD, x ("), y ("),
  #   UT1-UTC (s)
  # @param lagrange_order [Integer, nil]
  # @return [Object] the block's value
  def with_finals(rows, lagrange_order: nil, &block)
    Accuracy::Finals.with(rows, lagrange_order: lagrange_order, &block)
  end

  # @param differences [Array<Float>]
  # @return [Hash{Symbol => Float}] largest absolute value and root mean square
  def summarize(differences)
    {
      max: differences.map(&:abs).max,
      rms: Math.sqrt(differences.sum { |d| d * d } / differences.size)
    }
  end

  # @param check [Accuracy::Check]
  # @return [void]
  def assert_check_within(check)
    check.quantities.each { |quantity| assert_quantity_within(check, quantity) }
  end

  # @param check [Accuracy::Check]
  # @param quantity [Accuracy::Quantity]
  # @return [void]
  def assert_quantity_within(check, quantity)
    label = "#{check.name} #{quantity.name}"

    refute_empty quantity.differences, "#{label}: no cases"

    report = format(
      "%s over %d cases: max %.6g %s, RMS %.6g %s",
      label, quantity.count,
      quantity.max, quantity.unit, quantity.rms, quantity.unit
    )

    assert_operator quantity.max, :<=, quantity.max_tolerance,
      "#{report} (max allowed #{quantity.max_tolerance})"
    assert_operator quantity.rms, :<=, quantity.rms_tolerance,
      "#{report} (RMS allowed #{quantity.rms_tolerance})"
  end
end
