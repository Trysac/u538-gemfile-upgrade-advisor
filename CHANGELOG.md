# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project
adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- Add the Gemfile upgrade advisor: `UpgradeAdvisor.plan`, risk-ordered plan with version jumps, blocked gems, exact-constraint groups, changelog notes, a local JSON catalogue and the `rake upgrade:plan[Gemfile.lock,catalogue.json]` task.
- Initial project structure from the factory utility template.
