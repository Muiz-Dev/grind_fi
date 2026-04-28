# Sui Smart Contracts Master Guide

Date: 2026-04-28

This is a practical, current, developer-focused guide to Sui smart contracts and the Sui ecosystem. It focuses on how to write, test, deploy, upgrade, and reason about Sui Move packages.

## 1. What Sui Is

Sui is a layer-1 blockchain built around an object-centric data model and the Move smart contract language.

The defining idea:

- Sui state is made of objects.
- Objects are typed Move values.
- Objects have globally unique IDs.
- Objects have versions.
- Objects have ownership metadata.
- Transactions explicitly name the objects they touch.
- The runtime can parallelize transactions that do not touch the same mutable objects.

This changes how contracts are designed. Instead of asking, "What mappings do I put inside my contract?", Sui builders ask, "What objects exist, who owns them, and how do transactions compose them?"

## 2. Sui Versus Account-Based Chains

On many chains, the contract is the primary unit of state. Users call a contract, and the contract reads/writes internal storage.

On Sui:

- A package contains code.
- A module contains types and functions.
- Objects contain state.
- Objects can be owned by addresses, shared, immutable, wrapped, or party-owned.
- Objects can own objects.
- Objects can be passed between modules and transactions.

This lets application state be split across many independent objects. That is why Sui can schedule many unrelated transactions in parallel.

## 3. The Sui Smart Contract Unit

In Sui, a "smart contract" is normally a Move package.

A package:

- Contains one or more modules.
- Has a `Move.toml` manifest.
- Has a `sources/` directory.
- Usually has `tests/`.
- Is published onchain as a package object.
- Is immutable once published.
- Can be upgraded, but upgrade creates a new package version.

A module:

- Defines structs.
- Defines functions.
- Defines events.
- Defines constants and error codes.
- Owns the rules for its own types.

An object:

- Is a struct with `key`.
- Must have `id: UID` as the first field.
- Is stored onchain.
- Is governed by the module that defines its type.

## 4. Current Release Context

As of my release check on 2026-04-28:

- Mainnet: `mainnet-v1.70.2`, protocol `121`, published 2026-04-22.
- Testnet: `testnet-v1.70.2`, protocol `121`, published 2026-04-21.
- Devnet prerelease: `devnet-v1.71.0`, protocol `122`, published 2026-04-27.

This matters because Sui evolves quickly. When writing production packages:

- Pin dependencies.
- Commit `Move.lock`.
- Read release notes before relying on very new framework APIs.
- Test on the target network version.
- Watch for deprecations like JSON-RPC and Object Display V1.

## 5. Development Environment

Official current install preference:

```bash
curl -sSfL https://raw.githubusercontent.com/Mystenlabs/suiup/main/install.sh | sh
suiup install sui@testnet
sui --version
```

Homebrew alternative:

```bash
brew install sui
sui --version
```

Configure client:

```bash
sui client
```

Create a new address:

```bash
sui client new-address ed25519
```

Common key schemes:

- `ed25519`
- `secp256k1`
- `secp256r1`

View addresses:

```bash
sui client addresses
sui client active-address
sui keytool list
```

Switch address:

```bash
sui client switch --address <ADDRESS_OR_ALIAS>
```

View objects:

```bash
sui client objects
sui client objects <ADDRESS_OR_ALIAS>
sui client object <OBJECT_ID>
```

## 6. Package Layout

Recommended package shape:

```text
my_package/
  Move.toml
  Move.lock
  sources/
    my_module.move
  tests/
    my_module_tests.move
  examples/
    use_my_module.move
  README.md
```

Important:

- Commit `Move.lock`.
- Use automated address management.
- Package name in `Move.toml` should be PascalCase.
- Named address can be snake_case.
- Keep modules focused around one object or one closely related concept.

Example `Move.toml`:

```toml
[package]
name = "ExampleApp"
edition = "2024.beta"

[dependencies]
Sui = { git = "https://github.com/MystenLabs/sui.git", subdir = "crates/sui-framework/packages/sui-framework", rev = "framework/testnet" }

[addresses]
example_app = "0x0"
```

The exact dependency revision should match the target network and project policy.

## 7. Move On Sui

Move is a resource-oriented smart contract language. Sui adapts Move for object-centric storage.

Key Sui-specific differences:

- Sui does not expose Diem-style global storage operations such as `move_to` and `move_from`.
- Sui uses object-centric global storage.
- `address` is 32 bytes and can represent account addresses or object IDs.
- A `key` struct is a Sui object and must begin with `id: UID`.
- Sui has module initializers named `init`.
- Sui has Programmable Transaction Blocks, often shortened to PTBs.
- Sui `entry` has a specific role for functions callable from transactions but not necessarily composable from other packages.

## 8. Move Abilities

Move abilities control what values can do.

Main abilities:

- `copy`: value can be copied.
- `drop`: value can be discarded.
- `store`: value can be stored inside another value or object.
- `key`: value can be stored as a top-level Sui object.

Sui object rule:

```move
public struct MyObject has key {
    id: UID,
    value: u64,
}
```

