# Changelog

## 0.4.1 - 2026-12-15

### Changed

- Refreshed the bundled C04 series from IERS. It now runs through 2026-11-01
  (previously 2026-10-30).

### Added

- `rake accuracy:compare` writes `tmp/accuracy/report.json`, with the
  count, largest, RMS and 99th percentile differences from each reference:
  C04 at noon for each interpolation method, the IERS `interp.f` routine,
  ERFA's rotation routines and the Connaissance des temps. The Accuracy
  workflow attaches it to each GitHub release as `accuracy-report.json`,
  and https://accuracy.siderealcode.net/iers/ shows it. The comparisons
  live in `accuracy/`, outside the gem.

## 0.4.0 - 2026-11-30

### Changed

- EOP values for past dates now come from the IERS EOP 20 C04 series, the
  reference series for past Earth orientation, published by the EOP Product
  Center at Paris Observatory. Until now every value came from finals2000A,
  whose Bulletin B columns hold the values as they were published at the time
  and were never reprocessed onto ITRF2020. Polar motion, UT1−UTC and length
  of day use C04 wherever it reaches, and so do the celestial pole offsets
  from 1984, where C04 starts carrying them. finals2000A still covers the last
  few weeks C04 hasn't reached and the predictions.

  Results for past dates change. Against the Bulletin B values used before,
  polar motion moves by around 50 µas after 2010, a few hundred µas between
  1994 and 2009, and several mas before 1994; UT1−UTC by tens of µs after
  1994 and up to about a millisecond before. Everything derived from them
  moves with them: `DeltaT`, `EarthRotationAngle`, `GMST` and
  `TerrestrialRotation`. Recent dates barely move, since Bulletin B is taken
  from C04 nowadays. Set `eop_source = :finals` to get the previous values
  back.

  C04 only replaces finals2000A rows that are observed, so a C04 file newer
  than the finals2000A one never overrides its predictions.

- `Data.update!` with no arguments also downloads C04 (about 5 MB), and its
  result is not successful if that download fails, even when the other files
  were updated. Pass the sources you need, e.g. `Data.update!(:finals,
  :leap_seconds)`, to keep the previous behaviour.

- Refreshed the bundled `finals2000A.all` snapshot from IERS. Final values
  now extend through 2026-11-26 (previously 2026-08-27) and predictions
  through 2028-01-22 (previously 2027-10-24). The bundled C04 series runs
  through 2026-10-30.

### Added

- `:c04` data source, downloaded by `Data.update!` from
  `hpiers.obspm.fr/iers/eop/eopc04/eopc04.1962-now` and bundled with the gem.
- `Configuration#eop_source` (`:c04` by default, or `:finals`) and
  `Configuration#c04_path`.
- `Data.c04_entries` for the raw C04 series and `Data.eop_entries` for the
  series queries read from.
- `CITATION.cff`, so GitHub shows how to cite the gem and Zenodo can
  archive releases.

### Fixed

- `require "iers"` raised `NoMethodError` on Ruby versions before 4.0 when
  nothing had loaded `pathname` first, as in a script run without Bundler.
  Every file that uses `Pathname` now requires it.

- `TerrestrialRotation.at` multiplied its two rotations in the wrong order,
  R3(ERA) × W instead of W × R3(ERA), which put the result up to about 1"
  away from the true rotation, depending on the size of polar motion. It now
  returns the rotation from the CIRS to the ITRS, and matches ERFA's `c2tcio`
  to a few microarcseconds. The documentation of `PolarMotion` now says which
  way its matrix turns: from the TIRS to the ITRS, as ERFA's `pom00`, which
  is the transpose of W in the IERS Conventions. Its values are unchanged.

- A `Time`, `Date` or `DateTime` query lost up to 20 µs on the way to a
  Modified Julian Date: the Julian Date, around 2.4 million, was turned into
  a Float before the 2400000.5 offset was taken off, so the result kept the
  coarse resolution of the larger number. That moved `EarthRotationAngle` and
  `GMST` by up to about 300 µas. The offset is now taken off exactly first,
  and these queries are as precise as an `mjd:` one.

