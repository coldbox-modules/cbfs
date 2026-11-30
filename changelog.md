# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

* * *

## [Unreleased]

### Fixed

- BOX-184 - `temporaryURL()` now works against S3-compatible endpoints that do not support virtual-host addressing (IP addresses, `minio:9000`, SeaweedFS). The bundled `s3sdk` `getAuthenticatedURL()` always built a virtual-host-style host and signed the bare object key, producing unresolvable URLs and `SignatureDoesNotMatch` responses under the default `urlStyle = "path"`. Presigned URLs now honour `urlStyle` for both the host and the signed path.
- BOX-193 - S3 disks with a configured `path` no longer apply the disk path twice in `move()`, `copyDirectory()`, and recursive `deleteDirectory()`. `move()` resolved the source ACL from an already-built key (producing a doubled prefix and a 404 for the ACL lookup, surfaced on Lucee), then routed the built key back through `delete()` and never deleted the source. `copyDirectory()` passed built keys into `buildPath()`/`visibility()`, and the `deleteDirectory()` recursion handed full keys back to itself. All key construction now applies the disk path exactly once.

### Changed

- BOX-193 - The bundled `s3sdk` `s3Request()` now determines request failures from the HTTP status code instead of the engine-supplied `errorDetail`. Engines that leave `errorDetail` empty on failed requests previously made 404s look like successes, so callers could silently proceed with empty responses. `HEAD` 404s remain non-errors so `objectExists()` still works.

## [1.2.1] - 2026-10-28

### Fixed

- Fixed Coldbox 7 compatibility issues

## [1.2.0] - 2026-09-15

### Added

- BoxLang certification
- Github Actions updates
- AI Agent integrations
- Adobe 2025

### Changed

- Issue #40 - `createFromFile` now returns a file object of the created file
- Issue #41 - `upload` now returns a file object of the uploaded file
- Dropped old cfml engines
- Visibility of s3 tests to private due to new security updates and requirements in AWS S3

### Fixed

- Fixed S3 directory existence checks for explicit folder marker objects
- Fixed Adobe ColdFusion S3 binary downloads by removing an unnecessary byte-write operation

## [1.1.4] - 2024-09-22

### Fixed

- Issue #49 - Fix windows pathing issues when the disk path is relative or mapped

## [1.1.2] - 2023-05-18

### Fixed

- Fixes an issue where temporary URLs would generate incorrect URLs for AWS

## [1.1.1] - 2023-05-12

### Fixed

- Fixes an issue where `createFromFile` would not clear the existence check cache
- Fixes an incorrect source assigment and method signature for the File object `createFromFile` method

### Added

- Adds the force argument to the File exists method for correct disk pass-through
- Adds the `name` method to the File object

## [1.1.0] - 2023-05-01

### Added

- New Github actions
- ColdBox 7 Auto-Testing
- Added url(), temporaryURL(), and download() methods to the File object.

## [1.0.3] => 2023-03-15

### Fixed

- Fix for Adobe S3 request returning ByteArrayOutputStream
- Fix ROOT folder issues with S3
- Fix when referencing root folder
- Fix calling temporaryURL() on s3 provider
- Throw error if the source does not exist in S3 Provider

## [1.1.0] => 2023-03-31

### Added

- Ability to pass response headers to temporaryURL() when using S3 provider.

## [1.0.2] => 2023-01-03

### Fixed

- Fixes an issue where Lucee would not retrieve the correct binary contents of a file
- Ensures explicity content types are sent with the S3 put headers

## [1.0.1] => 2022-DEC-29

### Fixed

- Issue #35 - JSON/JS/XML files being returned as binary

## [1.0.0] => 2022-NOV-24

- First iteration of this module

[unreleased]: https://github.com/coldbox-modules/cbfs/compare/v1.2.1...HEAD
[1.2.1]: https://github.com/coldbox-modules/cbfs/compare/v1.2.1...v1.2.1
[1.2.0]: https://github.com/coldbox-modules/cbfs/compare/v1.1.4...v1.2.0

\[]: <https://github.com/coldbox-modules/cbfs/compare/v1.1.4...v>

[1.1.4]: https://github.com/coldbox-modules/cbfs/compare/v1.1.4...v1.1.4
[1.1.2]: https://github.com/coldbox-modules/cbfs/compare/v1.1.1...v1.1.2
[1.1.1]: https://github.com/coldbox-modules/cbfs/compare/v1.1.0...v1.1.1
[1.1.0]: https://github.com/coldbox-modules/cbfs/compare/f76a3372a803a53759c6f707e740b26aab71dcc3...v1.1.0