Because `UID` is not copy or drop, Sui objects are not copy or drop. You must transfer, wrap, delete, freeze, or otherwise handle them explicitly.

Ability design is security design:

- Add `store` only when public transfer/composition is intended.
- Avoid `copy` on authority-like values.
- Avoid `drop` on values that must be consumed in a controlled way.
- Use no-ability structs for hot-potato patterns.

## 9. Module Structure

A clean Sui Move module usually looks like:

```move
module example_app::vault;

// === Imports ===

// === Errors ===

// === Constants ===

// === Structs ===

// === Events ===

// === Public Functions ===

// === View Functions ===

// === Admin Functions ===

// === Package Functions ===

// === Private Functions ===

// === Test Functions ===
```

Current best practice:

- `init` first, if present.
- Constants uppercase snake case.
- Error constants in PascalCase beginning with `E`.
- Struct abilities ordered as `key`, `copy`, `drop`, `store`.
- Use descriptive CRUD names: `new`, `create`, `add`, `remove`, `borrow`, `borrow_mut`, `exists`, `destroy_empty`.

## 10. Function Visibility

Common function forms:

```move
fun private_helper() {}

public fun public_api() {}

entry fun transaction_only() {}

public entry fun public_transaction_api() {}

public(package) fun package_only() {}
```

Rules of thumb:

- Use `public fun` for composable APIs other packages may call.
- Use `entry fun` for transaction endpoints that should not be called by other Move code.
- Use `public entry fun` when a function should be callable in PTBs and also from other modules where appropriate.
- Keep core functions pure and return objects instead of always transferring them.
- Put transfer convenience wrappers around pure core functions if needed.

## 11. Module Initializers

An `init` function runs once when the package is published.

Useful for:

- Creating a shared singleton.
- Minting an admin capability.
- Creating a publisher authority.
- Creating a display object.
- Initializing registry state.

Pattern:

```move
fun init(ctx: &mut TxContext) {
    transfer::transfer(AdminCap { id: object::new(ctx) }, ctx.sender());
    transfer::share_object(State { id: object::new(ctx), value: 0 });
}
```

Be careful:

- `init` is not called during package upgrade.
- Upgrade migrations need explicit migration functions.
- If `init` shares an object, anyone can later pass that object to public functions.

## 12. TxContext

`TxContext` provides transaction context:

- Sender address.
- Fresh object creation.
- Transaction metadata used by framework internals.

Common use:

```move
public fun new(ctx: &mut TxContext): MyObject {
    MyObject { id: object::new(ctx), value: 0 }
}
```

Sender:

```move
let sender = ctx.sender();
```

Do not use sender checks as your only access control when capability objects would be better. Capabilities compose more naturally in Sui.

## 13. Object Basics

Every Sui object:

- Has a type.
- Has an ID.
- Has a version.
- Has an owner.
- Has a previous transaction digest.

Basic object:

```move
public struct Counter has key, store {
    id: UID,
    value: u64,
}
```

Create:

```move
public fun new(ctx: &mut TxContext): Counter {
    Counter { id: object::new(ctx), value: 0 }
}
```

Mutate:

```move
public fun increment(counter: &mut Counter) {
    counter.value = counter.value + 1;
}
```

Delete:

```move
public fun destroy(counter: Counter) {
    let Counter { id, value: _ } = counter;
    id.delete();
}
```

## 14. Object Ownership Types

Sui object ownership categories:

- Address-owned objects.
- Shared objects.
- Immutable objects.
- Wrapped objects.
- Party objects.

Design starts by choosing ownership. Ownership affects:

- Who can use the object.
- Whether it requires consensus.
- Whether it can be transferred.
- Whether it can be mutated in parallel.
- How frontend transaction builders must reference it.

## 15. Address-Owned Objects

Address-owned objects are owned by a 32-byte address.

Use them when:

- One account or object should control the object.
- You want better performance than shared state.
- You want to avoid consensus sequencing where possible.
- The object models user-specific state.

Create and transfer:

```move
public fun mint(recipient: address, ctx: &mut TxContext) {
    transfer::public_transfer(
        Badge { id: object::new(ctx) },
        recipient,
    )
}
```

Transfer functions:

```move
transfer::transfer<T: key>(obj: T, recipient: address)
transfer::public_transfer<T: key + store>(obj: T, recipient: address)
```

Private transfer is for custom transfer rules. Public transfer requires `store`.

## 16. Shared Objects

Shared objects are public mutable objects accessible to everyone.

Use them for:

- Marketplaces.
- AMM pools.
- Games with global state.
- Registries.
- Shared order books.
- Public counters.
- Protocol state.

Create:

```move
fun init(ctx: &mut TxContext) {
    transfer::share_object(Shop {
        id: object::new(ctx),
        price: 1000,
        balance: balance::zero(),
    });
}
```

Security rule:

If an object is shared, assume any user can pass it to any public function that accepts it. Access control must be explicit:

- Capability object.
- Type-level authority.
- State flag.
- Object ownership proof.
- Payment object.
- Signature or witness.

## 17. Immutable Objects

Immutable objects cannot be mutated, transferred, or deleted.

Use them for:

