#!/usr/bin/env bash

set -euo pipefail
umask 022

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
if [ "${CPA_SOURCES_LOCK+x}" = x ]; then
  echo "custom source locks are not supported; edit the tracked sources.lock" >&2
  exit 1
fi
LOCK_FILE=$ROOT/sources.lock
[ -f "$LOCK_FILE" ] || { echo "missing sources lock: $LOCK_FILE" >&2; exit 1; }
# shellcheck disable=SC1090
. "$LOCK_FILE"

: "${LOCK_CPA_VERSION:?missing LOCK_CPA_VERSION}"
: "${LOCK_CPA_ARCHIVE:?missing LOCK_CPA_ARCHIVE}"
: "${LOCK_CPA_URL:?missing LOCK_CPA_URL}"
: "${LOCK_CPA_SHA256:?missing LOCK_CPA_SHA256}"
: "${LOCK_CPA_MAX_GLIBC:?missing LOCK_CPA_MAX_GLIBC}"
: "${LOCK_GLIBC_VERSION:?missing LOCK_GLIBC_VERSION}"
: "${LOCK_GLIBC_PACKAGE:?missing LOCK_GLIBC_PACKAGE}"
: "${LOCK_GLIBC_URL:?missing LOCK_GLIBC_URL}"
: "${LOCK_GLIBC_SHA256:?missing LOCK_GLIBC_SHA256}"
: "${LOCK_CA_PACKAGE:?missing LOCK_CA_PACKAGE}"
: "${LOCK_CA_APORTS_COMMIT:?missing LOCK_CA_APORTS_COMMIT}"
: "${LOCK_CA_FILE:?missing LOCK_CA_FILE}"
: "${LOCK_CA_SHA256:?missing LOCK_CA_SHA256}"

