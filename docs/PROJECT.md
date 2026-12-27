# Project record

## Objective

Read `Gemfile.lock` and build an upgrade plan ordered by risk, with version jumps, shared constraints and changelog notes, so that a Ruby project can upgrade its gems in small, low-risk groups instead of all at once or one by one.

## Scope

- In scope: the public API documented in [README.md](../README.md): `UpgradeAdvisor.plan`, `UpgradeAdvisor.plan_files`, `Plan`, `Step`, `Catalogue`, the errors `InvalidLockfile` and `InvalidCatalogue`, and the `upgrade:plan` Rake task. The lock file is read with Bundler's own `Bundler::LockfileParser`.
- Out of scope: changing the Gemfile, running `bundle update`, security advisories, and any network call. Any dependency beyond the standard library and `rake` needs an accepted ADR.

## Timeline

| Date | Event                                                 |
| ---- | ----------------------------------------------------- |
| 2026 | Repository created from the factory utility template. |

## Effort metrics

Measured values only; a value that has not been measured stays "pending measurement".

| Metric                  | Value               |
| ----------------------- | ------------------- |
| Tokens (input / output) | 425728 / 85186      |
| Hours (human)           | pending measurement |
| Cost (USD)              | 0.6526              |
