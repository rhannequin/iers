# frozen_string_literal: true

module Accuracy
  class C04Interpolation
    NAME = "c04_interpolation"
    MICRO = 1e6
    ITRF2020_POLE_FROM_MJD = 49_353.0

    METHODS = {
      linear: [:linear, nil],
      lagrange_4: [:lagrange, 4],
      lagrange_6: [:lagrange, 6],
      lagrange_8: [:lagrange, 8]
    }.freeze

    TOLERANCES = {
      linear: {ut1_utc: [50, 20], x: [200, 60], y: [200, 60]},
      lagrange_4: {ut1_utc: [60, 6], x: [120, 35], y: [120, 35]},
      lagrange_6: {ut1_utc: [100, 7], x: [100, 30], y: [100, 30]},
      lagrange_8: {ut1_utc: [120, 8], x: [100, 30], y: [100, 30]}
    }.freeze

    # @return [Hash{String => String}] the description of each check, by name
    def self.descriptions
      METHODS.to_h do |method, (interpolation, order)|
        [
          "#{NAME}_#{method}",
          "#{interpolation_name(interpolation, order)} of the C04 series " \
            "sampled at 0h UTC, against the same series sampled at 12h UTC"
        ]
      end
    end

    def self.interpolation_name(interpolation, order)
      if order
        "#{interpolation.capitalize} interpolation with #{order} points"
      else
        "#{interpolation.capitalize} interpolation"
      end
    end
    private_class_method :interpolation_name

    attr_reader :fixture

    def initialize(fixture: Fixture.load(NAME))
      @fixture = fixture
    end

    # @return [Array<Check>]
    def checks
      METHODS.keys.map { |method| check(method) }
    end

    # @param name [String] a key of {.descriptions}
    # @return [Check]
    def check_for(name)
      check(METHODS.keys.find { |method| "#{NAME}_#{method}" == name } ||
        raise(KeyError, "unknown check: #{name}"))
    end

    # @param method [Symbol] a key of {METHODS}
    # @return [Check]
    def check(method)
      interpolation, order = METHODS.fetch(method)
      differences = differences(interpolation, order)

      name = "#{NAME}_#{method}"

      Check.new(
        name: name,
        description: self.class.descriptions.fetch(name),
        fixture: NAME,
        source: fixture.fetch("source"),
        configuration: {interpolation: interpolation, lagrange_order: order},
        quantities: TOLERANCES.fetch(method).map do |quantity, (max, rms)|
          Quantity.new(
            name: quantity,
            unit: (quantity == :ut1_utc) ? "µs" : "µas",
            differences: differences.fetch(quantity),
            max_tolerance: max,
            rms_tolerance: rms
          )
        end
      )
    end

    # @param interpolation [Symbol]
    # @param order [Integer, nil]
    # @return [Hash{Symbol => Array<Float>}] differences in µs for UT1-UTC and
    #   µas for x and y, the pole from 1994 only
    def differences(interpolation, order)
      Finals.with(fixture["c04_0h"], lagrange_order: order) do
        results = {ut1_utc: [], x: [], y: []}

        fixture["cases"].each do |mjd, x, y, ut1_utc|
          ut1 = IERS::UT1.at(mjd: mjd, interpolation: interpolation)
          results[:ut1_utc] << (ut1.ut1_utc - ut1_utc) * MICRO
          next if mjd < ITRF2020_POLE_FROM_MJD

          pm = IERS::PolarMotion.at(mjd: mjd, interpolation: interpolation)
          results[:x] << (pm.x - x) * MICRO
          results[:y] << (pm.y - y) * MICRO
        end

        results
      end
    end
  end
end
