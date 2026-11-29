# frozen_string_literal: true

require "pathname"

module IERS
  class Configuration
    DEFAULT_CACHE_DIR = Pathname("~/.cache/iers").expand_path
    DEFAULT_SOURCES = {
      finals: "https://datacenter.iers.org/data/latestVersion/finals.all.iau2000.txt",
      leap_seconds: "https://hpiers.obspm.fr/iers/bul/bulc/Leap_Second.dat",
      c04: "https://hpiers.obspm.fr/iers/eop/eopc04/eopc04.1962-now"
    }.freeze
    DEFAULT_DOWNLOAD_TIMEOUT = 30
    DEFAULT_INTERPOLATION = :lagrange
    DEFAULT_LAGRANGE_ORDER = 4
    INTERPOLATION_METHODS = %i[lagrange linear].freeze
    DEFAULT_EOP_SOURCE = :c04
    EOP_SOURCES = %i[c04 finals].freeze

    # @return [Pathname]
    attr_reader :cache_dir
    # @return [Hash{Symbol => String}]
    attr_reader :sources
    # @return [Integer]
    attr_reader :download_timeout
    # @return [Pathname, nil]
    attr_reader :finals_path
    # @return [Pathname, nil]
    attr_reader :leap_second_path
    # @return [Pathname, nil]
    attr_reader :c04_path
    # @return [Symbol] +:c04+ to use the C04 series wherever it reaches,
    #   or +:finals+ to use finals2000A only
    attr_reader :eop_source
    # @return [Symbol] +:lagrange+ or +:linear+
    attr_reader :interpolation
    # @return [Integer]
    attr_reader :lagrange_order

    def initialize
      @cache_dir = DEFAULT_CACHE_DIR
      @sources = DEFAULT_SOURCES.dup
      @download_timeout = DEFAULT_DOWNLOAD_TIMEOUT
      @finals_path = nil
      @leap_second_path = nil
      @c04_path = nil
      @eop_source = DEFAULT_EOP_SOURCE
      @interpolation = DEFAULT_INTERPOLATION
      @lagrange_order = DEFAULT_LAGRANGE_ORDER
    end

    def cache_dir=(value)
      @cache_dir = Pathname(value)
      invalidate
    end

    def sources=(value)
      unless value.is_a?(Hash)
        raise ConfigurationError, "sources must be a Hash"
      end

      @sources = value
    end

    def download_timeout=(value)
      unless value.is_a?(Numeric) && value > 0
        raise ConfigurationError, "download_timeout must be positive"
      end

      @download_timeout = value
    end

    def finals_path=(value)
      @finals_path = value && Pathname(value)
      invalidate(:finals)
    end

    def leap_second_path=(value)
      @leap_second_path = value && Pathname(value)
      invalidate(:leap_seconds)
    end

    def c04_path=(value)
      @c04_path = value && Pathname(value)
      invalidate(:c04)
    end

    def eop_source=(value)
      unless EOP_SOURCES.include?(value)
        raise ConfigurationError,
          "eop_source must be one of: #{EOP_SOURCES.join(", ")}"
      end

      @eop_source = value
    end

    def interpolation=(value)
      unless INTERPOLATION_METHODS.include?(value)
        raise ConfigurationError,
          "interpolation must be one of: #{INTERPOLATION_METHODS.join(", ")}"
      end

      @interpolation = value
    end

    def lagrange_order=(value)
      unless value.is_a?(Integer) && value > 0 && value.even?
        raise ConfigurationError,
          "lagrange_order must be a positive even integer"
      end

      @lagrange_order = value
    end

    private

    # Settings staged on a detached Configuration govern nothing, so they must
    # not reach into the parse the gem is actually serving.
    def invalidate(*sources)
      return unless IERS.active_configuration?(self)

      Data.clear_loaded!(*sources)
    end
  end
end
