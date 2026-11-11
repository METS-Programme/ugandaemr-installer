# Implementation plan and release gates

## Phase A — Source foundation (delivered in this archive)
- NSIS Modern UI with mode selection
- Core PowerShell scripts and offline packaging manifest
- Basic CI PowerShell syntax validation

## Phase B — Fresh install acceptance (not yet delivered)
- Supply signed-off offline payloads
- Smoke-test NSIS compilation with Windows NSIS 3.x
- Validate Windows service registration and application data path
- Add robust detection of other MySQL/Tomcat services and ports
- Implement database initialization as supported by the 5.1.0 release
- Verify application loads and completes OpenMRS startup with test data

## Phase C — Upgrade safety (not yet delivered)
- Inventory existing 2.x/3.x/4.x/5.x installs and their OpenMRS/platform versions
- Document separate MySQL 5.x to 8.0 migrations with recovery tests
- Produce version-specific supported upgrade graph
- Validate restorable backups in disposable MySQL before mutating databases
- Test interrupted operations and Windows reboot scenarios
- Implement repair/resume without destructive cleanup

## Phase D — Release engineering (not yet delivered)
- Acquire dependencies from verified sources and pin SHA256 in trusted checked-in lockfile
- Add CI compile/release pipeline with private/offline dependency staging
- Add authenticode signing and installer verification
- Build Windows VM acceptance matrix and release documentation
- Produce checksum and SBOM; tag immutable release

## Acceptance criterion
No production release until fresh install works fully offline, upgrade matrices pass, backups are proven restorable, and an interrupted installation recovers safely.