CA_FILE=${CA_FILE:-$LOCK_CA_FILE}
OUT_DIR=${CPA_MODULE_OUT_DIR:-$ROOT/dist}
case "$OUT_DIR" in
  /*) ;;
  *) OUT_DIR=$ROOT/$OUT_DIR ;;
esac
CACHE_DIR=${CPA_BUILD_CACHE_DIR:-$OUT_DIR/cache}
case "$CACHE_DIR" in
  /*) ;;
  *) CACHE_DIR=$ROOT/$CACHE_DIR ;;
esac
TMP_BASE=${TMPDIR:-/tmp}
ZIP_TIMESTAMP=${CPA_ZIP_TIMESTAMP:-202608270000}
CPA_RUNTIME_DIR=${CPA_RUNTIME_DIR:-}
CPA_BINARY=${CPA_BINARY:-}
GLIBC_LIB_DIR=${GLIBC_LIB_DIR:-}
ALLOW_UNATTESTED=${CPA_ALLOW_UNATTESTED_INPUTS:-0}

fail() {
  echo "build failed: $*" >&2
  exit 1
}

for command in ar curl find grep readelf rg sed sha256sum sort tar touch unzip zip; do
  command -v "$command" >/dev/null 2>&1 || fail "missing Alpine build command: $command"
done

[ -f "$CA_FILE" ] || fail "missing Alpine CA bundle: $CA_FILE"
ca_sha256=$(sha256sum "$CA_FILE")
ca_sha256=${ca_sha256%% *}
if [ "$ca_sha256" = "$LOCK_CA_SHA256" ]; then
  ca_version=$LOCK_CA_PACKAGE
elif [ "$CA_FILE" = "$LOCK_CA_FILE" ]; then
  fail "default Alpine CA bundle does not match sources.lock"
else
  ca_version=external
  printf 'WARNING: CA_FILE is not the checksum-pinned Alpine CA bundle.\n' >&2
fi
mkdir -p "$OUT_DIR" "$CACHE_DIR"

work=$(mktemp -d "$TMP_BASE/cpa-module-build.XXXXXX")
download_part=
cleanup() {
  [ -z "$download_part" ] || rm -f "$download_part"
  rm -rf "$work"
}
trap cleanup EXIT HUP INT TERM

verify_sha256() {
  file=$1
  expected=$2
  actual=$(sha256sum "$file")
  actual=${actual%% *}
  [ "$actual" = "$expected" ]
}

fetch_locked() {
  target=$1
  url=$2
  expected=$3
  case "$url" in
    https://*) ;;
    *) fail "source URL must use HTTPS: $url" ;;
  esac
  if [ -f "$target" ]; then
    verify_sha256 "$target" "$expected" || fail "cached source checksum mismatch: $target"
    printf 'Using cached source: %s\n' "$target"
    return 0
  fi
  download_part=$target.part.$$
  rm -f "$download_part"
  if ! curl -fL --proto '=https' --tlsv1.2 --connect-timeout 15 \
    --max-time 300 --retry 3 --retry-delay 2 --output "$download_part" "$url"; then
    rm -f "$download_part"
    download_part=
    fail "unable to download: $url"
  fi
  if ! verify_sha256 "$download_part" "$expected"; then
    rm -f "$download_part"
    download_part=
    fail "downloaded source checksum mismatch: $url"
  fi
  mv "$download_part" "$target"
  download_part=
  printf 'Downloaded and verified: %s\n' "$target"
}

input_mode=locked
if [ -n "$CPA_RUNTIME_DIR" ]; then
  [ -n "$CPA_BINARY" ] || CPA_BINARY=$CPA_RUNTIME_DIR/bin/cli-proxy-api
  [ -n "$GLIBC_LIB_DIR" ] || GLIBC_LIB_DIR=$CPA_RUNTIME_DIR/lib
  input_mode=runtime
elif [ -n "$CPA_BINARY" ] || [ -n "$GLIBC_LIB_DIR" ]; then
  [ -n "$CPA_BINARY" ] && [ -n "$GLIBC_LIB_DIR" ] || \
    fail "CPA_BINARY and GLIBC_LIB_DIR must be supplied together"
  input_mode=local
else
  cpa_archive=$CACHE_DIR/$LOCK_CPA_ARCHIVE
  glibc_package=$CACHE_DIR/$LOCK_GLIBC_PACKAGE
  fetch_locked "$cpa_archive" "$LOCK_CPA_URL" "$LOCK_CPA_SHA256"
  fetch_locked "$glibc_package" "$LOCK_GLIBC_URL" "$LOCK_GLIBC_SHA256"

  cpa_extract=$work/cpa
  mkdir -p "$cpa_extract"
  tar -tzf "$cpa_archive" >"$work/cpa-members"
  core_members=0
  while IFS= read -r member; do
    case "$member" in
      ''|/*|..|../*|*/../*|*/..) fail "unsafe CLIProxyAPI archive member: $member" ;;
    esac
    [ "$member" != cli-proxy-api ] || core_members=$((core_members + 1))
  done <"$work/cpa-members"
  [ "$core_members" -eq 1 ] || fail "CLIProxyAPI archive must contain one root-level cli-proxy-api"
  tar -o --no-same-permissions -xzf "$cpa_archive" \
    -C "$cpa_extract" cli-proxy-api
  CPA_BINARY=$cpa_extract/cli-proxy-api
  [ -f "$CPA_BINARY" ] && [ ! -L "$CPA_BINARY" ] || fail "extracted core is not a regular file"
  chmod 0755 "$CPA_BINARY"

  deb_extract=$work/deb
  control_extract=$work/control
  GLIBC_LIB_DIR=$work/glibc-lib
  mkdir -p "$deb_extract" "$control_extract" "$GLIBC_LIB_DIR"
  ar t "$glibc_package" >"$work/deb-members"
  grep -Fxq debian-binary "$work/deb-members" || fail "glibc package is missing debian-binary"
  grep -Fxq control.tar.xz "$work/deb-members" || fail "glibc package is missing control.tar.xz"
  grep -Fxq data.tar.xz "$work/deb-members" || fail "glibc package is missing data.tar.xz"
  ar x --output="$deb_extract" "$glibc_package" control.tar.xz data.tar.xz
  tar -o --no-same-permissions -xJf "$deb_extract/control.tar.xz" \
    -C "$control_extract" ./control
  grep -Fxq 'Package: glibc' "$control_extract/control" || fail "unexpected glibc package name"
  grep -Fxq 'Architecture: aarch64' "$control_extract/control" || fail "glibc package is not AArch64"
  grep -Fxq "Version: $LOCK_GLIBC_VERSION" "$control_extract/control" || fail "unexpected glibc package version"

  : >"$work/glibc-members"
  for library in ld-linux-aarch64.so.1 libc.so.6 libdl.so.2 libresolv.so.2 libpthread.so.0; do
    printf './data/data/com.termux/files/usr/glibc/lib/%s\n' "$library" >>"$work/glibc-members"
  done
  tar -tJf "$deb_extract/data.tar.xz" -T "$work/glibc-members" >/dev/null || \
    fail "glibc package is missing required runtime libraries"
  tar -o --no-same-permissions --no-recursion --strip-components=8 \
    -xJf "$deb_extract/data.tar.xz" -C "$GLIBC_LIB_DIR" -T "$work/glibc-members"
fi

if [ "$ca_version" = external ]; then
  case "$input_mode" in
    locked) input_mode=custom-ca ;;
  esac
