# Sui Build Checklists

Date: 2026-04-28

Use these checklists while designing, writing, testing, deploying, and maintaining Sui Move packages.

## 1. Object Design Checklist

For every object type:

- Name is clear and domain-specific.
- First field is `id: UID`.
- Abilities are minimal.
- Ownership type is chosen deliberately.
- Creator function is clear.
- Mutation functions are clear.
- Transfer behavior is clear.
- Delete/freeze behavior is clear.
- Events include object ID where useful.
- Upgrade/migration behavior is clear.
- Frontend knows how to discover object ID.
- Indexer knows which events to watch.

## 2. Ownership Decision Checklist

Use address-owned when:

- One user owns it.
- It is per-user state.
- It does not need global concurrent access.
- You want maximum parallelism.

Use shared when:

- Many users must mutate the same state.
- It is a public market, pool, registry, game, or global singleton.
- You have explicit access control.

Use immutable when:

- The object will never change.
- Many transactions should read it without contention.
- It is metadata or config.

Use wrapped when:

- Another object should control access.
- You need escrow, locking, equipment, or custody.
- The inner object should not be directly usable.

Use party when:

- Single-owner semantics are useful.
- Consensus versioning is useful.
- Multiple inflight transactions on the object are desirable.
- Target network supports the pattern you need.

Use derived when:

- You need deterministic per-key object IDs.
- You need uniqueness without a registry bottleneck.
- Per-key state should mutate independently.

## 3. Public Function Checklist

For every `public` or `entry` function:

- Who can call it?
- Which object proves authorization?
- Can a random user pass a shared object and succeed?
- What assets enter?
- What assets leave?
- What objects are created?
- What objects are deleted?
- What events are emitted?
- Does the function force transfer to `ctx.sender()`?
- Would returning a value be more composable?
- Can the function be composed in a PTB in a surprising way?
- Are all aborts tested?

## 4. Ability Checklist

Before publishing, review each struct:

- `key`: only for onchain objects.
- `store`: only when public transfer/storage is okay.
- `copy`: never for authority or asset values.
- `drop`: never for required receipts or assets.

Red flags:

- `AdminCap has key, store` without custom transfer thought.
- Hot potato accidentally has `drop`.
- Asset type has `store` but was meant to be soulbound.
- Generic type lacks phantom marker where needed.

## 5. Capability Checklist

- Admin caps are created once.
- Mint caps are secured.
- Upgrade caps are secured.
- Role caps cannot be forged.
- Capability transfer policy is intentional.
- Capability loss/recovery plan exists.
- Multisig/governance custody is planned for production.
- Tests prove unauthorized calls fail.

## 6. Coin And Payment Checklist

- Coin type parameter is correct.
- Payment amount is exact or change is returned.
- Internal accounting uses `Balance<T>`.
- Transaction boundary uses `Coin<T>`.
- Zero-value/dust behavior is defined.
- Fees are bounded.
- Rounding is tested.
- Slippage is tested.
- Overpayment cannot be trapped accidentally.
- Withdrawals cannot exceed balance.

## 7. Dynamic Field Checklist

- Parent object contention is acceptable.
- Field name type is stable.
- Field value type is correct.
- Existence checks use target-version API names.
- Remove path exists.
- Parent deletion cannot orphan fields.
- Collection type would not be safer.
- Tests cover add, borrow, mutate, remove, duplicate add, missing remove.

## 8. Derived Object Checklist

- Parent object ID is discoverable.
- Key type is stable.
- Uniqueness is intentional.
- Claimed object cannot be reclaimed unexpectedly.
- Offchain ID derivation is documented.
- Creation path handles already exists.
- Derived object ownership is correct.
- Parallelism benefit is real.

## 9. Shared Object Checklist

- Shared object is as small as practical.
- Global mutable fields are necessary.
- Access control is explicit.
- Admin operations are cap-gated.
- User operations cannot mutate unrelated state.
- High-frequency per-user state is not forced through one shared object.
- Events are emitted for indexers.
- Tests use multiple senders.

## 10. Upgrade Checklist

- `Move.lock` committed.
- Published package ID recorded.
- UpgradeCap ID recorded.
- UpgradeCap custody secured.
- State objects have version fields if needed.
- Migration functions are admin-gated.
- Migrations are idempotent or reject repeated execution.
- `init` assumptions are not used for upgrades.
- Old object layouts are considered.
- Downstream package compatibility considered.
- Release notes reviewed for target Sui version.

## 11. Testing Checklist

Unit tests:

