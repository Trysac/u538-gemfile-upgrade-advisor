# Testing

## Running

```sh
bundle exec rspec        # specs, property specs included
ruby scripts/check.rb    # every gate, as CI and the factory run it
```

## Policy

- Line coverage of `lib/` (measured by SimpleCov) must stay at or above 80 %; the gate fails below it, and `# :nocov:` or `# simplecov:disable` comments in `lib/` fail it too.
- Specs exercise the public API. They assert observable effects: returned values, raised errors (`raise_error`) and their messages.
- Property specs state invariants such as idempotence or round trips over inputs generated with a seeded `Random`, so every run checks the same cases.
- Each bug fix starts with a failing spec that reproduces it.
- Specs are deterministic: no network, no wall clock, no dependence on order (RSpec runs them in random order).

## Covered behaviour

- The README usage example is run by a spec exactly as written.
- The Rake task `upgrade:plan` is started as a separate process with `Open3`, and the spec checks that its Markdown output contains `patch`.
- A lock file with merge conflict marks is checked to raise `InvalidLockfile` with the line number.
- Version jumps, the 0.x rule, blockers, exact-constraint groups, risk scores, `git` and `path` gems, changelog notes, and the `no data for` message are covered by the specs under `spec/`.

## Tiers

- Local tier (every gate run, coverage measured here): unit and property specs, plus conformance on small fixtures kept in the repository.
- CI tier: conformance that needs an external tool or a download. Such examples are tagged `:conformance`; the tests gate excludes the tag (`--tag ~conformance`) unless `scripts/check.rb` runs with `FABRICA_CI=1`, while RuboCop always checks it. The CI `conformance` job sets `FABRICA_CI=1` and runs the full suite. Tools are installed by the optional `ci/conformance-setup.sh` (bash, CI only; every download is verified against a pinned SHA-256), and specs call `skip` with a clear message when their tool is missing.

## Layout

Specs live in `spec/`, mirroring `lib/` (`spec/trysac/gemfile_upgrade_advisor/*_spec.rb`), and start with `require "spec_helper"`. Fixtures and golden files go in `spec/fixtures/` (read them with `File.join(__dir__, "fixtures", ...)` relative to the spec).