- Published configuration that never changes.
- Canonical metadata.
- Read-only reference data.
- Artifacts many transactions may read without contention.

Freeze:

```move
transfer::public_freeze_object(obj);
```

Once frozen, the operation is irreversible.

Immutable objects can be passed by immutable reference:

```move
public fun read(config: &Config): u64 {
    config.value
}
```

## 18. Wrapped Objects

A wrapped object is placed inside another object.

Effects:

- The inner object no longer exists independently as a top-level object.
- It cannot be passed directly as a transaction input.
- It is accessed through the wrapper.
- Its ID remains the same if later unwrapped.

Direct wrapping:

```move
public struct Escrow has key {
    id: UID,
    item: Item,
    seller: address,
}
```

Option wrapping:

```move
public struct Character has key {
    id: UID,
    sword: Option<Sword>,
}
```

Vector wrapping:

```move
public struct Inventory has key {
    id: UID,
    items: vector<Item>,
}
```

Use wrapping for:

- Custody.
- Escrow.
- Equipment systems.
- Locking.
- Parent-owned state.

Danger:

Do not delete a wrapper UID if it has dynamic fields attached unless those fields have been removed. Otherwise you can orphan fields and lose storage rebates.

## 19. Party Objects

Party objects combine features of address-owned and shared objects.

Current docs describe them as:

- Owned by a single address.
- Versioned by consensus.
- Transferable to and from other ownership types.
- Wrappable.
- Accessible to the `Party` they are transferred to.

Create:

```move
let party = party::single_owner(recipient);
transfer::public_party_transfer(obj, party);
```

Use party objects when:

- You want single-owner semantics but consensus versioning.
- Multiple inflight transactions on the same object are useful.
- The object is used alongside shared or party objects.

Important:

- Only single ownership is currently supported.
- Party `Coin<SUI>` cannot be used directly as gas; transfer it back to address-owned first.

## 20. Dynamic Fields

Dynamic fields let you attach fields to an object at runtime.

Why they exist:

- Static struct fields are fixed at publish time.
- Objects have size limits.
- Some apps need heterogeneous collections.
- You may want fields to affect gas only when accessed.

Two flavors:

- `sui::dynamic_field`: stores any `Value: store`; if the value is an object, it is wrapped and not directly accessible by object ID.
- `sui::dynamic_object_field`: stores object values `Value: key + store`; the child object remains externally visible by ID but must still be accessed through the parent APIs.

Dynamic field name type:

- Must have `copy + drop + store`.
- Can be integers, bools, byte strings, IDs, addresses, or structs with those abilities.

Typical operations:

```move
df::add(&mut parent.id, name, value);
df::borrow<Name, Value>(&parent.id, name);
df::borrow_mut<Name, Value>(&mut parent.id, name);
df::remove<Name, Value>(&mut parent.id, name);
df::exists<Name>(&parent.id, name);
```

Current release note to watch:

- Devnet `v1.71.0` adds and deprecates several dynamic field APIs, including newer `exists` naming and helper operations. Verify target network support before using newest APIs.

Use dynamic fields when:

- A parent object owns a variable set of values.
- You need heterogeneous child state.
- You need dynamic names.
- You want object-like map behavior.

Avoid dynamic fields when:

- Each child should be independently mutable in parallel.
- Offchain clients need one-hop discovery.
- Parent contention would be a bottleneck.

## 21. Dynamic Collections

Sui framework collections build on dynamic fields.

Common types:

- `Table<K, V>`
- `Bag`
- `ObjectTable<K, V>`
- `ObjectBag`
- `LinkedTable`

Use collections when:

- You need length tracking.
- You need safer deletion behavior.
- You want APIs that are clearer than raw dynamic fields.

Use raw dynamic fields when:

- You need custom names.
- You want minimal custom behavior.
- You understand deletion and orphan risks.

## 22. Derived Objects

Derived objects are deterministic objects whose IDs are derived from a parent object ID and a key.

Important distinction:

- A derived object uses the parent to claim a unique address.
- The derived object is not a child object.
- After creation, it can be used independently.
- This avoids parent bottlenecks for unrelated keys.

Benefits:

- Deterministic addresses.
- One object per `(parent, key)`.
- Transfer-to-object compatibility.
- Better parallelization than dynamic-field child access.
- Fewer offchain lookup hops.

Use cases:

- Per-user vaults.
- Soulbound account state.
- Deterministic app accounts.
- Cross-chain deposit addresses.
- Registry slots.
- User configuration objects.

Pattern:

```move
public struct Registry has key {
    id: UID,
}

public struct Vault has key, store {
    id: UID,
}

public fun create_vault(registry: &mut Registry, ctx: &mut TxContext) {
    assert!(!derived_object::exists(&registry.id, ctx.sender()), EVaultExists);
    let vault = Vault {
        id: derived_object::claim(&mut registry.id, ctx.sender()),
    };
    transfer::transfer(vault, ctx.sender());
}
```

Compare:

- Dynamic fields: easy parent-owned storage, but writes route through parent.
- Derived objects: parent claims uniqueness, then object lives independently.

## 23. Transfer-To-Object

On Sui, addresses can represent account addresses or object IDs. You can transfer objects to objects.