## 0.3.1 - 2026-09-13

### Fixed

- Reading a date too large or too small for a Float no longer writes to the
  caller's stderr. `Kernel#Float` warns "Integer out of Float range" for such
  a magnitude, and for a Rational whose numerator or denominator has one, so a
  query far outside the data announced itself before being refused. An Integer
  or a Rational is measured and converted directly now, which is quiet, while
  everything else still goes through `Kernel#Float`, which is what refuses a
  String or a Symbol. The values are unchanged: a magnitude past the range of
  a Float was an Infinity before and is one now.

## 0.3.0 - 2026-09-06

### Fixed

- `DeltaT.at` answers every date in 1972 again. The switch from the Espenak &
  Meeus polynomial to measured data was pinned to 1972-01-01, the start of the
  modern UTC era, but the bundled EOP series only starts at 1973-01-02, so the
  367 days in between belonged to neither source and raised `OutOfRangeError`.

### Changed

- `DeltaT.at` picks its source by asking what the loaded data actually covers
  rather than by calendar date. The EOP series is used wherever it reaches, the
  polynomial covers the rest of 1800–1986, and only a date outside both raises.
  A configured or extended series therefore moves the seam with it, and no
  fixed date can drift away from the data behind it again.

  Two consequences for a series that does not span the query. A date past the
  end of a short series now returns a polynomial estimate if it falls before
  1986, where it used to raise; this cannot arise with the bundled data, which
  ends decades beyond 1986. And a date outside both sources now raises with
  a message naming the polynomial range and the series range, instead of the
  EOP range alone, which read as if the caller had asked for something out of
  range when the polynomial covered it.

  Where the polynomial and the series meet in the bundled data they differ by
  about 61 ms, well inside the polynomial's own error in that era.

- Pointing the gem at a different data file now takes effect. `finals_path`,
  `leap_second_path` and `cache_dir` memoised their parse on first read and
  never dropped it, so setting any of them after a lookup kept serving the
  previous file until `IERS.reset!`. Each now invalidates just the data it
  governs; `interpolation`, `sources` and `download_timeout` leave the parse
  in place, since they do not change which file is read, and a `Configuration`
  the gem is not reading through governs nothing.

- `Data.clear_cache!` drops the parse along with the files it deletes. It
  removed the cached files and left their contents in memory, so the process
  kept serving a deleted cache while `Data.status` already reported `:bundled`.

- `Data.update!` drops the parse for each source as soon as it downloads it.
  It replaced the files on disk but left the old contents in memory, so a
  process that had already read them carried on with the pre-download data.

- `OutOfRangeError` raised by `DeltaT.at` no longer carries an
  `available_range`. What the gem can answer is two disjoint spans, and naming
  one of them in a field called available range is the same thing that made the
  old message misleading. The message names both spans; `requested_mjd` is
  unchanged.

- `Data.clear_loaded!` raises `ConfigurationError` for a source it does not
  recognise, rather than clearing nothing and reporting success.

- `DeltaT.at` consults the EOP series for every query, so a finals file that
  fails to parse now raises `ParseError` even for a date the polynomial owns
  outright, where it used to answer without reading the file. A file that
  parses to no rows is a series covering nothing and still falls back to the
  polynomial. A corrupt data file is worth surfacing whichever query reaches
  it.

- Refreshed the bundled `finals2000A.all` and `Leap_Second.dat` snapshots from
  IERS. Final values now extend through 2026-08-27 (previously 2026-06-25) and
  predictions through 2027-09-04 (previously 2027-07-03).

## 0.2.0 - 2026-07-25

### Added

- `LeapSecond.expires_on`, `LeapSecond.expired?` and
  `LeapSecond.updated_through` expose the expiry date and IERS bulletin that
  `Leap_Second.dat` states in its header. Both were previously discarded with
  the rest of the comment lines. Unlike `Data.status.cache_age`, which measures
  when a file was downloaded, these describe how long the data itself stays
  authoritative.
