# Forge Command — Firestore Security Specification (Phase 0)

## 1. Data Invariants

1. **Identity & PII Isolation (`users/{userId}`)**:
   - Only the verified authenticated owner (`request.auth.uid == userId && request.auth.token.email_verified == true`) may read, create, update, or delete their profile document.
   - `list` on `/users` is strictly denied (`if false`) to prevent user enumeration or PII (`email`) scraping.
   - Users MUST initialize `subscriptionTier` as `'free'` on creation and are strictly forbidden from modifying `subscriptionTier`, `uid`, or `createdAt` on update.
2. **Relational Ownership & Master Gate (`users/{userId}/repositories/{repoId}` & `users/{userId}/buildLogs/{logId}`)**:
   - Single-document operations (`get`, `create`, `update`, `delete`) verify that the parent `/users/{userId}` document exists (`exists(...)`) and validate document IDs (`^[a-zA-Z0-9_-]+$`, `<= 128`).
   - `list` queries strictly enforce `request.auth.uid == userId && resource.data.ownerId == request.auth.uid` without `get()`/`exists()` reads.
   - `repoUrl` MUST match `^https://github\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+/?$` (blocking `javascript:`, `data:`, or arbitrary URLs).
3. **Terminal State Locking (`users/{userId}/buildLogs/{logId}`)**:
   - Once a `buildLogs` document reaches `'succeeded'` or `'failed'`, no further updates are permitted (`existing().status == 'running'`).
   - `steps` array is strictly bounded (`size() >= 1 && size() <= 20`) with string type and length checks (`<= 200`).
4. **Temporal & Schema Integrity**:
   - All `createdAt` and `updatedAt` timestamps MUST equal `request.time`.
   - Every write passes explicit `keys().hasAll(...)` + `keys().hasOnly(...)` on create and `affectedKeys().hasOnly(...)` on action-partitioned updates.

## 2. The "Dirty Dozen" Adversarial Payloads

1. **Self-Escalation to VIP (`users/{uid}` create)**: `subscriptionTier: "vip"` -> `PERMISSION_DENIED`
2. **Subscription Tier Mutation (`users/{uid}` update)**: `affectedKeys: ["subscriptionTier", "updatedAt"]` -> `PERMISSION_DENIED`
3. **Cross-User PII Read (`users/{otherUid}` get)**: non-owner reads another user's email -> `PERMISSION_DENIED`
4. **Shadow / Ghost Field Injection (`users/{uid}` create)**: adds `isAdmin: true` -> `PERMISSION_DENIED`
5. **Unverified Email Write**: `request.auth.token.email_verified == false` -> `PERMISSION_DENIED`
6. **Spoofed Owner ID (`repositories/{repoId}` create)**: `ownerId: "victim_uid"` -> `PERMISSION_DENIED`
7. **Malicious XSS Repo URL (`repositories/{repoId}` create)**: `repoUrl: "javascript:alert(1)"` -> `PERMISSION_DENIED`
8. **ID Poisoning (`repositories/{1.5KB_id}` create)**: oversized or invalid characters in `repoId` -> `PERMISSION_DENIED`
9. **Client Timestamp Forgery (`repositories/{repoId}` create)**: `createdAt` not `request.time` -> `PERMISSION_DENIED`
10. **Terminal Build Log Tampering (`buildLogs/{logId}` update)**: updating a log whose `existing().status == "succeeded"` -> `PERMISSION_DENIED`
11. **Unbounded Array / Resource Exhaustion (`buildLogs/{logId}` create)**: `steps` with > 20 items or non-string element -> `PERMISSION_DENIED`
12. **Blanket User Enumeration (`users` list)**: collection query on `/users` -> `PERMISSION_DENIED`
