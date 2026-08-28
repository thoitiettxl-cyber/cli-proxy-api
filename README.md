# CLIProxyAPI Standalone Module

This repository builds a complete Magisk-format ZIP for ARM64 Android. The ZIP
bundles the plugin-capable CLIProxyAPI Linux core, a minimal Android-patched
glibc runtime, and Alpine's CA bundle. Plugins are installed later by
CLIProxyAPI Store/runtime into the persistent
`/data/local/cli-proxy-api/plugins` directory; no plugin `.so` is bundled in
the ZIP. The ZIP does not contain `config.yaml`, API keys, OAuth account files,
plugin databases, or TLS private keys.

Current release: `v1.2.0` — see [CHANGELOG.md](CHANGELOG.md).

## Build on Alpine ARM64

The default build runs from an AArch64 Alpine environment. Termux may be used as
a terminal, but no Termux package installation or `glibc-runner`/`grun` command
is required.

Required commands:

```text
bash ar curl find grep readelf rg sed sha256sum sort tar touch unzip zip
```

Build from the repository root:

```sh
./build.sh
```

The builder reads [sources.lock](sources.lock), downloads missing inputs into
ignored `dist/cache/`, and verifies their pinned SHA-256 values before
extraction.

Before each module release, refresh the tracked core entry to the current
upstream CLIProxyAPI release and verify its regular plugin-capable ARM64 asset
plus checksum. Individual builds never follow a mutable `latest` URL: the
reviewed release remains pinned so the resulting ZIP can be reproduced.

The default inputs are:

- plugin-capable `CLIProxyAPI_7.2.144_linux_aarch64.tar.gz`, built against a
  `GLIBC_2.17` baseline;
- Android-patched Termux glibc `2.44` for AArch64, extracted without installing
  it into either Alpine or Termux;
- Alpine `ca-certificates-bundle-20260611-r0` at `/etc/ssl/cert.pem`, with
  its bundle checksum pinned as part of the release inputs.

CLIProxyAPI is preflighted by invoking the extracted
`ld-linux-aarch64.so.1` directly with `--library-path`; Alpine musl and Android
Bionic do not load the core themselves.

For a deliberate development-only local-input build, opt into unattested
inputs and provide both paths:

```sh
CPA_ALLOW_UNATTESTED_INPUTS=1 \
CPA_BINARY=/path/to/cli-proxy-api \
GLIBC_LIB_DIR=/path/to/glibc/lib \
./build.sh
```

To repackage an existing module runtime, set:

```sh
CPA_ALLOW_UNATTESTED_INPUTS=1 \
CPA_RUNTIME_DIR=/data/local/cli-proxy-api/current \
./build.sh
```

Local/runtime input builds print a provenance warning, omit locked-source
attestation, and use an `_UNATTESTED.zip` filename so they cannot be mistaken
for official releases. A `CA_FILE` whose content does not match the pinned
Alpine bundle also requires the same explicit unattested opt-in. To update
official sources, review and edit the tracked `sources.lock` instead of
supplying a replacement lock file.

Generated files are placed under ignored `dist/`:

```text
dist/CLIProxyAPI_Magisk_v1.2.0.zip
dist/CLIProxyAPI_Magisk_v1.2.0.zip.sha256
```

Third-party source, checksum, and license information is recorded in
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

## Configure after installation

If no config already exists, the installer writes
`/data/local/cli-proxy-api/config/config.yaml.example`. Copy it to
`/data/local/cli-proxy-api/config/config.yaml`, edit the copy, and ensure the
resulting state paths are:

```text
/data/local/cli-proxy-api/config/config.yaml
/data/local/cli-proxy-api/auth/
/data/local/cli-proxy-api/plugins/
/data/local/cli-proxy-api/data/codex-token-usage/
```

Required config replacements:

```yaml
host: "127.0.0.1"
port: 8317
auth-dir: "/data/local/cli-proxy-api/auth"
plugins:
  enabled: true
  dir: "/data/local/cli-proxy-api/plugins"
remote-management:
  allow-remote: false
```

Then run as root:

```sh
cpactl doctor
cpactl start
cpactl status
```

`cpactl stop` waits for the module-owned listener to leave port `8317` and
force-kills only matching module core processes. It never kills a foreign
service listener. When `update-core` finds the service running, it stops the
old core, promotes the checksum-verified candidate, and starts it again;
failures roll back to the previous release.

Install, start, stop, restart, `update-core`, and `purge-data` are serialized by
the root-owned `/data/local/cli-proxy-api.lifecycle.lock`; watchdog retries do
not interrupt an active lifecycle transaction.
Upgrades from v1.1 temporarily quarantine its controller, reject active legacy
lifecycle commands or unresolved update workspaces, stop the old core, and
then acquire its legacy runtime lock. The daemon child closes inherited lock
descriptors before exec so long-running cores cannot retain lifecycle locks.
Controller version checks and downloaded update candidates run as the
unprivileged core identity by default; `allow-root-core` is the explicit
operator opt-in for root execution.

Ordinary uninstall preserves `/data/local/cli-proxy-api`. Destructive cleanup
requires `cpactl purge-data --yes`.