This enables:

- Smart object custody.
- Vault-like objects.
- Object accounts.
- Receiving assets before an app object is fully initialized, especially with derived object addresses.

Receiving requires APIs around `Receiving<T>` and a mutable reference to the receiving object's UID.

Pattern:

```move
public fun receive_asset<T: key + store>(
    vault: &mut Vault,
    receiving: Receiving<T>,
): T {
    transfer::public_receive(&mut vault.id, receiving)
}
```

Use carefully:

- Validate that the receiving object is intended to accept the asset.
- Think about griefing: anyone might send junk objects to an address if the address is known.
- Provide cleanup or rejection logic.

## 24. Object Display

Object Display lets wallets, explorers, and apps render Move objects as human-readable metadata.

Current important note:

- Object Display V2 is replacing V1.
- Docs recommend `sui::display_registry` APIs for new Move code.
- Existing V1 displays are expected to be migrated through system/process support, but package owners should understand how to claim and maintain V2 display capabilities.
- V1 support is expected to end around the end of July 2026 according to current docs.

Use Object Display for:

- NFTs.
- Game items.
- Badges.
- Credentials.
- Any object that should render in wallets.

Avoid hardcoding assumptions in frontend only. Let the object type publish display metadata where possible.

## 25. Events

Events are structured values emitted by Move functions.

Use events for:

- Indexing.
- Frontend updates.
- Analytics.
- Audit trails.
- Order lifecycle tracking.
- NFT mint/transfer metadata.

Pattern:

```move
public struct MintedEvent has copy, drop {
    object_id: ID,
    owner: address,
}

event::emit(MintedEvent {
    object_id: object::id(&item),
    owner: ctx.sender(),
});
```

Events are not state. Do not rely on events for onchain authorization or later onchain reads.

## 26. Programmable Transaction Blocks

PTBs are central to Sui.

A PTB can contain multiple commands in one transaction:

- `TransferObjects`
- `SplitCoins`
- `MergeCoins`
- `MakeMoveVec`
- `MoveCall`
- `Publish`
- `Upgrade`

Move calls can call `public` or `entry` functions in published packages.

Why PTBs matter:

- They move composition from contract code into the transaction layer.
- A frontend can split gas, call one package, use the returned object in another call, merge coins, and transfer results in one atomic transaction.
- They reduce the need for monolithic contract methods.

Design implication:

- Write small, composable Move functions.
- Return values instead of forcing immediate transfer.
- Let the PTB orchestrate user flow.

## 27. Coin Model

Sui coins are objects.

Common types:

- `Coin<T>`: object used as transaction input/output.
- `Balance<T>`: value stored inside objects for accounting.
- `TreasuryCap<T>`: authority to mint a coin type.
- `Supply<T>`: supply tracking.

Rule of thumb:

- Use `Coin<T>` at transaction boundaries.
- Use `Balance<T>` inside state objects.

Why:

- `Coin<T>` has a UID, so it is an object.
- `Balance<T>` is lighter for internal accounting.

Split:

```move
let part = coin::split(&mut payment, amount, ctx);
```

Join:

```move
coin::join(&mut target, source);
```

Take from balance:

```move
let coin = coin::take(&mut balance, amount, ctx);
```

Put into balance:

```move
let bal = coin::into_balance(coin);
balance.join(bal);
```

Best practice:

- Prefer functions that accept exact-value `Coin<T>` by value rather than `&mut Coin<T>` plus an amount, when it makes transaction intent clearer.
- Return leftovers if you accept overpayment.
- Be explicit about storage rebates and zero-value coins.

## 28. Capabilities

Capabilities are objects or values that authorize actions.

Pattern:

```move
public struct AdminCap has key {
    id: UID,
}

public fun admin_set_fee(_: &AdminCap, state: &mut State, fee_bps: u64) {
    assert!(fee_bps <= MAX_FEE_BPS, EFeeTooHigh);
    state.fee_bps = fee_bps;
}
```

Why capabilities are preferred:

- They compose better than checking `ctx.sender()`.
- They can be held by multisigs, DAOs, custody objects, or other protocols.
- They are explicit transaction inputs.
- They can be transferred or frozen according to your design.

Capability types:

- Admin capability.
- Mint capability.
- Upgrade capability.
- Publisher authority.
- Per-user capability.
- Session capability.
- Witness-based capability.

Security:

- Never create extra admin caps accidentally.
- Never expose public functions that mint authority unless gated.
- Consider making sensitive caps non-`store` or non-public-transferable when appropriate.
- Use custom transfer rules if an authority object should not freely move.

## 29. One-Time Witness

One-Time Witness, often OTW, is a Sui pattern used to prove a type was initialized exactly once at package publish.

Common for:

- Creating coin types.
- Publisher authority.
- Type-level initialization.

An OTW usually has:

- Struct name matching module in uppercase.
- `drop` ability only.
- Created by the runtime during module initialization.

Pattern shape:

