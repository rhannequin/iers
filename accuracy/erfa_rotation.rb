# frozen_string_literal: true

module Accuracy
  class ErfaRotation
    NAME = "erfa_rotation"
    RAD_TO_UAS = 648_000.0e6 / Math::PI
    CONSTANT_DAYS = (-5..5)

    DESCRIPTION = "Earth Rotation Angle, GMST, the polar motion matrix and " \
      "the terrestrial rotation matrix against ERFA's era00, gmst06, pom00 " \
      "and c2tcio, given the same UT1 and pole"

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
      differences = {
        era: [], gmst: [], polar_motion_matrix: [], terrestrial_rotation: []
      }

      each_case do |reference|
        mjd = reference["mjd"]
        differences[:era] << angle_difference(
          IERS::EarthRotationAngle.at(mjd: mjd), reference["era00"]
        )
        differences[:gmst] << angle_difference(
          IERS::GMST.at(mjd: mjd), reference["gmst06"]
        )
        differences[:polar_motion_matrix] << matrix_difference(
          IERS::PolarMotion.rotation_matrix_at(mjd: mjd), reference["pom00"]
        )
        differences[:terrestrial_rotation] << matrix_difference(
          IERS::TerrestrialRotation.at(mjd: mjd), reference["c2tcio"]
        )
      end

      Check.new(
        name: NAME,
        description: DESCRIPTION,
        fixture: NAME,
        source: fixture.fetch("source"),
        configuration: {},
        quantities: [
          quantity(:era, differences, 10, 4),
          quantity(:gmst, differences, 10, 4),
          quantity(:polar_motion_matrix, differences, 1e-4, 1e-4),
          quantity(:terrestrial_rotation, differences, 10, 4)
        ]
      )
    end

    # Yields each case with the gem reading the case's own UT1-UTC and pole.
    #
    # @yieldparam reference [Hash]
    # @return [void]
    def each_case(&block)
      rows = fixture["cases"].flat_map do |reference|
        day = reference["mjd"].floor
        CONSTANT_DAYS.map do |offset|
          [day + offset, reference["x"], reference["y"], reference["ut1_utc"]]
        end
      end

      Finals.with(rows) { fixture["cases"].each(&block) }
    end

    private

    def quantity(name, differences, max, rms)
      Quantity.new(
        name: name,
        unit: "µas",
        differences: differences.fetch(name),
        max_tolerance: max,
        rms_tolerance: rms
      )
    end

    def angle_difference(actual, expected)
      ((actual - expected + Math::PI) % (2 * Math::PI) - Math::PI) * RAD_TO_UAS
    end

    def matrix_difference(actual, expected)
      actual.flatten.zip(expected.flatten).map { |a, e| (a - e).abs }.max *
        RAD_TO_UAS
    end
  end
end
