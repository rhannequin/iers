# frozen_string_literal: true

module Accuracy
  Quantity = Data.define(
    :name, :unit, :differences, :max_tolerance, :rms_tolerance
  ) do
    def count
      differences.size
    end

    def max
      absolute.last
    end

    def rms
      return if differences.empty?

      Math.sqrt(differences.sum { |difference| difference * difference } / count)
    end

    def p99
      absolute[((count - 1) * 0.99).round] unless differences.empty?
    end

    def within_tolerance?
      !differences.empty? && max <= max_tolerance && rms <= rms_tolerance
    end

    private

    def absolute
      differences.map(&:abs).sort
    end
  end
end