```move
public struct MY_COIN has drop {}

fun init(witness: MY_COIN, ctx: &mut TxContext) {
    let (treasury_cap, metadata) = coin::create_currency(
        witness,
        9,
        b"MYC",
        b"My Coin",
        b"My app coin",
        option::none(),
        ctx,
    );

    transfer::public_freeze_object(metadata);
    transfer::transfer(treasury_cap, ctx.sender());
}
```

## 30. NFTs And Assets

On Sui, NFTs are usually custom objects.

Basic NFT:

```move
public struct Collectible has key, store {
    id: UID,
    name: String,
    description: String,
    image_url: String,
}
```

Mint:

```move
public fun mint(name: String, description: String, image_url: String, recipient: address, ctx: &mut TxContext) {
    transfer::public_transfer(
        Collectible { id: object::new(ctx), name, description, image_url },
        recipient,
    )
}
```

For serious NFTs:

- Add events.
- Add display metadata.
- Consider royalty and kiosk patterns.
- Consider custom transfer rules.
- Consider collection objects.
- Decide whether metadata is mutable.
- Decide whether transfer is public.

## 31. Kiosk

Kiosk is Sui's standard-ish commerce primitive for owned assets and trading.

Use it when:

- Selling NFTs or objects.
- Enforcing transfer policies.
- Building marketplaces.
- Integrating with ecosystem wallets and marketplaces.

Kiosk design is better than hand-rolled escrow for many marketplace cases because it aligns with Sui ecosystem expectations.

When to hand-roll:

- Specialized escrow.
- Atomic swaps.
- Custom game logic.
- Nonstandard settlement.

Even then, study Kiosk patterns first.

## 32. Closed Loop Tokens And Token Policies

Sui docs include patterns for closed loop tokens, permissioned assets, and tokenized assets.

Use these when:

- Tokens need regulated transfer paths.
- Assets should not freely leave a protocol.
- Compliance or permissioning matters.
- You need transfer policy enforcement.

Core design question:

- Is this asset meant to be open and composable, or constrained to approved flows?

That question determines abilities, transfer APIs, and policy objects.

## 33. Randomness

Sui has onchain randomness support.

Important design point:

- Randomness is sensitive to transaction composition.
- Use entry-only patterns where recommended so other Move code cannot wrap or bias logic unexpectedly.

Use randomness for:

- Games.
- Loot boxes where legal.
- Randomized assignments.
- Sampling.

Avoid:

- Letting caller choose seed-like inputs without validation.
- Returning randomness for later use in another transaction.
- Public functions that can be composed to cherry-pick favorable outcomes.

## 34. Time

Sui provides clock/time APIs through system objects.

Use time for:

- Vesting.
- Auctions.
- Expiration.
- Cooldowns.
- Epoch-aware rules.

Avoid:

- Assuming millisecond precision is a fairness oracle.
- Using local frontend time as authority.
- Forgetting test helpers for clock/system objects.

## 35. Cryptography

Sui exposes framework and protocol support for cryptographic operations.

Common needs:

- Signature verification.
- Hashing.
- zkLogin.
- Intent signing.
- Multisig.
- Offline signing.

Design rules:

- Include domain separation.
- Verify the exact bytes users signed.
- Bind signatures to chain, package, object, nonce, and deadline where appropriate.
- Prevent replay.
- Avoid accepting signatures for ambiguous or frontend-rendered messages.

## 36. Data Access

Current docs say:

- JSON-RPC is deprecated.
- Migrate to gRPC or GraphQL RPC by July 2026.

This impacts frontend and indexer decisions.

Data options:

- GraphQL RPC for rich object and transaction queries.
- gRPC for modern node/API access.
- SDK abstractions.
- Indexing frameworks for app-specific historical data.
- Events for streaming/indexing lifecycle changes.

Frontend should not rely only on events if exact onchain state matters. Query objects.

## 37. SDKs

Official SDK areas:

- TypeScript SDK.
- dApp Kit.
- Rust SDK.
- zkSend SDK.

Community SDKs exist for:

- Go.
- Python.
- Kotlin.
- Dart.
- Swift.
- Vue dApp Kit.

Production advice:

- Prefer official SDKs for core transaction building.
- Check community SDK maintenance before depending on them.
- Avoid new JSON-RPC-only integrations unless migration is planned.

## 38. Building A Package

Common commands:

```bash
sui move new my_package
sui move build
sui move test
sui client publish
```

The docs note that since Sui `v1.24.1`, `--gas-budget` is no longer required for CLI commands in the same old way, but older examples may still show it.

Publish:

```bash
sui client publish
```

Call:

```bash
sui client call --package <PACKAGE_ID> --module <MODULE> --function <FUNCTION> --args <ARGS>
```

Inspect object:

```bash
sui client object <OBJECT_ID>
```

## 39. Testing

Testing layers:

- Pure Move unit tests.
- `test_scenario` tests simulating transactions.
- CLI dry runs.
- Dev inspect.
- Localnet integration tests.
- SDK transaction tests.
- Fuzz/property tests for complex protocols.

Unit test:

```move
#[test]
fun test_math() {
    assert!(1 + 1 == 2, 0);
}
```

Expected abort:

```move
#[test, expected_failure(abort_code = ENotAuthorized)]
fun test_rejects_bad_actor() {
    // ...
}
```

Scenario test:

