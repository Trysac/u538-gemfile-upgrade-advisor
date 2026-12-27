# Architecture

`Trysac::GemfileUpgradeAdvisor` turns a `Gemfile.lock` and a local version catalogue into an upgrade plan.

## Flow

1. `Lockfile.parse` checks size, UTF-8 and merge conflict marks (raising `InvalidLockfile` with the line), then uses `Bundler::LockfileParser` and keeps the name, version, source kind and dependencies of each gem.
2. `Catalogue` validates the JSON (size, nesting, entry count, version format, safe changelog paths) and answers `entry` and `changelog` lookups; it never touches the network.
3. `Planner` selects the gems whose available version is newer, groups them with `Groups` (exact `=` constraints), reports blockers, classifies jumps with `VersionJump`, extracts notes with `Changelog` and scores with `Risk`.
4. `Plan#to_markdown` renders the result. Steps are sorted by risk and then by name, so the output is byte-identical between runs.

## Modules

| File | Responsibility |
|---|---|
| `error.rb` | `Error` base class with a stable `code`, `InvalidLockfile`, `InvalidCatalogue` |
| `lockfile.rb` | Lock file reading |
| `catalogue.rb` | Catalogue loading and validation |
| `version_jump.rb` | patch/minor/major classification, including the 0.x rule |
| `risk.rb` | Weights (`Risk::WEIGHTS`) and scoring |
| `groups.rb` | Union-find over exact constraints |
| `changelog.rb` | Lines between two versions that match the keywords |
| `planner.rb`, `plan.rb` | Plan building and Markdown rendering |
| `rake_tasks.rb` | The `upgrade:plan` task |

## Decisions

- The Rake task lives in `lib/` and is loaded with `require "trysac/gemfile_upgrade_advisor/rake_tasks"` or `rake -f`, because the library does not own a Rakefile.
- A blocker that belongs to the same exact-constraint group is ignored, since the group moves as a whole.
- Input caps: lock file and catalogue 5 MiB, 20000 gems, JSON nesting 8, changelog 2 MiB and 20 lines per gem.
