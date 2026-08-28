# Third-Party Notices

The release ZIP redistributes the following third-party components. The module
controller and packaging scripts remain covered by the repository `LICENSE`.

## CLIProxyAPI

- Version: 7.2.144
- Upstream commit: `d36b776c790a4d58027fd4fb434800fb5334bceb`
- Source: https://github.com/router-for-me/CLIProxyAPI/tree/v7.2.144
- Binary asset: `CLIProxyAPI_7.2.144_linux_aarch64.tar.gz`
- Binary SHA-256: `2485871d6b683c6edfd5ab1e9188166628a5e0ccb1ec76f5b1f2e7efb3fc8151`
- License: MIT; see `licenses/CLIProxyAPI-LICENSE`

## GNU C Library for Android/Termux

- Package version: 2.44
- Package: `glibc_2.44_aarch64.deb`
- Package SHA-256: `5392d254e84c436e96783bcb6ffffe429d6b24c7ad00490f23f06f66c4769fb6`
- Package repository: https://packages-cf.termux.dev/apt/termux-glibc/
- Android patch/build recipe snapshot:
  https://github.com/termux/glibc-packages/tree/954c6b200aa001088fcc420550b9304dd81229b8/gpkg/glibc
- GNU glibc 2.44 source archive:
  https://ftp.gnu.org/gnu/libc/glibc-2.44.tar.xz
- Source archive SHA-256: `37f600f2bef3c5e8300147059568b2a2e40a7ad6ccc65ce942556d49429cc667`
- License: GNU Lesser General Public License 2.1 or later; see
  `licenses/GLIBC-COPYING.LESSERv2`

Only the dynamic loader and the explicitly listed shared libraries in
`payload-manifest.txt` are copied from the glibc package into the module.

## Alpine CA certificate bundle

- Package: `ca-certificates-bundle-20260611-r0`
- Packaged file: `/etc/ssl/cert.pem`
- File SHA-256: `b8d837841b88bfaa1a0fa827cbca8e2576418dd47c9fc4bb7f1f9d89c83111b9`
- Alpine v3.24 package recipe commit:
  https://gitlab.alpinelinux.org/alpine/aports/-/commit/e41cbd2ae991adfe8df298ba8e8e777e90bd0e03
- Mozilla certificate policy:
  https://www.mozilla.org/en-US/about/governance/policies/security-group/certs/
- Redistributed Mozilla certificate data: MPL 2.0; see
  `licenses/MPL-2.0`.
- Alpine package metadata also lists MIT for package utilities that are not
  redistributed in this module.