- `LeapSecond.at` now answers 1961-01-01 through 1972-01-01, the era when UTC
  was steered by rate adjustments rather than whole leap seconds. It returns
  those values as exact `Rational`s. The coefficients come from the USNO
  `tai-utc.dat` file and are bundled in source, since they are fixed. The
  change is additive: the pre-1972 range previously raised, so no successful
  call returns anything different. `TAI.utc_to_tai` and `TAI.tai_to_utc` gain
  the same range for free.

### Changed

- `Parsers::LeapSecond.parse` returns a `Table` of `entries` and `metadata`
  instead of an array of entries. `Parsers` is internal; the public API is
  unaffected.
- `Parsers::LeapSecond.parse` no longer raises `Encoding::CompatibilityError`
  on a file containing invalid UTF-8. Header metadata is read on a best-effort
  basis and an unreadable data row raises `ParseError` as before.

## 0.1.1 - 2026-06-27

### Changed

- Refreshed the bundled `finals2000A.all` snapshot from IERS. Final values now
  extend through 2026-06-25 (previously 2026-02-19) and predictions through
  2027-08-22.

## 0.1.0 - 2026-02-27

Initial public release.

### Features

- **Polar motion** - `PolarMotion.at` returns x/y coordinates with Lagrange or
  linear interpolation; `PolarMotion.rotation_matrix_at` builds the full W
  rotation matrix; `PolarMotion.between` for daily range queries
- **UT1-UTC** - `UT1.at` with automatic UT1-TAI normalization across leap second
  boundaries; Bulletin B preference over Series A when available
- **Celestial pole offsets** - `CelestialPoleOffset.at` for dX/dY corrections
- **Length of day** - `LengthOfDay.at` for LOD excess
- **Delta T** - `DeltaT.at` for TT - UT1, extended back to 1800 with
  Espenak & Meeus polynomials
- **Earth Rotation Angle** - `EarthRotationAngle.at` per IERS Conventions 2010
- **Greenwich Mean Sidereal Time** - `GMST.at` via ERA + polynomial
- **Terrestrial rotation** - `TerrestrialRotation.at` for the R(ERA) × W matrix
- **Unified EOP** - `EOP.at` and `EOP.between` composing all individual
  parameters
- **Leap seconds** - `LeapSecond.at` for TAI-UTC lookup with binary search;
  `LeapSecond.next_scheduled` for the next known transition
- **TAI utilities** - `TAI.utc_to_tai` and `TAI.tai_to_utc` for UTC↔TAI
  conversion
- **Bundled data** - ships a `finals2000A.all` and `Leap_Second.dat` snapshot
  for out-of-the-box usage with no network calls required
- **Data management** - `Data.update!` downloads fresh files with atomic writes
  and redirect handling; `Data.ensure_fresh!` raises `StaleDataError` when
  coverage is insufficient; `DataStatus` reports bundled/cached/custom state
- **Configuration** - `IERS.configure` for data paths, interpolation method
  (`:lagrange` or `:linear`), Lagrange order, freshness thresholds, and
  download URLs; per-query `interpolation:` override on all `.at` methods
- **Time inputs** - all query methods accept `Time`, `Date`, `DateTime`,
  Modified Julian Date (float), or Julian Date (float)
- **Data quality** - every `Entry` exposes `observed?` and `predicted?`
  predicates via the `HasDataQuality` mixin; `date` via `HasDate`
- **Lazy enumerators** - `between` returns a lazy `Enumerator` for
  memory-efficient iteration over large date ranges
- **Thread safety** - mutex-protected lazy caching in `Data` and `LeapSecond`
- **Error hierarchy** - `IERS::Error` base with `ConfigurationError`,
  `DataError`, `DownloadError`, `ParseError`, `FileNotFoundError`,
  `OutOfRangeError`, and `StaleDataError`
