# frozen_string_literal: true

require "pathname"
require "tmpdir"
require_relative "finals_file"

module Accuracy
  module Finals
    LEAP_SECONDS = Pathname(__dir__).join("..", "data", "Leap_Second.dat")
      .expand_path
    SETTINGS = %i[
      cache_dir sources download_timeout finals_path leap_second_path c04_path
      eop_source interpolation lagrange_order
    ].freeze

    module_function

    # @param rows [Array<Array(Float, Float, Float, Float)>] MJD, x ("), y ("),
    #   UT1-UTC (s)
    # @param lagrange_order [Integer, nil]
    # @yield with the gem reading +rows+ as its finals data, and the caller's
    #   configuration restored afterwards
    # @return [Object] the block's value
    def with(rows, lagrange_order: nil)
      saved = SETTINGS.to_h { |name| [name, IERS.configuration.public_send(name)] }

      Dir.mktmpdir do |dir|
        path = File.join(dir, "finals.dat")
        FinalsFile.write(path, rows)
        IERS.configure do |config|
          config.eop_source = :finals
          config.finals_path = path
          config.leap_second_path = LEAP_SECONDS
          config.lagrange_order = lagrange_order if lagrange_order
        end
        yield
      ensure
        IERS.configure do |config|
          saved.each { |name, value| config.public_send(:"#{name}=", value) }
        end
      end
    end
  end
end