fi

if [ "$input_mode" != locked ] && [ "$ALLOW_UNATTESTED" != 1 ]; then
  fail "non-default inputs require CPA_ALLOW_UNATTESTED_INPUTS=1"
fi

for file in "$CPA_BINARY" "$GLIBC_LIB_DIR/ld-linux-aarch64.so.1" \
  "$GLIBC_LIB_DIR/libc.so.6" "$GLIBC_LIB_DIR/libdl.so.2" \
  "$GLIBC_LIB_DIR/libresolv.so.2" "$GLIBC_LIB_DIR/libpthread.so.0"; do
  [ -f "$file" ] || fail "missing payload file: $file"
done

readelf -h "$CPA_BINARY" >"$work/core-elf-header"
grep -Eq 'Class:[[:space:]]+ELF64' "$work/core-elf-header" || fail "core is not ELF64"
grep -Eq 'Machine:[[:space:]]+AArch64' "$work/core-elf-header" || fail "core is not AArch64"
readelf -l "$CPA_BINARY" >"$work/core-program-headers"
grep -Fq '/lib/ld-linux-aarch64.so.1' "$work/core-program-headers" || fail "unexpected core interpreter"

allowed_libs='^(libc\.so\.6|libdl\.so\.2|libresolv\.so\.2|libpthread\.so\.0)$'
readelf -d "$CPA_BINARY" >"$work/core-dynamic"
sed -n 's/.*Shared library: \[\([^]]*\)\].*/\1/p' "$work/core-dynamic" >"$work/core-needed"
[ -s "$work/core-needed" ] || fail "core has no declared shared-library dependencies"
while IFS= read -r needed; do
  grep -Eq "$allowed_libs" <<<"$needed" || fail "unapproved core dependency: $needed"
  [ -f "$GLIBC_LIB_DIR/$needed" ] || fail "unresolved core dependency: $needed"
done <"$work/core-needed"

readelf --version-info "$CPA_BINARY" >"$work/core-version-info"
sed -n 's/.*Name: GLIBC_\([0-9.]*\).*/\1/p' "$work/core-version-info" |
  sort -Vu >"$work/core-glibc-versions"
max_core_glibc=$(tail -1 "$work/core-glibc-versions")
[ -n "$max_core_glibc" ] || fail "unable to determine core GLIBC baseline"
max_allowed=$(printf '%s\n%s\n' "$LOCK_CPA_MAX_GLIBC" "$max_core_glibc" | sort -V | tail -1)
[ "$max_allowed" = "$LOCK_CPA_MAX_GLIBC" ] || \
  fail "core requires GLIBC_$max_core_glibc, maximum allowed is GLIBC_$LOCK_CPA_MAX_GLIBC"

loader=$GLIBC_LIB_DIR/ld-linux-aarch64.so.1
elf_index=0
for elf in "$loader" "$GLIBC_LIB_DIR/libc.so.6" "$GLIBC_LIB_DIR/libdl.so.2" \
  "$GLIBC_LIB_DIR/libresolv.so.2" "$GLIBC_LIB_DIR/libpthread.so.0"; do
  elf_index=$((elf_index + 1))
  readelf -h "$elf" >"$work/glibc-elf-header-$elf_index"
  grep -Eq 'Machine:[[:space:]]+AArch64' "$work/glibc-elf-header-$elf_index" || \
    fail "non-AArch64 glibc payload: $elf"
done
loader_list=$({ "$loader" --library-path "$GLIBC_LIB_DIR" --list "$CPA_BINARY" 2>&1; } || true)
[ -n "$loader_list" ] || fail "glibc loader dependency preflight produced no output"
grep -Fq 'not found' <<<"$loader_list" && fail "glibc loader reported an unresolved dependency"

version_output=$({ "$loader" --library-path "$GLIBC_LIB_DIR" "$CPA_BINARY" --version 2>&1; } || true)
version_line=$(sed -n '/^CLIProxyAPI Version:/p' <<<"$version_output" | head -1)
core_version=$(sed -n 's/^CLIProxyAPI Version: \([^,]*\).*/\1/p' <<<"$version_line")
[ -n "$core_version" ] || fail "unable to read core version with bundled glibc loader"
case "$input_mode" in
  locked|custom-ca)
    [ "$core_version" = "$LOCK_CPA_VERSION" ] || \
      fail "core version $core_version does not match selected version $LOCK_CPA_VERSION"
    glibc_version=$LOCK_GLIBC_VERSION
    ;;
  *) glibc_version=external ;;
esac
if [ "$input_mode" != locked ]; then
  printf 'WARNING: building from %s inputs; official release provenance does not attest to this payload.\n' "$input_mode" >&2
