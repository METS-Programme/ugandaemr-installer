# UgandaEMR 5.1.0 offline NSIS installer (development prototype)

This is a **new, independent source implementation** intended to be merged into `METS-Programme/ugandaemr-installer` after review. It does not alter the original repository. It is **not production-ready** and has not been compiled or tested on Windows.

## Capabilities in this starter build

- Windows x64 NSIS wizard (fresh / managed upgrade)
- Bundled Java, MySQL, Tomcat, and `openmrs.war` from offline payload ZIPs
- Isolated MySQL / Tomcat Windows services and paths
- Local MySQL initialization with generated credentials and restricted configuration ACLs
- HTTP startup readiness check
- Backup with SHA-256 manifest prior to same-version managed WAR updates
- Legacy installations and cross-version database migrations fail **closed**

## Prepare the offline release payload

Place vetted, Windows x64 artifacts under:

```
payload/java/jdk.zip              # JDK 17 Windows x64 ZIP, with bin/java.exe inside
payload/mysql/mysql.zip          # MySQL 8.0 Windows x64 ZIP, with bin/mysqld.exe
payload/tomcat/tomcat.zip        # Tomcat 9 Windows x64 Windows-service ZIP (service.bat + tomcat9.exe)
payload/ugandaemr/openmrs.war    # Verified complete UgandaEMR 5.1.0 distribution WAR
```

**Important:** a bare UgandaEMR OMOD is not a full OpenMRS distribution. Confirm application modules, frontend assets, runtime properties and initialization requirements in the signed-off 5.1.0 release. This prototype does not automatically bundle modules outside the WAR.

The payload files are excluded from source control. The CI workflow currently validates scripts only; full NSIS compilation requires injecting approved payload artifacts.

## Build on a Windows x64 build workstation

1. Install NSIS 3.x with the standard Modern UI / nsDialogs plugins.
2. Place vetted and hash-verified offline ZIP/WAR payloads in paths above.
3. Run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Build-Installer.ps1
```

The build script creates `dist/UgandaEMR-5.1.0-Setup-x64.exe` and a build-time payload manifest. Payload verification and signing must be added prior to distribution.

## Critical limitations before production

1. The system has not been validated with real UgandaEMR 5.1.0 binaries. Exact MySQL, Tomcat and Java versions must be pinned, scanned, licensed and acceptance-tested.
2. MySQL/Tomcat services and OpenMRS initialization are unverified on clean Windows 10/11/Server. OpenMRS database schema and metadata initialization may need a separate supported setup path. The current `auto_update_database=false` is intentionally conservative; do not enable migrations until reviewed.
3. Same-version managed updates are the ONLY currently enabled upgrades. Previous UgandaEMR 2.x/3.x/4.x and older MySQL installations are blocked. Add an audited per-version compatibility and database migration matrix before enabling these paths.
4. Backups are checked for exit status, nontrivial size and SHA-256; **database restoration validation against a disposable MySQL instance is still required**. A digest does not prove logical recoverability.
5. The Tomcat service must be configured to use the bundled Java runtime and persistent OpenMRS data directory. Windows service configuration may vary by distribution and needs lab validation.
6. Application readiness currently checks HTTP only. Add functional login/version/database/module health checks.
7. Failure during fresh installation can leave a partially provisioned private service. No destructive cleanup is automatically run, by design. Manual recovery and idempotent repair mode are still needed.
8. The installer writes credentials only in restricted local configuration files but generates one temporary SQL file for bootstrap; review exposure and cleanup requirements on target Windows systems.
9. Actual upgrade rollback of database schema is not implemented. The update process deliberately does not restore SQL automatically.
10. Install paths, backup locations and service ports are fixed defaults in this prototype; implement wizard options and environment detection prior to production.

## Safety

Never run a prototype installer against a production EMR or an existing clinical database. Validate exclusively with disposable Windows virtual machines and synthetic data.