- Constructors.
- View functions.
- Pure math.
- Error boundaries.

Scenario tests:

- Object ownership.
- Multi-transaction flows.
- Shared objects.
- Immutable objects.
- Transfer behavior.
- Admin capabilities.

Integration tests:

- CLI publish.
- CLI call.
- PTB construction.
- Frontend wallet signing.
- Object query after execution.

Failure tests:

- Unauthorized user.
- Wrong coin type.
- Insufficient amount.
- Duplicate object/key.
- Missing dynamic field.
- Wrong version.
- Paused state.
- Expired deadline.

## 12. Deployment Checklist

Before:

- `sui --version` recorded.
- Network recorded.
- Package builds.
- Tests pass.
- Manifest reviewed.
- Dependencies pinned.
- Source formatted.
- Public API reviewed.
- Security review complete.
- Dry run where possible.

Publish:

- Use correct active environment.
- Use correct active address.
- Publish package.
- Save transaction digest.
- Save package ID.
- Save created object IDs.
- Save shared initial versions.
- Save caps.

After:

- Query package.
- Query shared state.
- Query admin caps.
- Run smoke call.
- Update frontend config.
- Update indexer config.
- Transfer caps to custody.
- Document release.

## 13. Frontend Checklist

- Uses current SDK.
- Avoids JSON-RPC-only dependency unless migration planned.
- Builds PTBs instead of requiring monolithic Move calls.
- Fetches latest object refs before mutation.
- Handles network mismatch.
- Handles missing gas.
- Handles locked/reserved object errors.
- Handles object deleted/wrapped/not found.
- Shows transaction effects.
- Refetches canonical state after execution.
- Requests object changes and balance changes where needed.

## 14. Data Access Checklist

- Need current object state? Query object.
- Need transaction history? Use events/indexer.
- Need rich historical queries? Use GraphQL/indexer.
- Need node API integration? Prefer gRPC/GraphQL per current docs.
- Avoid building new production systems on deprecated JSON-RPC without migration plan.
- Store package IDs and object IDs per network.

## 15. Security Review Checklist

Authorization:

- Every sensitive function requires cap, ownership, signature, or witness.
- No admin function is accidentally public without auth.
- No shared object can be mutated by arbitrary user beyond intended rules.

Assets:

- Coins cannot be stolen.
- NFTs cannot be transferred outside policy.
- Wrapped assets always have an exit path.
- Storage rebates are not lost through orphaning.

State:

- Invariants checked before and after mutation.
- Version checks exist for upgraded state.
- Paused/emergency states work.
- Dynamic fields cannot collide unexpectedly.

PTB composition:

- Functions cannot be composed to bypass checks.
- Randomness cannot be wrapped to bias outcomes.
- Hot-potato receipts must be consumed.
- Flash loans must be repaid in same transaction.

Signatures:

- Domain separated.
- Nonce protected.
- Deadline protected.
- Bound to object IDs and chain.

## 16. Incident Checklist

If something goes wrong:

- Stop frontend entry point if possible.
- Pause shared state if pause exists.
- Secure admin and upgrade caps.
- Snapshot affected object IDs.
- Pull transaction digests.
- Query events.
- Determine if funds are at risk.
- Communicate exact package/network/object IDs.
- Prepare upgrade/migration if possible.
- Do not destroy evidence objects.

## 17. Sui Version Watch Checklist

Check before new development:

- Latest mainnet release.
- Latest testnet release.
- Latest devnet release.
- Protocol version.
- Framework API changes.
- Deprecated functions.
- Object Display status.
- RPC migration status.
- SDK release notes.
- Wallet/dApp Kit release notes.

As of 2026-04-28:

- Mainnet/testnet latest observed: `v1.70.2`, protocol `121`.
- Devnet prerelease latest observed: `v1.71.0`, protocol `122`.
- JSON-RPC migration deadline in docs: July 2026.
- Object Display V2 is the current direction; V1 decommissioning is flagged for around end of July 2026.

## 18. Sources

- https://docs.sui.io/
- https://docs.sui.io/getting-started/onboarding/sui-install
- https://docs.sui.io/develop/write-move/move-best-practices
- https://docs.sui.io/develop/objects/object-ownership/
- https://docs.sui.io/develop/objects/dynamic-fields
- https://docs.sui.io/develop/objects/derived-objects
- https://docs.sui.io/develop/objects/display/
- https://docs.sui.io/develop/transactions/
- https://docs.sui.io/references/ptb-commands
- https://docs.sui.io/references/sui-api
- https://github.com/MystenLabs/sui/releases
