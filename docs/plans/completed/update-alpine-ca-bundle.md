<!-- pi-continuity-work-document: {"schemaVersion":1,"kind":"execution-plan","workItemId":"6f0e2314-98eb-40ff-8fb7-685e999c51f5","templateVersion":1} -->

# Execution Plan: Cập nhật CA bundle của Alpine

Date: 2026-08-27

## Status

Ready for completion

## Outcome

Gói CA của Alpine được cập nhật bằng apk, CA bundle hệ thống được tái tạo, và trạng thái sau cập nhật được xác minh mà không tác động Android hoặc runtime module.

## Authority And Context

- Người dùng yêu cầu cập nhật CA của Alpine.
- Môi trường hiện tại là Alpine chroot; không được dùng apk upgrade diện rộng.

## Scope

In scope:

- Làm mới chỉ mục gói Alpine.
- Cập nhật riêng ca-certificates và ca-certificates-bundle.
- Chạy update-ca-certificates và xác minh /etc/ssl/cert.pem.

Out of scope:

- Không build hoặc cài module CLIProxyAPI.
- Không cập nhật toàn bộ hệ thống.
- Không thay đổi Android, KernelSU hoặc networking.

## Constraints

- Chỉ dùng gói Alpine ARM64/musl.
- Không in dữ liệu nhạy cảm.
- Giữ thay đổi hẹp và có thể kiểm chứng.

## Approach

- Ghi nhận phiên bản CA hiện tại.
- Chạy apk update.
- Cập nhật riêng ca-certificates và ca-certificates-bundle.
- Tái tạo CA bundle bằng update-ca-certificates.
- Xác minh phiên bản gói và đường dẫn CA bundle.

## Risks And Recovery

- Trust roots có thể thay đổi theo phiên bản repository. Nếu cần khôi phục, hạ phiên bản gói trước nếu còn trong cache/repository rồi chạy lại update-ca-certificates.

## Progress

- [x] Refreshed Alpine package indexes with `apk update`.
- [x] Ran a targeted upgrade for `ca-certificates` and `ca-certificates-bundle`; both were already current at `20260611-r0`.
- [x] Rebuilt the system CA bundle with `update-ca-certificates`.
- [x] Verified `/etc/ssl/cert.pem` resolves to the regenerated `/etc/ssl/certs/ca-certificates.crt`.

## Decisions

- No task-local decision recorded yet.

Promote lasting product or architecture decisions into repository-owned decision documentation only after authority exists.

## Validation

- `apk update` — passed; indexes for Alpine v3.24 main/community refreshed.
- `apk upgrade ca-certificates ca-certificates-bundle` — passed; no package change was required.
- `update-ca-certificates` — passed and regenerated the bundle.
- `ls -l /etc/ssl/cert.pem /etc/ssl/certs/ca-certificates.crt` — passed; symlink and bundle exist.

## Result

Alpine CA package indexes were refreshed, the targeted CA packages were confirmed current at `20260611-r0`, and `/etc/ssl/certs/ca-certificates.crt` was regenerated successfully. `/etc/ssl/cert.pem` remains the canonical symlink to that bundle. No Android or CLIProxyAPI runtime state was changed.
