# CLIProxyAPI Magisk Module Changelog

## v1.2.0 — 2026-08-27

- Added an Alpine ARM64 release builder that downloads checksum-pinned
  CLIProxyAPI and Android-patched glibc inputs without requiring Termux
  packages or `glibc-runner`.
- Updated the bundled plugin-capable core to CLIProxyAPI `7.2.144`, retaining
  its verified `GLIBC_2.17` baseline.
- Bundled the minimal runtime set from Android-patched glibc `2.44` and
  preflighted it through `ld-linux-aarch64.so.1` directly.
- Switched the default outbound trust bundle to Alpine's
  `/etc/ssl/cert.pem` and added pinned source and third-party license
  provenance to release ZIPs.
- Hardened builds with HTTPS-only downloads, SHA-256 checks, AArch64/ELF and
  dependency validation, secret/private-key rejection, and deterministic ZIP
  metadata.
- Mark non-locked local/runtime builds as explicit `_UNATTESTED` development
  artifacts and normalize staged file modes for reproducible ZIP metadata.
- Hardened installs and `cpactl` lifecycle operations with one root-owned lock
  outside the purge tree, strict update archive allowlisting, unprivileged
  candidate preflights, legacy-controller quarantine, daemon lock-FD isolation,
  safe same-version no-ops, content-addressed atomic release publication,
  rollback, and refreshed provenance.

## v1.1.0 — 2026-07-16

- Stop bundling CLIProxyAPI plugins in the module ZIP.
- Create persistent `/data/local/cli-proxy-api/plugins/linux/arm64` paths owned
  by the core UID so CLIProxyAPI Store/runtime can install plugins there.
- Allow zero or multiple runtime-installed plugins; the module no longer
  requires `codex-token-usage` or a plugin dashboard to start.
- Preserve the persistent plugin directory across core updates and backups.
- Migrate an existing release-local plugin directory and `plugins.dir` during
  module installation, with a config backup before the path change.
- Package the current module core baseline CLIProxyAPI `7.2.80` without a
  plugin payload.

## v1.0.1 — 2026-07-16

- Release the module fixes as a distinguishable patch version.
- Make `cpactl stop` release the module-owned listener before reporting
  success; `restart` and `update-core` now stop before starting again.
- Keep foreign listeners untouched and fail closed when the configured port is
  still occupied by another process.
- Remove the fixed checksum entry for plugin `.so` files while retaining core,
  glibc, CA, runtime metadata, plugin-count, and dashboard health checks.
- Build this release from the module runtime baseline CLIProxyAPI `7.2.80`
  with `codex-token-usage` `0.1.30`.
