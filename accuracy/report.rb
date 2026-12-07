# frozen_string_literal: true

require "fileutils"
require "json"
require "open3"
require "time"

module Accuracy
  class Report
    SCHEMA_VERSION = 1
    ROOT = File.expand_path("..", __dir__)
    PATH = File.join(ROOT, "tmp", "accuracy", "report.json")

    def initialize(generated_at: Time.now.utc)
      @generated_at = generated_at
      @checks = []
      @finished = false
    end

    # @param checks [Array<Check>]
    # @return [void]
    def add(*checks)
      @checks.concat(checks.map { |check| entry_for(check) })
    end

    # @param name [String]
    # @param description [String]
    # @param error [Exception]
    # @return [void]
    def add_error(name, description, error)
      @checks << {
        name: name,
        description: description,
        error: "#{error.class}: #{error.message}"
      }
    end

    # @return [void]
    def finish
      @finished = true
    end

    # @return [Boolean]
    def passed?
      @finished && @checks.all? { |check| check[:within_tolerance] }
    end

    # @return [Hash]
    def to_h
      {
        schema_version: SCHEMA_VERSION,
        generated_at: @generated_at.iso8601,
        complete: @finished && @checks.none? { |check| check.key?(:error) },
        subject: {
          name: "iers",
          version: IERS::VERSION,
          commit: commit,
          dirty: dirty?,
          ruby: RUBY_VERSION,
          dependencies: {}
        },
        checks: @checks
      }
    end

    # @param path [String]
    # @return [String] the path written
    def write(path = PATH)
      FileUtils.mkdir_p(File.dirname(path))
      File.write(path, JSON.pretty_generate(to_h) + "\n")
      path
    end

    private

    def entry_for(check)
      {
        name: check.name,
        description: check.description,
        reference: {
          fixture: Fixture.path(check.fixture).to_s.delete_prefix("#{ROOT}/"),
          source: check.source
        },
        configuration: check.configuration,
        within_tolerance: check.within_tolerance?,
        results: [
          {
            within_tolerance: check.within_tolerance?,
            quantities: check.quantities.to_h do |quantity|
              [quantity.name, quantity_for(quantity)]
            end
          }
        ]
      }
    end

    def quantity_for(quantity)
      {
        unit: quantity.unit,
        count: quantity.count,
        max: significant(quantity.max),
        rms: significant(quantity.rms),
        p99: significant(quantity.p99),
        tolerance: quantity.max_tolerance,
        rms_tolerance: quantity.rms_tolerance
      }
    end

    def significant(value)
      Float(format("%.6g", value)) if value&.finite?
    end

    def commit
      ENV.fetch("ACCURACY_COMMIT") { git("rev-parse", "HEAD")&.strip }
    end

    def dirty?
      status = git("status", "--porcelain")
      !status.nil? && !status.empty?
    end

    def git(*arguments)
      output, status = Open3.capture2(
        "git", *arguments, chdir: ROOT, err: File::NULL
      )
      output if status.success?
    rescue SystemCallError
      nil
    end
  end
end
