# frozen_string_literal: true

module Accuracy
  class Run
    COMPARISONS = [C04Interpolation, InterpF, ErfaRotation, CdtEra].freeze

    attr_reader :report

    # @param report [Report]
    # @param comparisons [Array<Class>] classes answering +descriptions+, whose
    #   instances answer +check_for+ with each name of the descriptions
    def initialize(report: Report.new, comparisons: COMPARISONS)
      @report = report
      @comparisons = comparisons
    end

    # Adds every check to the report and writes it, even when a comparison
    # raises.
    #
    # @return [Report]
    def run
      written = false
      begin
        @comparisons.each { |comparison| add_checks(comparison) }
        report.finish
        puts "Accuracy report written to #{report.write}"
        written = true
      ensure
        write_without_masking unless written
      end
      report
    end

    private

    def add_checks(comparison)
      instance = comparison.new
    rescue => error
      comparison.descriptions.each do |name, description|
        report.add_error(name, description, error)
      end
    else
      comparison.descriptions.each do |name, description|
        report.add(instance.check_for(name))
      rescue => error
        report.add_error(name, description, error)
      end
    end

    def write_without_masking
      puts "Accuracy report written to #{report.write}"
    rescue => error
      warn "Could not write the accuracy report: #{error.message}"
    end
  end
end
