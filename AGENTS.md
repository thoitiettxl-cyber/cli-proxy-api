# Repository Agent Guide

## Scope and Map

- `build.sh` is the Alpine ARM64 Bash packaging entry point. Its default build
  downloads checksum-pinned CLIProxyAPI and Android-patched glibc inputs from
  `sources.lock`, then packages Alpine's CA bundle; payload binaries are not
  tracked here. Custom CA bundles and local binary/runtime overrides require
  `CPA_ALLOW_UNATTESTED_INPUTS=1` and emit `_UNATTESTED` artifacts; replacement
  source-lock files are rejected.
- Before each module release, verify the current upstream CLIProxyAPI release
  and update the tracked regular plugin-capable ARM64 asset lock; individual
  builds must never follow a mutable `latest` URL.
- `customize.sh` installs and migrates releases. `service.sh`, `action.sh`, and
  `uninstall.sh` are Android lifecycle hooks. `scripts/cpactl` owns runtime
  lifecycle, and `system/bin/cpactl` is its shim.
- Installer, start/stop/restart, runtime update, and purge transactions share
  the root-owned `/data/local/cli-proxy-api.lifecycle.lock`, which remains
  outside the data tree so purge cannot replace the locked inode.
- Upgrade installation atomically quarantines the old controller, refuses
  active legacy controller processes or unresolved `run/update.*` workspaces,
  stops the old core, then acquires the v1.1 `$DATA_DIR/run/cpa.lock`.
- The lifecycle controller must close inherited lifecycle-lock descriptors in
  the daemon child before execing the long-lived core.
- Core version probes and downloaded update candidates run as the configured
  core UID/GID unless the operator created `allow-root-core`.
- Generated packages belong under ignored `dist/`. Persistent runtime state
  belongs under `/data/local/cli-proxy-api`; installed module files belong
  under `/data/adb/modules/cli_proxy_api`.

## Safety and Verification Boundaries

- Do not run build, install, lifecycle, update, or purge paths as a read-only
  repository check. They write generated or Android runtime state; run them
  only when the task explicitly authorizes that target.
- `cpactl start` uses a live loopback listener as socket readiness, then checks
  the launched identity unless `allow-root-core` exists. `cpactl status` prints
  the HTTP status for `/v1/models`, but its exit status only requires a matching
  process and loopback listener.
- No automated test suite or CI workflow is currently checked in. Re-check the
  tree and report static review, build, Android runtime checks, and external CI
  as separate evidence.
- Ordinary uninstall preserves `/data/local/cli-proxy-api`; only
  `cpactl purge-data --yes` removes it.
