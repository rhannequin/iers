# frozen_string_literal: true

module Accuracy
  class CdtEra
    NAME = "cdt_era"
    RAD_TO_ARCSEC = 648_000.0 / Math::PI
    TURN = 1_296_000.0

    DESCRIPTION = "Earth Rotation Angle at 0h UT1 for every day of 2026 " \
      "against the Connaissance des temps"

    # @return [Hash{String => String}] the description of each check, by name
    def self.descriptions
      {NAME => DESCRIPTION}
    end

    attr_reader :fixture

    def initialize(fixture: Fixture.load(NAME))
      @fixture = fixture
    end

    # @return [Array<Check>]
    def checks
      [check]
    end

    # @param name [String] a key of {.descriptions}
    # @return [Check]
    def check_for(name)
      raise KeyError, "unknown check: #{name}" unless name == NAME

      check
    end

    # @return [Check]
    def check
      Check.new(
        name: NAME,
        description: DESCRIPTION,
        fixture: NAME,
        source: fixture.fetch("source"),
        configuration: {},
        quantities: [
          Quantity.new(
            name: :era,
            unit: "µas",
            differences: differences,
            max_tolerance: 15,
            rms_tolerance: 8
          )
        ]
      )
    end

    private

    def differences
      first, last = fixture["cases"].values_at(0, -1).map { |c| c["mjd"] }
      rows = (first - 5).step(last + 5).map { |mjd| [mjd, 0.0, 0.0, 0.0] }

      Finals.with(rows) do
        fixture["cases"].map do |reference|
          degrees, minutes, seconds = reference["era"]
          expected = degrees * 3600 + minutes * 60 + seconds
          actual =
            IERS::EarthRotationAngle.at(mjd: reference["mjd"]) * RAD_TO_ARCSEC

          ((actual - expected + TURN / 2) % TURN - TURN / 2) * 1e6
        end
      end
    end
  end
end
