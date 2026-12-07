# IERS

[![Tests](https://github.com/rhannequin/iers/workflows/CI/badge.svg)](https://github.com/rhannequin/iers/actions?query=workflow%3ACI)

Access to Earth orientation parameters and time scale values from the
International Earth Rotation and Reference Systems Service (IERS).

## About IERS and Earth Orientation Parameters

The [IERS] is an international service that monitors the irregularities of
Earth's rotation and orientation in space. Because Earth's rotation is not
perfectly uniform, precise timekeeping, satellite navigation, and telescope
pointing all depend on regularly updated measurements.

The key quantities tracked by the IERS are known as **Earth Orientation
Parameters** (EOP):

- **Polar motion (x, y)** — the position of Earth's rotational pole relative
  to its crust, expressed in arcseconds. The pole wanders in a roughly circular
  path of a few tenths of an arcsecond over ~14 months (the Chandler wobble).
- **UT1−UTC** — the difference between astronomical time (UT1, tied to Earth's
  actual rotation angle) and coordinated universal time (UTC, maintained by
  atomic clocks). This difference drifts by up to ~0.9 s before a leap second
  is introduced to keep them close.
- **Leap seconds** — occasional one-second adjustments applied to UTC so that
  it stays within 0.9 s of UT1. Since 1972, 27 leap seconds have been added.

### Data files

This library works with three data files published by the IERS:

- **finals2000A** — a daily table spanning from 1973 to the present (plus
  predictions ~1 year ahead), from the USNO Rapid Service/Prediction Center.
  Each row contains polar motion, UT1−UTC, and other EOP for one Modified
  Julian Date. Recent rows carry rapid "Series A" values; older rows also
  include "Bulletin B" values as they were published at the time.
- **EOP 20 C04** — the IERS reference series for past EOP, from the EOP
  Product Center at Paris Observatory. Daily values up to about a month
  before today, consistent with ITRF2020. The file starts in 1962, but the
  gem only uses it from 1973, where finals2000A starts.
- **Leap_Second.dat** — the complete history of leap seconds with their
  effective dates and the cumulative TAI−UTC offset.

For every date C04 covers and finals2000A has observed values for, C04 is
used for polar motion, UT1−UTC and length of day, and for the celestial pole
offsets from 1984 on, where C04 starts carrying them. finals2000A covers the
rest: the last few weeks not in C04 yet, and the predictions.

All three files are downloaded automatically by `IERS::Data.update!` and
cached locally.

### Accuracy

The gem is checked against external references. The comparisons live in
`accuracy/` and the tests in `test/references/` enforce their tolerances. The
reference values are generated once by the scripts in `script/references/`
and frozen, with their provenance, in `test/fixtures/references/`.

**Interpolation between daily values.** Besides the 0h UTC file the gem
reads, the EOP Product Center publishes the same C04 solution sampled at 12h
UTC. Interpolating the 0h series at noon and comparing with the 12h values
measures the interpolation error directly, over the 15,637 noons from
1984-01-01 to 2026-10-23:

| Method               | UT1−UTC RMS | UT1−UTC 99th pct. | x, y RMS (1994–2020) |
| -------------------- | ----------- | ----------------- | -------------------- |
| `:linear`            | 19.4 µs     | 47.0 µs           | 54, 46 µas           |
| `:lagrange`, order 4 | 6.6 µs      | 24.5 µs           | 34, 33 µas           |
| `:lagrange`, order 6 | 6.5 µs      | 23.5 µs           | 30, 30 µas           |
| `:lagrange`, order 8 | 6.5 µs      | 23.4 µs           | 28, 29 µas           |

The default, Lagrange with 4 points, divides the UT1 error by three compared
with linear interpolation; more points barely help. The largest differences,
about 115 µs on UT1, come from a few stretches where the two C04 files
disagree with each other rather than from the interpolation. The pole is
compared from 1994 only: before that the series is noisier, with differences
of several milliarcseconds, and from 2021 to 2024 the 0h pole values are
themselves interpolated from the 12h ones.

**Sub-daily corrections.** The IERS routine [`interp.f`] interpolates with the
same 4-point Lagrange scheme, which the gem reproduces to about 1e-8 µs, then adds
the diurnal and semi-diurnal ocean tide terms and the libration terms. The gem
leaves them out, which costs, over 400 epochs from 1984 to 2026:

| Correction  | UT1−UTC max (RMS) | x max (RMS)     | y max (RMS)     |
| ----------- | ----------------- | --------------- | --------------- |
| Ocean tides | 82 µs (27 µs)     | 863 µas (320)   | 686 µas (239)   |
| Libration   | n/a               | 41 µas (16)     | 40 µas (16)     |

So between two daily values the ocean tides, not the interpolation, dominate
the error on UT1-UTC and polar motion.

**Rotation quantities.** Given the same UT1 and TT, over 215 dates from 1973
to 2026, `EarthRotationAngle` and `GMST` match ERFA 2.0.1's `era00` and
`gmst06` within 8 µas (RMS 2.7 µas), the resolution of a Modified Julian Date
held in one Float. The polar motion matrix matches `pom00`, TIO locator s'
included, to 5e-18 rad, and `TerrestrialRotation` matches `c2tcio` to the
same few microarcseconds as ERA. `EarthRotationAngle` also matches all 368
daily values of the 2026 [Connaissance des temps] table within 7.9 µas
(RMS 3.7 µas), for a table printed to 10 µas.

`rake accuracy:compare` runs the same comparisons and writes their
statistics to `tmp/accuracy/report.json`: for each check, the largest, root
mean square and 99th percentile differences of each quantity, next to the
tolerances the tests enforce, and the provenance of its reference. The report
follows the `schema_version` 1 envelope of Astronoby's: `generated_at`,
`complete`, `subject` and `checks`. CI attaches it to every GitHub release as
`accuracy-report.json`.

These figures hold for a `Time`, `Date`, `DateTime` or `mjd:` query. A `jd:`
Float carries a Julian Date around 2.4 million, whose resolution is about
40 µs, so it can put ERA up to about 300 µas off: pass `mjd:` when that
matters.

## Installation

Install the gem and add to the application's Gemfile by executing:

    $ bundle add iers

If [Bundler] is not being used to manage dependencies, install the gem by
executing:

    $ gem install iers

## Usage

### Bundled data

The gem ships with a snapshot of the IERS data files taken at release time, so
queries work immediately without any download:

```ruby
require "iers"

IERS::UT1.at(Time.utc(2020, 6, 15))  # works out of the box
```

The bundled snapshot includes predictions roughly one year into the future from
the release date. As time passes those predictions expire, so you should
download fresh data periodically:

```ruby
result = IERS::Data.update!
result.success? # => true
```

You can also update a single source:

```ruby
IERS::Data.update!(:finals)
IERS::Data.update!(:c04)
IERS::Data.update!(:leap_seconds)
```

Downloaded files are cached in `~/.cache/iers/` by default and take precedence
over the bundled snapshot.

The bundled data files are sourced from the [IERS Earth Orientation Center] and
the [USNO Rapid Service/Prediction Center].

### Polar motion

Query the pole position at any point in time:

```ruby
pm = IERS::PolarMotion.at(Time.utc(2020, 6, 15))
pm.x          # => 0.070979... (arcseconds)
pm.y          # => 0.456571... (arcseconds)
pm.observed?  # => true
```

Retrieve daily grid values over a date range. `between` returns a lazy
`Enumerator`, so entries are computed on demand:

```ruby
entries = IERS::PolarMotion.between(
  Date.new(2020, 1, 1),
  Date.new(2020, 1, 31)
)
entries.count  # => 31
```

#### Rotation matrix

Compute the polar motion rotation matrix from the TIRS to the ITRS, including
the TIO locator s'. It is ERFA's `pom00`, the transpose of W in IERS
Conventions 2010, §5.4.1:

```ruby
w = IERS::PolarMotion.rotation_matrix_at(Time.utc(2020, 6, 15))
w.length     # => 3
w[0].length  # => 3
```

Returns a nested `Array` (3×3, row-major).

The matrix is also available on any `PolarMotion::Entry`:

```ruby
pm = IERS::PolarMotion.at(Time.utc(2020, 6, 15))
pm.rotation_matrix  # => same nested Array
```

### UT1−UTC

Query the difference between UT1 and UTC:

```ruby
entry = IERS::UT1.at(Time.utc(2020, 6, 15))
entry.ut1_utc    # => -0.178182...
entry.observed?  # => true
```

Daily grid values:

```ruby
entries = IERS::UT1.between(
  Date.new(2020, 1, 1),
  Date.new(2020, 1, 31)
)
```

### Celestial pole offsets

Query the celestial pole offset corrections (dX, dY):

```ruby
cpo = IERS::CelestialPoleOffset.at(Time.utc(2020, 6, 15))
cpo.x  # => dX correction (milliarcseconds)
cpo.y  # => dY correction (milliarcseconds)
```

### Length of day

Query the excess length of day:

```ruby
entry = IERS::LengthOfDay.at(Time.utc(2020, 6, 15))
entry.length_of_day  # => excess LOD (seconds)
entry.observed?      # => true
```

### Delta T

Compute Delta T (TT − UT1). Wherever the loaded EOP series reaches, the value is
derived from IERS data. Outside it, Espenak & Meeus polynomial approximations
cover 1800 to 1986. The bundled series starts at MJD 41684 (1973-01-02), so
earlier dates are estimated; `measured?` and `estimated?` say which you got:

```ruby
entry = IERS::DeltaT.at(Time.utc(2020, 6, 15))
entry.delta_t    # => ~69.36 (seconds)
entry.measured?  # => true

entry = IERS::DeltaT.at(Time.utc(1900, 6, 15))
entry.delta_t    # => ~-2.12 (seconds)
entry.estimated? # => true
```

### Earth Rotation Angle

Compute ERA (IERS Conventions 2010, eq. 5.15). The UT1-UTC correction is
looked up internally:

```ruby
IERS::EarthRotationAngle.at(Time.utc(2020, 6, 15))  # => radians, in [0, 2π)
```

### Greenwich Mean Sidereal Time

Compute GMST (IERS Conventions 2010, eq. 5.32). Uses ERA internally and adds
the equinox-based polynomial evaluated at TT:

```ruby
IERS::GMST.at(Time.utc(2020, 6, 15))  # => radians, in [0, 2π)
```

### Terrestrial rotation matrix

Compute the rotation from the CIRS to the ITRS, combining the Earth Rotation
Angle and the polar motion matrix above as W × R3(ERA), the transpose of
R(t) W(t) in IERS Conventions 2010, eq. 5.1. It is ERFA's `c2tcio` with the
CIRS as the celestial frame:

```ruby
r = IERS::TerrestrialRotation.at(Time.utc(2020, 6, 15))
r.length     # => 3
r[0].length  # => 3
```

Returns a 3×3 nested `Array` (row-major).

### Earth Orientation Parameters (unified)

Query all EOP components at once:

```ruby
eop = IERS::EOP.at(Time.utc(2020, 6, 15))
eop.polar_motion_x   # => arcseconds
eop.polar_motion_y   # => arcseconds
eop.ut1_utc          # => seconds
eop.length_of_day    # => seconds
eop.celestial_pole_x # => milliarcseconds
eop.celestial_pole_y # => milliarcseconds
eop.observed?        # => true
eop.date             # => #<Date: 2020-06-15>
```

Retrieve daily EOP over a date range:

```ruby
entries = IERS::EOP.between(
  Date.new(2020, 1, 1),
  Date.new(2020, 1, 31)
)
```

### Leap seconds

Look up TAI−UTC at a given date:

```ruby
IERS::LeapSecond.at(Time.utc(2017, 1, 1))  # => 37 (seconds)
```

`at` covers 1961-01-01 onward. From 1972 it returns a whole number of seconds
as an `Integer`. Between 1961 and 1972, UTC was steered by small rate
adjustments rather than whole leap seconds, so TAI−UTC was a fraction of a
second that changed daily. `at` returns those values as exact `Rational`s:

```ruby
IERS::LeapSecond.at(mjd: 38_900)       # => (1910137/500000)
IERS::LeapSecond.at(mjd: 38_900).to_f  # => 3.820274 (seconds, 1965-05-20)
```

The coefficients for that era are fixed and will never change, so they are
bundled in the gem rather than downloaded. Anything before 1961-01-01 has no
published UTC and raises `OutOfRangeError`.

List all leap seconds:

```ruby
IERS::LeapSecond.all
# => [#<data IERS::LeapSecond::Entry effective_date=#<Date: 1972-01-01>, tai_utc=10>, ...]
```

Check for a future scheduled leap second:

```ruby
IERS::LeapSecond.next_scheduled  # => #<data IERS::LeapSecond::Entry ...> or nil
```

#### Leap second file validity

`Leap_Second.dat` states when it stops being authoritative and which IERS
bulletin it was updated through. Both are read from the file that is actually
loaded, so a custom or cached file reports its own header:

```ruby
IERS::LeapSecond.expires_on       # => #<Date: 2026-12-28> or nil
IERS::LeapSecond.expired?         # => false
IERS::LeapSecond.updated_through  # => "IERS Bulletin 71 issued in January 2026"
```

The stated date is itself still valid, so a file expiring on 28 December 2026
is expired on the 29th. An expired file is not wrong: it means the IERS has
published a newer one and a leap second may have been announced since.

This is unrelated to `Data.status.cache_age`, which measures when the file was
downloaded rather than how long it stays valid. A bundled snapshot can be a year
old and still valid while a file downloaded this morning can be a week from
expiry.

### TAI

Convert between UTC and TAI time scales:

```ruby
tai_mjd = IERS::TAI.utc_to_tai(Time.utc(2017, 1, 1))  # => MJD in TAI
utc_mjd = IERS::TAI.tai_to_utc(mjd: tai_mjd)           # => MJD in UTC
```

### Time input

All query methods accept Ruby `Time`, `Date`, and `DateTime` objects as
positional arguments. You can also use keyword arguments for numeric Julian
Dates:

```ruby
IERS::UT1.at(mjd: 58849.0)        # Modified Julian Date
IERS::UT1.at(jd: 2458849.5)       # Julian Date
IERS::UT1.at(Time.utc(2020, 1, 1)) # Ruby Time
```

### Data freshness

Check that predictions cover enough of the future before relying on
query results:

```ruby
begin
  IERS::Data.ensure_fresh!(coverage_days_ahead: 90)
rescue IERS::StaleDataError => e
  puts "Predictions end #{e.predicted_until}, need #{e.required_until}"
  IERS::Data.update!
end
```

Without `coverage_days_ahead`, the check ensures predictions cover today.

`ensure_fresh!` is about prediction coverage in `finals2000A.all` only. Leap
second file validity is a separate question, answered by
`IERS::LeapSecond.expired?`.

### Data status and cache management

```ruby
status = IERS::Data.status
status.cached?    # => true if downloaded data exists
status.cache_age  # => age in seconds, or nil

IERS::Data.clear_cache!  # remove downloaded files
```

### Custom data paths

Point the gem at your own copies of the IERS data files:

```ruby
IERS.configure do |config|
  config.finals_path = "/path/to/finals2000A.all"
  config.c04_path = "/path/to/eopc04.1962-now"
  config.leap_second_path = "/path/to/Leap_Second.dat"
end
```

### Configuration

```ruby
IERS.configure do |config|
  config.cache_dir = "/path/to/cache"
  config.interpolation = :linear   # default: :lagrange
  config.lagrange_order = 6        # default: 4
  config.download_timeout = 60     # default: 30 (seconds)
  config.eop_source = :finals      # default: :c04
end
```

`eop_source = :finals` ignores C04 and reads every EOP value from
finals2000A, preferring its Bulletin B values where a row has them.

If the downloaded C04 file can't be read, queries use the bundled one, and
finals2000A alone if that fails too. `IERS::Data.c04_entries` raises the
underlying error if you want to check.

To fully reset configuration and cached data:

```ruby
IERS.reset!
```

### Error handling

All errors inherit from `IERS::Error`:

- `IERS::DataError`: base for data-related errors
  - `IERS::ParseError`: malformed data file
  - `IERS::FileNotFoundError`: data file not found
  - `IERS::StaleDataError`: predictions don't extend far enough
- `IERS::DownloadError`: base for download-related errors
  - `IERS::NetworkError`: HTTP or connection failure
  - `IERS::ValidationError`: downloaded file failed validation
- `IERS::OutOfRangeError` — query outside data coverage
- `IERS::ConfigurationError` — invalid configuration

## Development

After checking out the repo, run `bin/setup` to install dependencies. Then, run
`rake test` to run the tests. You can also run `bin/console` for an interactive
prompt that will allow you to experiment.

To install this gem onto your local machine, run `bundle exec rake install`. To
release a new version, update the version number in `version.rb`, and then run
`bundle exec rake release`, which will create a git tag for the version, push
git commits and the created tag, and push the `.gem` file to [rubygems.org].

To refresh the bundled snapshot in `data/`, run `bundle exec rake data:update`.
A monthly workflow runs this and opens a pull request automatically.

## License

The gem is available as open source under the terms of the [MIT License].

## Code of Conduct

Everyone interacting in the IERS Ruby project's codebases, issue trackers, chat
rooms and mailing lists is expected to follow the [code of conduct].

[IERS]: https://www.iers.org
[IERS Earth Orientation Center]: https://hpiers.obspm.fr/eop-pc/
[USNO Rapid Service/Prediction Center]: https://maia.usno.navy.mil/ser7/
[`interp.f`]: https://hpiers.obspm.fr/iers/models/interp.f
[Connaissance des temps]: https://www.imcce.fr/content/medias/publications/publications-institutionnelles/CDT_2026_ebook.pdf
[Bundler]: https://bundler.io
[rubygems.org]: https://rubygems.org
[MIT License]: https://opensource.org/licenses/MIT
[code of conduct]: https://github.com/rhannequin/iers/blob/main/CODE_OF_CONDUCT.md