- Begin scenario with sender.
- Create objects in one transaction.
- Move to next transaction.
- Take owned/shared/immutable objects.
- Return shared/immutable objects as required.
- Assert state transitions.
- End scenario.

Test what matters:

- Unauthorized calls abort.
- Wrong payments abort.
- Boundary fees work.
- Shared object flows cannot be bypassed.
- Capabilities cannot be forged.
- Dynamic fields are cleaned up.
- Upgrades preserve state.
- Events emit correct IDs and values.

## 40. Publishing And Package IDs

When a package is published:

- Bytecode is stored onchain.
- A package ID is created.
- Dependencies are recorded.
- `init` functions run.
- An `UpgradeCap` is usually created.

The publish output includes:

- Package ID.
- Version.
- Digest.
- Modules.
- Created objects.
- Mutated gas object.
- Balance changes.

Always save:

- Package ID.
- UpgradeCap ID.
- Shared object IDs.
- Initial shared versions.
- Admin cap IDs.
- Network.
- Transaction digest.

## 41. Upgrades

Packages are immutable, but upgradeable if the upgrade capability is retained.

Upgrade implications:

- Old package versions remain onchain.
- New package version gets a new package object/version.
- Existing objects keep their type identity rules according to Sui package upgrade compatibility.
- `init` is not run during upgrade.
- Migrations must be explicit.

Upgrade risks:

- Single-key admin risk.
- Breaking downstream packages.
- Changing object layout incorrectly.
- Forgetting version gates.
- Accidentally leaving old functions callable.

Safer upgrade pattern:

- Store a `version` field in shared state.
- Add migration functions gated by admin cap.
- Check version in sensitive entry points.
- Emit migration events.
- Use custom upgrade policy or governance custody for `UpgradeCap`.
- Consider making package immutable only after high confidence.

## 42. Making Packages Immutable

You can destroy `UpgradeCap` with package APIs to make a package permanently immutable.

Pros:

- Eliminates upgrade key risk.
- Strong trust signal.
- Downstream users know code cannot change.

Cons:

- No bug fixes.
- No migrations.
- No feature upgrades.
- Any discovered bug is permanent.

Decision:

- For simple primitives, immutability may be good.
- For complex apps, guarded upgrade policy is usually safer early.

## 43. Security Mindset

Sui removes some common EVM risk shapes, but it creates its own design space.

Common Sui risks:

- Incorrect ownership choice.
- Public function accepts shared object without auth.
- Capability leakage.
- Overly broad `store` ability.
- Public transfer when custom transfer rules were intended.
- Dynamic field orphaning.
- Parent object contention.
- Version migration bugs.
- Event-only accounting.
- Payment dust or overpayment mishandling.
- Coin type confusion in generics.
- Replayable signatures.
- Unsafe randomness composition.
- Frontend assumes object exists without handling wrapped/deleted/versioned state.

Security rule:

Every public function should answer:

- Who can call this?
- What objects must they possess?
- What object ownership proves authorization?
- What exact state changes happen?
- What assets enter and leave?
- What happens if the caller passes weird but type-correct objects?
- Can this be composed inside a PTB in a surprising way?

## 44. Composability

Sui composability is object and PTB based.

Good composable APIs:

- Accept objects by value when consuming.
- Accept `&mut` when mutating.
- Return created assets.
- Avoid hardcoding recipient unless needed.
- Avoid forced transfers inside core logic.
- Use capabilities for authorization.
- Emit events but keep state queryable.

Less composable APIs:

- Always use `ctx.sender()` for recipient.
- Store everything in a single shared object.
- Use address allowlists where object capabilities would work.
- Accept `&mut Coin<T>` and amount when exact `Coin<T>` could be passed by value.
- Hide important data only in events.

## 45. Performance

Performance is mostly about object contention.

Fast patterns:

- Owned objects for per-user state.
- Immutable objects for shared read-only config.
- Derived objects for per-key independent state.
- PTBs for batching actions.
- Small objects.
- Avoid unnecessary shared state.

Slower/contentious patterns:

- One global shared object for every operation.
- Large dynamic-field maps behind one parent.
- Shared registry updated for every user action.
- Unnecessary consensus versioning.

Optimization questions:

- Can this state be per-user owned?
- Can global config be immutable?
- Can uniqueness be enforced with derived objects instead of a mutable registry map?
- Can indexing happen offchain through events?
- Does every action really need to mutate the shared object?

## 46. Error Handling

Use named error constants:

```move
const ENotAuthorized: u64 = 0;
const EInvalidAmount: u64 = 1;
const EAlreadyExists: u64 = 2;
```

Better:

- Stable error codes.
- Descriptive names.
- Tests for each important abort.
- Comments only when the reason is not obvious.

Use assertions:

```move
assert!(amount > 0, EInvalidAmount);
assert!(cap.owner == ctx.sender(), ENotAuthorized);
```

Do not use generic `abort 0` in production code.

## 47. Generics

Generics are powerful for asset protocols.

Example:

```move
public fun deposit<T>(vault: &mut Vault<T>, coin: Coin<T>) {
    vault.balance.join(coin.into_balance());
}
```

