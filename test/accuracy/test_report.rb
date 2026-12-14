# frozen_string_literal: true

require "test_helper"
require_relative "../../accuracy/all"

class TestAccuracyReport < Minitest::Test
  def test_describes_the_subject
    report = Accuracy::Report.new(generated_at: Time.utc(2026, 12, 7, 9))

    data = report.to_h

    assert_equal 1, data[:schema_version]
    assert_equal "2026-12-07T09:00:00Z", data[:generated_at]
    assert_equal "iers", data[:subject][:name]
    assert_equal IERS::VERSION, data[:subject][:version]
    assert_equal RUBY_VERSION, data[:subject][:ruby]
  end

  def test_adds_a_check_with_its_reference_and_statistics
    report = Accuracy::Report.new
    report.add(build_check([3.0, -4.0]))

    check = report.to_h[:checks].first

    assert_equal "cdt_era", check[:name]
    assert_equal "test/fixtures/references/cdt_era.json",
      check[:reference][:fixture]
    assert_equal "Connaissance des temps 2026",
      check[:reference][:source]["title"]
    assert check[:within_tolerance]
    assert_equal(
      {
        unit: "µas", count: 2, max: 4.0, rms: 3.53553, p99: 4.0,
        tolerance: 15, rms_tolerance: 8
      },
      check[:results].first[:quantities][:era]
    )
  end

  def test_is_complete_and_passes_once_finished
    report = Accuracy::Report.new
    report.add(build_check([1.0]))

    refute report.to_h[:complete]
    refute_predicate report, :passed?

    report.finish

    assert report.to_h[:complete]
    assert_predicate report, :passed?
  end

  def test_a_comparison_that_raised_makes_the_report_incomplete
    report = Accuracy::Report.new
    report.add_error("cdt_era", "ERA against the CDT", IERS::Error.new("boom"))
    report.finish

    refute report.to_h[:complete]
    refute_predicate report, :passed?
    assert_equal(
      {
        name: "cdt_era",
        description: "ERA against the CDT",
        error: "IERS::Error: boom"
      },
      report.to_h[:checks].first
    )
  end

  def test_a_check_beyond_tolerance_fails
    report = Accuracy::Report.new
    report.add(build_check([20.0]))
    report.finish

    refute_predicate report, :passed?
    assert report.to_h[:complete]
  end

  def test_writes_an_infinite_difference_as_null
    report = Accuracy::Report.new
    report.add(build_check([Float::INFINITY]))

    Dir.mktmpdir do |directory|
      path = report.write(File.join(directory, "accuracy", "report.json"))

      check = JSON.parse(File.read(path))["checks"].first

      assert_nil check["results"].first["quantities"]["era"]["max"]
    end
  end

  def test_writes_the_report_as_json
    report = Accuracy::Report.new
    report.add(build_check([1.0]))

    Dir.mktmpdir do |directory|
      path = report.write(File.join(directory, "accuracy", "report.json"))

      assert_equal "cdt_era", JSON.parse(File.read(path))["checks"].first["name"]
    end
  end

  private

  def build_check(differences)
    Accuracy::Check.new(
      name: "cdt_era",
      description: "ERA against the Connaissance des temps",
      fixture: "cdt_era",
      source: {"title" => "Connaissance des temps 2026"},
      configuration: {},
      quantities: [
        Accuracy::Quantity.new(
          name: :era,
          unit: "µas",
          differences: differences,
          max_tolerance: 15,
          rms_tolerance: 8
        )
      ]
    )
  end
end
