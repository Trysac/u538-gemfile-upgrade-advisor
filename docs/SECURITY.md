# Security notes

## Threat model

The gem `u538-gemfile-upgrade-advisor` is a library without network access. It reads a lock file and a local catalogue and returns text. The threats below are the ones it addresses or accepts.

Defended:

- **Oversized or malformed input**: lock file and catalogue are capped at 5 MiB, the catalogue at 20000 gems and JSON nesting depth 8, changelogs at 2 MiB and 20 lines of 200 characters per gem. Invalid UTF-8 and merge conflict marks in the lock file raise `InvalidLockfile` with the line number; invalid catalogue content raises `InvalidCatalogue`.
- **Path traversal through changelog references**: a catalogue `changelog` path must be relative and must not contain `..` or be absolute.
- **Code injection**: the input is parsed as data (JSON and the lock file format); no input is evaluated, deserialized with `Marshal`, or passed to a shell.
- **Network access**: the gem performs no network call.

Not defended:

- **Supply chain**: a compromised gem or CI action. Mitigation in the project: standard library only, every gem pinned by the committed `Gemfile.lock` (frozen installs), bundler-audit and OSV-Scanner over `Gemfile.lock` in the gates, Dependabot weekly updates, actions pinned by commit SHA, minimal workflow permissions, MFA required to publish (`rubygems_mfa_required`).
- **Leaked secrets**: tokens committed by mistake. `gitleaks` runs in the local gates and in CI; `.env` files and RubyGems credentials are never committed.
- **Stale or wrong catalogue data**: the gem trusts the catalogue it is given. It does not check versions against any registry or advisory database, so a plan can propose a version that is vulnerable or unavailable.
- **Security advisories**: the plan does not report known vulnerabilities in the current or proposed versions.
- **Blocking accuracy**: blockers are computed from the lock file only, so a plan can miss an upgrade that a dependency would allow after its own upgrade.

Publishing: releases are git tags; publishing on RubyGems needs an account with MFA, whose credentials are never stored in the repository.

To report a vulnerability, see [SECURITY.md](../SECURITY.md).
