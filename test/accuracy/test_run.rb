# frozen_string_literal: true

require "test_helper"
require_relative "../../accuracy/all"

class TestAccuracyRun < Minitest::Test
  def test_adds_every_check_and_writes_the_report
    Dir.mktmpdir do |directory|
      report = report_in(directory)

      out, = capture_io do
        Accuracy::Run.new(report: report, comparisons: [passing("a")]).run
      end

      assert_match(/Accuracy report written to/, out)
      data = JSON.parse(File.read(File.join(directory, "report.json")))

      assert_equal ["a"], data["checks"].map { |check| check["name"] }
      assert data["complete"]
      assert_predicate report, :passed?
    end
  end

  def test_records_an_error_for_each_check_of_a_comparison_that_raised
    Dir.mktmpdir do |directory|
      report = report_in(directory)

      capture_io do
        Accuracy::Run.new(
          report: report,
          comparisons: [raising("broken_1", "broken_2"), passing("a")]
        ).run
      end

      checks = report.to_h[:checks]

      assert_equal %w[broken_1 broken_2 a], checks.map { |check| check[:name] }
      assert_equal "broken_2 description", checks[1][:description]
      assert_equal ["IERS::Error: boom"] * 2,
        checks.first(2).map { |check| check[:error] }
      refute report.to_h[:complete]
      refute_predicate report, :passed?
    end
  end

  def test_keeps_the_other_checks_of_a_comparison_when_one_raises
    report = Accuracy::Report.new
    checks = [check("a"), check("b", quantities: [nil])]
    comparison = comparison(%w[a b]) { checks }

    capture_io do
      Accuracy::Run.new(report: report, comparisons: [comparison]).run
    end

    entries = report.to_h[:checks]

    assert_equal %w[a b], entries.map { |entry| entry[:name] }
    refute entries.first.key?(:error)
    assert entries.last.key?(:error)
    refute report.to_h[:complete]
  end

  def test_records_every_check_of_a_comparison_that_cannot_start
    report = Accuracy::Report.new
    comparison = comparison(%w[a b]) { [] }
    comparison.define_method(:initialize) { raise IERS::Error, "no fixture" }

    capture_io do
      Accuracy::Run.new(report: report, comparisons: [comparison]).run
    end

    assert_equal ["IERS::Error: no fixture"] * 2,
      report.to_h[:checks].map { |entry| entry[:error] }
  end

  def test_writes_an_incomplete_report_when_the_run_is_interrupted
    Dir.mktmpdir do |directory|
      report = report_in(directory)
      interrupted = comparison(["a"]) { raise Interrupt }

      out, = capture_io do
        assert_raises(Interrupt) do
          Accuracy::Run.new(report: report, comparisons: [interrupted]).run
        end
      end

      assert_match(/Accuracy report written to/, out)
      refute JSON.parse(File.read(File.join(directory, "report.json")))["complete"]
    end
  end

  def test_writes_an_incomplete_report_when_the_run_itself_fails
    Dir.mktmpdir do |directory|
      report = report_in(directory)
      report.define_singleton_method(:finish) { raise "interrupted" }

      error = nil
      out, = capture_io do
        error = assert_raises(RuntimeError) do
          Accuracy::Run.new(report: report, comparisons: [passing("a")]).run
        end
      end

      assert_equal "interrupted", error.message
      assert_match(/Accuracy report written to/, out)
      refute JSON.parse(File.read(File.join(directory, "report.json")))["complete"]
    end
  end

  def test_keeps_the_original_error_when_the_report_cannot_be_written
    report = Accuracy::Report.new
    report.define_singleton_method(:finish) { raise "interrupted" }
    report.define_singleton_method(:write) { |*| raise Errno::EACCES, "report.json" }

    error = nil
    _, err = capture_io do
      error = assert_raises(RuntimeError) do
        Accuracy::Run.new(report: report, comparisons: [passing("a")]).run
      end
    end

    assert_equal "interrupted", error.message
    assert_match(/Could not write the accuracy report/, err)
  end

  private

  def report_in(directory)
    report = Accuracy::Report.new
    path = File.join(directory, "report.json")
    write = report.method(:write)
    report.define_singleton_method(:write) { |*| write.call(path) }
    report
  end

  def passing(name)
    passing_check = check(name)
    comparison([name]) { [passing_check] }
  end

  def check(name, quantities: [era([1.0])])
    Accuracy::Check.new(
      name: name,
      description: name,
      fixture: "cdt_era",
      source: {},
      configuration: {},
      quantities: quantities
    )
  end

  def era(differences)
    Accuracy::Quantity.new(
      name: :era, unit: "µas", differences: differences,
      max_tolerance: 15, rms_tolerance: 8
    )
  end

  def raising(*names)
    comparison(names) { raise IERS::Error, "boom" }
  end

  def comparison(names, &build)
    descriptions = names.to_h { |name| [name, "#{name} description"] }

    Class.new do
      define_singleton_method(:descriptions) { descriptions }
      define_method(:checks, &build)
      define_method(:check_for) do |name|
        checks.find { |check| check.name == name }
      end
    end
  end
end