Risks:

- Coin type confusion.
- Phantom type misuse.
- Unintended support for arbitrary types.
- Missing type constraints.

Use phantom types when representing type-level identity without storing values:

```move
public struct Vault<phantom T> has key {
    id: UID,
    balance: Balance<T>,
}
```

## 48. Witnesses

Witness patterns prove type-level facts.

Use witnesses for:

- Coin initialization.
- Registry creation.
- Publisher authority.
- One-time type setup.
- Limiting who can create certain generic states.

Witness values often have `drop` only and cannot be constructed outside their module.

## 49. Hot Potato Pattern

A hot potato is a value with no abilities.

It cannot be:

- Copied.
- Dropped.
- Stored.

Therefore it must be consumed in the same transaction flow.

Use hot potatoes for:

- Flash-loan receipts.
- Borrow receipts.
- Mandatory callbacks.
- Enforcing "you must finish this flow" inside a PTB.

Pattern:

```move
public struct Receipt {
    amount: u64,
}

public fun borrow(...): (Coin<T>, Receipt) { ... }

public fun repay(..., receipt: Receipt) {
    let Receipt { amount } = receipt;
    // verify repayment
}
```

## 50. Object Versioning

Sui objects have versions.

Implications:

- Transactions reference object versions.
- Concurrent mutable use can conflict.
- Owned object equivocation can lock objects until epoch end.
- Shared/party objects are consensus-versioned.

Frontend must handle:

- Object not found.
- Object wrapped.
- Object deleted.
- Object version conflict.
- Object locked/reserved.
- Need to refetch latest object ref.

## 51. Gas And Storage

Sui uses gas for computation and storage.

Consider:

- Object creation costs storage.
- Deleting objects can return storage rebate.
- Orphaning dynamic fields loses practical access to rebates.
- Large objects cost more to read/write.
- Splitting many objects may increase object management overhead but improve parallelism.

Design:

- Keep hot shared objects small.
- Store large histories offchain through events/indexers.
- Delete temporary objects.
- Merge or clean up zero-value coins where appropriate.

## 52. Frontend Integration

Frontend flow:

1. Query package and object IDs.
2. Build a PTB.
3. Add pure inputs, object inputs, and coin operations.
4. Call Move functions.
5. Transfer results.
6. Sign and execute.
7. Request object/balance/event changes in response.
8. Refetch canonical state.

Good frontend behavior:

- Never trust stale object references.
- Handle network mismatch.
- Handle missing gas.
- Handle object ownership changes.
- Show package/module/function being called.
- Use exact coin amounts.
- Use dry run/dev inspect for previews.

## 53. CLI PTB Concepts

PTB commands:

- `TransferObjects`: send objects to an address.
- `SplitCoins`: split a coin into one or more coins.
- `MergeCoins`: merge coins.
- `MakeMoveVec`: create a vector input.
- `MoveCall`: call public or entry Move functions.
- `Publish`: publish a package.
- `Upgrade`: upgrade a package.

Remember:

- PTB results can be used by later commands.
- This is why Move functions can be smaller.
- A lot of app workflow belongs in the PTB, not in one huge Move function.

## 54. Access Control Patterns

Best patterns:

- AdminCap object.
- RoleCap objects.
- Per-object ownership.
- Derived per-user object.
- Custom transfer rules.
- Publisher authority.
- Witness proofs.
- Multisig or DAO custody over caps.

Weaker patterns:

- Hardcoded address.
- Mutable vector allowlist in a shared object for everything.
- Frontend-only restrictions.
- Event-based authorization.

Address checks are not forbidden. They are just less composable and should be used deliberately.

## 55. Common Contract Types

### User-Owned State

Use address-owned objects.

Examples:

- Profile.
- Game character.
- Inventory.
- Vault.
- Credential.
- User settings.

### Global Protocol State

Use shared object.

Examples:

- Marketplace.
- AMM pool.
- Lending pool.
- Registry.
- Game lobby.

### Read-Only Config

Use immutable object.

Examples:

- Metadata.
- Constants object.
- Published ruleset.

### Escrow

Use wrapping.

Examples:

- Swap request wraps item.
- Listing wraps asset.
- Vault wraps locked object.

### Per-User Registry

Use derived objects when parallelism matters.

Examples:

- Per-user vault.
- Per-market account.
- Per-game player state.

### Fungible Token

Use coin framework.

Examples:

- App token.
- Reward token.
- Receipt token.
- LP token.

### NFT

Use custom object with display metadata and maybe transfer policy.

Examples:

- Art collectible.
- Game item.
- Badge.
- Ticket.

## 56. Marketplace Design

Marketplace choices:

- Kiosk-based.
- Shared marketplace object with listings.
- Escrow object per listing.
- Derived listing object per asset.

Avoid one massive shared object if every buy/sell updates the same map.

Better:

- Shared config object.
- Per-listing owned/shared/derived object.
- Events for indexing.
- Kiosk for standard NFT sales.

Payment:

- Take exact payment coin.
- Split fees.
- Return or transfer proceeds.
- Delete listing after fill.
- Emit sale event.

## 57. Game Design

