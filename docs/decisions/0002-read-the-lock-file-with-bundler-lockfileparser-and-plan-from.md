# Read the lock file with Bundler::LockfileParser and plan from a local catalogue

Status: accepted (generated, pending human review)

## Context

The advisor must understand Gemfile.lock reliably, make no network call and give the same bytes on every run, while staying small and dependency-free apart from Rake for the task.

## Decision

Parse the lock file with Bundler's own LockfileParser (part of Ruby), read available versions only from a validated local JSON catalogue, treat gems joined by exact constraints as one step through union-find, score risk from a single WEIGHTS constant, and sort steps by risk then name. The Rake task lives in lib/ so it does not need a Rakefile outside the allowed paths.

## Consequences

No custom lock file parser to maintain and no network access. Results are deterministic and explainable through listed risk parts. The user must produce the catalogue, and git/path gems are only listed as not analysed. Lock files with PATH sources need Bundler to find a root.