fi

module_version=$(sed -n 's/^version=//p' "$ROOT/module.prop")
[ -n "$module_version" ] || fail "module version is missing"
release_id="module-${module_version#v}-core-$core_version"
stage=$work/stage
mkdir -p "$stage"

for path in LICENSE module.prop customize.sh service.sh action.sh uninstall.sh \
  config.example.yaml payload-manifest.txt META-INF system scripts; do
  cp -a "$ROOT/$path" "$stage/"
done
cp -a "$ROOT/licenses" "$stage/"
if [ "$input_mode" = locked ]; then
  cp -a "$ROOT/THIRD_PARTY_NOTICES.md" "$stage/"
  cp -p "$LOCK_FILE" "$stage/sources.lock"
else
  printf 'UNATTESTED DEVELOPMENT BUILD\n\nOne or more release inputs or provenance sources were customized.\nTheir origin, licensing, and source correspondence are not attested by this package.\nKnown license texts are included for reference but may not cover customized inputs; preserve all upstream notices.\nDo not publish this archive as an official release.\n' \
    >"$stage/UNATTESTED_INPUTS.txt"
fi

mkdir -p "$stage/payload/bin" "$stage/payload/lib" "$stage/payload/ca"
cp -p "$CPA_BINARY" "$stage/payload/bin/cli-proxy-api"
for library in ld-linux-aarch64.so.1 libc.so.6 libdl.so.2 libresolv.so.2 libpthread.so.0; do
  cp -L -p "$GLIBC_LIB_DIR/$library" "$stage/payload/lib/$library"
done
cp -p "$CA_FILE" "$stage/payload/ca/cert.pem"

printf 'release_id=%s\ncore_version=%s\nmodule_version=%s\nglibc_version=%s\nglibc_baseline=%s\nca_bundle=%s\nca_sha256=%s\nbuild_input=%s\n' \
  "$release_id" "$core_version" "$module_version" "$glibc_version" \
  "$max_core_glibc" "$ca_version" "$ca_sha256" "$input_mode" \
  >"$stage/payload/runtime.version"

(
  cd "$stage/payload"
  find . -type f ! -name checksums.sha256 -print | LC_ALL=C sort | while read -r path; do
    sha256sum "${path#./}"
  done >checksums.sha256
  sha256sum -c checksums.sha256 >/dev/null
)

find "$stage" -type d -exec chmod 0755 {} \;
find "$stage" -type f -exec chmod 0644 {} \;
chmod 0755 "$stage/META-INF/com/google/android/update-binary" \
  "$stage/customize.sh" "$stage/service.sh" "$stage/action.sh" \
  "$stage/uninstall.sh" "$stage/scripts/cpactl" "$stage/system/bin/cpactl" \
  "$stage/payload/bin/cli-proxy-api" "$stage/payload/lib/ld-linux-aarch64.so.1"
find "$stage/payload/lib" -type f -exec chmod 0755 {} \;

if find "$stage" -type f \( -name config.yaml -o -name '*.json' -o -name '*.key' \) | grep -q .; then
  fail "refusing to package config, auth JSON, or private-key files"
fi
if rg -l '/data/data/com.termux/files/home/\.cli-proxy-api|CLIPROXYAPI_API_KEY=|BEGIN [A-Z ]*PRIVATE KEY' \
  "$stage" >/dev/null; then
  fail "refusing to package credential paths, API keys, or private keys"
fi
if find "$stage/payload/lib" -type l | grep -q .; then
  fail "refusing to package glibc symlinks"
fi

archive_qualifier=
[ "$input_mode" = locked ] || archive_qualifier=_UNATTESTED
archive=$OUT_DIR/CLIProxyAPI_Magisk_${module_version}${archive_qualifier}.zip
rm -f "$archive" "$archive.sha256"
find "$stage" -exec touch -t "$ZIP_TIMESTAMP" {} +
(
  cd "$stage"
  find . -mindepth 1 -print | LC_ALL=C sort | zip -qX "$archive" -@
)
unzip -tq "$archive" >/dev/null
(
  cd "$OUT_DIR"
  sha256sum "$(basename "$archive")" >"$(basename "$archive").sha256"
  sha256sum -c "$(basename "$archive").sha256" >/dev/null
)

printf 'Built: %s\n' "$archive"
printf 'Core: %s\n' "$version_line"
printf 'GLIBC: %s (core baseline GLIBC_%s)\n' "$glibc_version" "$max_core_glibc"
printf 'CA: %s\n' "$CA_FILE"
printf 'Plugins: installed at runtime under /data/local/cli-proxy-api/plugins\n'
cat "$archive.sha256"