Sui fits game assets well because assets are objects.

Patterns:

- Character object owned by player.
- Equipment wrapped in character.
- Marketplace/kiosk for item transfers.
- Shared game state for lobbies or maps.
- Immutable ruleset object.
- Events for game history.
- Randomness entry functions for fair generation.
- Derived per-player state for scalable registries.

Avoid:

- One shared object for all players.
- Mutable metadata without authority checks.
- Randomness functions callable through arbitrary wrappers.

## 58. DeFi Design

Sui DeFi often uses shared objects because pools are global.

Patterns:

- Shared pool object.
- Coins passed by value.
- Balances stored internally.
- LP token via coin framework.
- Oracle objects.
- Admin cap for parameters.
- Version field for migrations.
- Events for swaps/deposits/withdrawals.

Watch:

- Coin type parameters.
- Rounding.
- Slippage checks.
- Oracle freshness.
- Shared object contention.
- Flash loan receipt safety.
- Upgrade governance.

## 59. Identity And Auth

Sui ecosystem includes:

- Addresses and key schemes.
- zkLogin.
- Multisig.
- Intent signing.
- Address aliases.

Smart contract patterns:

- Capability object > raw address list.
- Signature verification for delegated actions.
- Nonce object or dynamic field for replay protection.
- Deadline timestamp.
- Bind signature to object IDs and chain.

## 60. Storage Design Patterns

Ask:

- Is data needed onchain by Move logic?
- Is data only for UI/history?
- Does every update need shared consensus?
- Can it be split by user/key?
- Can it be immutable?
- Can it be stored as events plus current summary?

Onchain:

- Current state.
- Authority.
- Assets.
- Balances.
- Rules needed by contracts.

Offchain/indexed:

- Historical logs.
- Search metadata.
- Analytics.
- UI caches.
- Leaderboards unless trustless settlement needs them.

## 61. Migration Design

If a package may upgrade:

- Add `version` to shared state.
- Add `migrate_v1_to_v2` functions.
- Gate migrations by admin cap.
- Emit migration events.
- Prevent repeated migrations.
- Preserve old invariants.
- Include tests using old-shaped state if possible.

Example:

```move
public fun migrate(state: &mut State, _: &AdminCap) {
    assert!(state.version == 1, EWrongVersion);
    state.version = 2;
}
```

## 62. Production Deployment Notes

Before publish:

- Build clean.
- Test clean.
- Review public APIs.
- Review abilities.
- Review transfer rules.
- Review admin caps.
- Review upgrade plan.
- Review object display.
- Review events.
- Review docs.
- Dry-run publish if possible.

After publish:

- Record IDs.
- Verify objects.
- Verify package modules.
- Transfer caps to secure custody.
- Fund operational accounts.
- Update frontend config.
- Run smoke tests.

## 63. Sui Ecosystem Areas

Current Sui docs cover:

- Core Sui Move and framework.
- Sui CLI.
- SDKs.
- GraphQL/gRPC/RPC.
- Kiosk.
- DeepBook.
- Payment Kit.
- zkLogin.
- Walrus.
- Nautilus.
- Sagat.
- Randomness.
- Time.
- Cryptography.
- Tokenized assets.
- Permissioned assets.

For smart contract developers, the most immediate ecosystem pieces are:

- Sui Framework.
- TypeScript SDK.
- dApp Kit.
- Kiosk.
- GraphQL/gRPC data access.
- Wallet standard.
- DeepBook for DeFi integrations.

## 64. Practical Build Order

For a new Sui app:

1. Model objects.
2. Pick ownership per object.
3. Define capabilities.
4. Define public functions.
5. Define PTB flows.
6. Add events.
7. Add tests.
8. Add display metadata if user-facing objects exist.
9. Add deployment scripts/config.
10. Build frontend PTBs.
11. Add indexer/query path.
12. Review upgrade/security.

## 65. The Most Important Sui Habit

Think in objects first.

For each object, write down:

- Type name.
- Fields.
- Owner.
- Who can create it.
- Who can mutate it.
- Who can transfer it.
- Whether it can be frozen.
- Whether it can be wrapped.
- Whether it has dynamic fields.
- Whether it is shared.
- Whether it needs display metadata.
- What events mention it.
- What happens on upgrade.

If that object table is clear, the Move code usually becomes much easier.

## 66. Sources

Primary references:

- https://docs.sui.io/
- https://docs.sui.io/getting-started/onboarding/sui-install
- https://docs.sui.io/develop/write-move/
- https://docs.sui.io/develop/write-move/sui-move-concepts
- https://docs.sui.io/develop/write-move/move-best-practices
- https://docs.sui.io/develop/objects/
- https://docs.sui.io/develop/objects/object-ownership/
- https://docs.sui.io/develop/objects/dynamic-fields
- https://docs.sui.io/develop/objects/derived-objects
- https://docs.sui.io/develop/objects/display/
- https://docs.sui.io/develop/transactions/
- https://docs.sui.io/references/ptb-commands
- https://docs.sui.io/references/sui-api
- https://docs.sui.io/references/sui-sdks
- https://move-book.com/
- https://github.com/MystenLabs/sui/releases
