# gemfile-upgrade-advisor

Reads `Gemfile.lock` and builds an upgrade plan ordered by risk, with version jumps, shared constraints and changelog notes.

Updating all gems at once breaks the application, and updating them one by one takes weeks. This gem reads the lock file, compares it with a local version catalogue and proposes small groups of upgrades, from the lowest risk to the highest. It never changes the Gemfile, never runs `bundle update`, does not look up security advisories and makes no network call.

## Installation

The package is not published yet; install it from the repository:

```gemfile
# Gemfile
gem "u538-gemfile-upgrade-advisor", git: "https://github.com/Trysac/u538-gemfile-upgrade-advisor"
```

The lock file is read with Bundler's own `Bundler::LockfileParser`, which is part of Ruby. The only dependency is `rake` (`>= 13, < 14`), used by the Rake task.

## Usage

```ruby
require "trysac/gemfile_upgrade_advisor"

advisor = Trysac::GemfileUpgradeAdvisor::UpgradeAdvisor
lock = "GEM\n  remote: https://rubygems.org/\n  specs:\n    rack (3.0.1)\n\nDEPENDENCIES\n  rack\n"
catalogue = advisor::Catalogue.parse('{"gems":{"rack":{"available":"3.0.9"}}}')
puts advisor.plan(lock, catalogue).to_markdown
```

Public API:

- `UpgradeAdvisor.plan(lockfile_text, catalogue)` returns a `Plan`.
- `UpgradeAdvisor.plan_files(lock_path, catalogue_path)` reads both files and returns a `Plan`.
- `Plan#to_markdown` renders the plan; a `Plan` holds `Step` objects.
- `Catalogue.parse(json_text)` builds the version catalogue.
- Errors: `InvalidLockfile` and `InvalidCatalogue`. Both are below `Trysac::GemfileUpgradeAdvisor::Error` and each has a stable `code`.

### Rake task

In a `Rakefile`:

```text
require "trysac/gemfile_upgrade_advisor/rake_tasks"
```

Then `rake upgrade:plan[Gemfile.lock,catalogue.json]` prints the plan in Markdown. The task file can also be loaded with `rake -f`.

## Catalogue format

The catalogue is a JSON file that you produce yourself, because the gem makes no network call. A gem that is missing from it is reported as `no data for foo`.

```json
{
  "gems": {
    "rack": {
      "available": "3.0.9",
      "changelog": "changelogs/rack.md",
      "changelog_text": "optional inline changelog text"
    }
  }
}
```

- `available` (required): the version to upgrade to.
- `changelog` (optional): a relative path inside the catalogue directory (no `..`, no absolute path).
- `changelog_text` (optional): the changelog as text; it takes precedence over `changelog`.

Without a changelog the step says `changelog: not found`. Otherwise the plan lists the changelog lines for the versions after the locked one, up to the available one, that match `breaking`, `removed` or `deprecated`.

## How the plan is built

- Version jump: `patch`, `minor` or `major`. Below 1.0, a change of the minor number (`0.4.2` to `0.5.0`) is `major`.
- Blocked: a gem whose new version breaks a constraint of another locked gem is reported with the reason, for example `alpha 4.0.0 blocked by beta 3.2.0 (alpha < 4)`.
- Groups: gems joined by an exact constraint (`= x`) move together in one step.
- `git` and `path` gems are listed as `not analysed` with the reason and get no proposed version.
- Order: lowest risk first, equal risk sorted by name. Two runs give identical bytes.

### Risk weights

The risk is a number from 0 to 100, shown with its parts, for example `major +50, direct +10, many dependents +20`. The weights are defined once, in `Trysac::GemfileUpgradeAdvisor::Risk::WEIGHTS`:

| Part | Points |
|---|---|
| patch | 5 |
| minor | 20 |
| major | 50 |
| direct (in the Gemfile) | 10 |
| many dependents (3 or more locked gems depend on it) | 20 |
| changelog notes | 10 |

See [docs/SECURITY.md](docs/SECURITY.md) for the threat model and the input limits.

## Limits

Blocking is computed against the constraints currently in the lock file. The catalogue has no dependency data, so a gem held back by a dependent that is itself upgradable is still reported as blocked, even if that upgrade might loosen the constraint. For a group that is held back, only the first blocker is named for members that have none of their own.

Limits enforced by the code:

- Lock file: 5 MiB.
- Catalogue: 5 MiB, 20000 gems, JSON nesting depth 8.
- Changelog: 2 MiB, and 20 lines of 200 characters per gem.
- A lock file containing merge conflict marks raises `InvalidLockfile` with the line number.
- A lock file with `PATH` sources needs a Bundler root (a Gemfile) so that Bundler's parser can resolve it.

## How to verify

```text
bundle install
bundle exec rspec
ruby scripts/check.rb
```

The specs use no network and no remote service. The README example is run by a spec exactly as written. Registry publishing is prepared (gem metadata, `gem build`), but nothing is uploaded.

## License

MIT
