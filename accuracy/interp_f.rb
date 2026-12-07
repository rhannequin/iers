# frozen_string_literal: true

module Accuracy
  class InterpF
    NAME = "interp_f"
    MICRO = 1e6

    LAGINT_TOLERANCES = {
      x: [1e-6, 1e-6], y: [1e-6, 1e-6], ut1_utc: [1e-6, 1e-6]
    }.freeze

    SUB_DAILY_TOLERANCES = {
      x: [900, 350], y: [750, 270], ut1_utc: [90, 30]
    }.freeze

    DESCRIPTIONS = {
      "#{NAME}_lagint" => "4-point Lagrange interpolation against LAGINT in " \
        "the IERS routine interp.f",
      "#{NAME}_sub_daily" => "4-point Lagrange interpolation against the " \
        "IERS routine interp.f with its ocean tide and libration terms, which " \
        "the gem leaves out"
    }.freeze

    # @return [Hash{String => String}] the description of each check, by name
    def self.descriptions
      DESCRIPTIONS
    end

    attr_reader :fixture

    def initialize(fixture: Fixture.load(NAME))
      @fixture = fixture
    end

    # @return [Array<Check>]
    def checks
      [lagint, sub_daily]
    end

    # @param name [String] a key of {.descriptions}
    # @return [Check]
    def check_for(name)
      case name
      when "#{NAME}_lagint" then lagint
      when "#{NAME}_sub_daily" then sub_daily
      else raise KeyError, "unknown check: #{name}"
      end
    end

    # @return [Check] the default interpolation against LAGINT, the 4-point
    #   Lagrange interpolation of interp.f
    def lagint
      check(
        "#{NAME}_lagint",
        LAGINT_TOLERANCES,
        differences { |reference| reference["lagint"] }
      )
    end

    # @return [Check] the default interpolation against interp.f with its
    #   ocean tide and libration terms, which the gem leaves out
    def sub_daily
      check(
        "#{NAME}_sub_daily",
        SUB_DAILY_TOLERANCES,
        differences do |reference|
          x, y, ut1_utc = reference["lagint"]
          ox, oy, out1 = reference["ocean_tides"]
          lx, ly = reference["libration"]
          [x + ox + lx, y + oy + ly, ut1_utc + out1]
        end
      )
    end

    private

    def check(name, tolerances, differences)
      Check.new(
        name: name,
        description: DESCRIPTIONS.fetch(name),
        fixture: NAME,
        source: fixture.fetch("source"),
        configuration: {interpolation: :lagrange, lagrange_order: 4},
        quantities: tolerances.map do |quantity, (max, rms)|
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

    def differences
      Finals.with(fixture["c04_0h"], lagrange_order: 4) do
        results = {x: [], y: [], ut1_utc: []}

        fixture["cases"].each do |reference|
          mjd = reference["mjd"]
          x, y, ut1_utc = yield reference
          pm = IERS::PolarMotion.at(mjd: mjd, interpolation: :lagrange)
          ut1 = IERS::UT1.at(mjd: mjd, interpolation: :lagrange)

          results[:x] << (pm.x - x) * MICRO
          results[:y] << (pm.y - y) * MICRO
          results[:ut1_utc] << (ut1.ut1_utc - ut1_utc) * MICRO
        end

        results
      end
    end
  end
end
