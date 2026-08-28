<!-- pi-continuity-work-document: {"schemaVersion":1,"kind":"execution-plan","workItemId":"e3fbc5d7-a858-4f69-98af-8afd8d7a7602","templateVersion":1} -->

# Execution Plan: Phát hành Alpine builder v1.2.0

Date: 2026-08-27

## Status

Ready for completion

## Outcome

Repository có builder chạy từ Alpine, tải và xác minh nguồn CLIProxyAPI plugin-capable cùng glibc Android ARM64 đã khóa, tạo module ZIP v1.2.0 hoàn chỉnh, cập nhật tài liệu/changelog, rồi commit, push và xuất bản GitHub Release kèm checksum.

## Authority And Context

- Người dùng xác nhận đề xuất Alpine build host và yêu cầu final commit, push, changelog và ZIP release.
- Upstream CLIProxyAPI regular linux_aarch64 artifact hỗ trợ dynamic plugins và được kiểm tra với GLIBC 2.17 baseline.
- Repository public target là thoitiettxl-cyber/cli-proxy-api trên nhánh main.

## Scope

In scope:

- Chuyển build.sh khỏi các giả định Termux/grun sang Alpine.
- Khóa và xác minh nguồn CLIProxyAPI cùng glibc ARM64 Android-compatible.
- Giữ Alpine CA bundle mặc định và tạo ZIP/checksum dưới dist/.
- Cập nhật README, CHANGELOG và module version v1.2.0.
- Chạy static/archive/build validation.
- Commit các thay đổi sản phẩm có chủ đích, push main, tạo tag/release v1.2.0 và upload ZIP/checksum.

Out of scope:

- Không cài hoặc chạy module trên Android.
- Không khởi động/dừng/update/purge CLIProxyAPI runtime.
- Không ship plugin, config, credential, API key hoặc private key.
- Không force-push hoặc sửa lịch sử.

## Constraints

- Không phụ thuộc package đã cài trong Termux.
- Không dùng gcompat hoặc glibc-runner ở runtime.
- Nguồn tải phải HTTPS và khóa SHA-256.
- Giữ thay đổi không liên quan và untracked files ngoài phạm vi.
- Chỉ phát hành sau khi build và kiểm tra archive thành công.

## Approach

- Xác định URL/version/checksum có thể tái lập cho core và glibc.
- Triển khai source lock và Alpine builder với direct glibc loader preflight.
- Cập nhật phiên bản, README và changelog.
- Build ZIP được người dùng cho phép và kiểm tra nội dung/checksum.
- Review diff và chạy validation bắt buộc.
- Stage đúng file, commit Conventional Commit và push main.
- Tạo tag/GitHub Release v1.2.0, upload ZIP/checksum và xác minh trạng thái công khai.

## Risks And Recovery

- Nguồn glibc thay đổi hoặc package layout drift: pin version/hash và fail closed trước staging.
- Build có thể không chứng minh Android runtime: báo rõ runtime validation chưa chạy.
- Nếu push thành công nhưng release thất bại, không rewrite lịch sử; giữ commit/tag và báo trạng thái để retry có kiểm soát.
- Không xóa hoặc ghi đè GitHub Release hiện hữu; kiểm tra trước khi tạo.

## Progress

- [x] Implemented the Alpine-only locked-source builder, release metadata,
  provenance, licensing, and hardened runtime updater.
- [x] Built and validated the v1.2.0 ZIP from both the repository cache and a
  clean download cache; outputs were byte-identical.
- [x] Closed pre-release review findings with a shared external lifecycle
  lock, v1.1 controller quarantine/lock bridge, daemon lock-FD isolation,
  content-addressed install/update publication, unprivileged core probes,
  checked purge, and complete license packaging.
- [x] Committed and pushed the product release, published both GitHub assets,
  downloaded them again, and verified tag, digests, bytes, and ZIP integrity.

## Decisions

- Each module release refreshes `sources.lock` to the then-current regular
  plugin-capable CLIProxyAPI ARM64 release; individual builds never follow a
  mutable `latest` URL. GitHub reported `v7.2.144` as latest on 2026-08-28.
- Only the tracked lock and pinned Alpine CA create an attested release ZIP;
  local/runtime/custom-CA builds require explicit opt-in and use an
  `_UNATTESTED` filename.
- `cpactl update-core` stages downloads in a root-owned workspace, extracts
  only an allowlisted root core member, and marks post-update provenance as a
  runtime update with unknown GLIBC baseline.

Promote lasting product or architecture decisions into repository-owned decision documentation only after authority exists.

## Validation

- `bash -n build.sh` và BusyBox `sh -n` cho Android hooks — passed.
- `git diff --check` — passed.
- Clean-cache Alpine build downloaded and verified both locked sources —
  passed; cached and clean outputs matched byte-for-byte, including across
  different `TZ` values.
- Final ZIP integrity, archive-level checksum, and payload checksums — passed.
- Loader `--list` from the extracted ZIP resolved all core dependencies from
  the bundled glibc directory — passed.
- GitHub release metadata, asset digest, upstream `checksums.txt`, and the
  downloaded plugin-capable `v7.2.144` ARM64 archive hash agreed; the rebuilt
  core retained its `GLIBC_2.17` baseline — passed.
- Static assertions covered shared/legacy lock handoff, lock-before-mutation,
  legacy-controller quarantine, unprivileged probes, same-version no-op,
  content-addressed publication,
  rollback ordering, checked purge, and unattested license inclusion — passed.
- A shell fixture reacquired the lifecycle lock while the spawned daemon child
  remained alive, proving the child-side FD8/FD9 closure — passed.
- Final independent read-only review found no remaining High or Medium blocker
  after the daemon-FD and legacy update/purge race fixes — passed.
- Archive scan found no plugin directory, `config.yaml`, JSON credential,
  `.key`, or private-key payload — passed.
- Final artifact SHA-256 before commit:
  `32912c2430e253afe0367b14ac42c90ced851279604feb9628218b75fe61f69a`.
- Commit `81e2474e5f74286b7359fe3627e7fe14496cde9d` is on `origin/main` and
  tag `v1.2.0` resolves to the same commit — passed.
- Public GitHub Release `v1.2.0` contains the ZIP and checksum sidecar in
  uploaded state. Re-downloaded assets matched the local files byte-for-byte;
  ZIP SHA-256 remained
  `32912c2430e253afe0367b14ac42c90ced851279604feb9628218b75fe61f69a`,
  and `unzip -tq` passed.

## Result

Implementation, commit, push, and public release publication are complete.
GitHub Release:
https://github.com/thoitiettxl-cyber/cli-proxy-api/releases/tag/v1.2.0

The release tag points to commit
`81e2474e5f74286b7359fe3627e7fe14496cde9d`. Both published assets were
downloaded and independently matched against the validated local outputs.
Android installation and live runtime execution were intentionally not
performed.
