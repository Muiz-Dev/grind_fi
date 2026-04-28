# Sui Move Patterns And Examples

Date: 2026-04-28

These examples are written as reference patterns. They are meant to show how to think and write Sui Move. Before production use, put each into a package, build with the target Sui CLI, and add tests.

## 1. Minimal Owned Object

Use for user-owned state.

```move
module examples::counter;

public struct Counter has key, store {
    id: UID,
    value: u64,
}

public fun new(ctx: &mut TxContext): Counter {
    Counter {
        id: object::new(ctx),
        value: 0,
    }
}

public fun create(ctx: &mut TxContext) {
    transfer::public_transfer(new(ctx), ctx.sender());
}

public fun increment(counter: &mut Counter) {
    counter.value = counter.value + 1;
}

public fun value(counter: &Counter): u64 {
    counter.value
}

public fun destroy(counter: Counter) {
    let Counter { id, value: _ } = counter;
    id.delete();
}
```

Notes:

- `Counter` has `key` because it is an object.
- `store` means it can be publicly transferred and stored.
- `new` returns the object for PTB composition.
- `create` is a convenience wrapper that transfers to sender.

## 2. Shared Object With Admin Capability

Use for global mutable state.

```move
module examples::shared_counter;

const ENotAuthorized: u64 = 0;

public struct AdminCap has key {
    id: UID,
}

public struct Counter has key {
    id: UID,
    value: u64,
    paused: bool,
}

public struct IncrementedEvent has copy, drop {
    counter: ID,
    value: u64,
    sender: address,
}

fun init(ctx: &mut TxContext) {
    transfer::transfer(AdminCap { id: object::new(ctx) }, ctx.sender());
    transfer::share_object(Counter {
        id: object::new(ctx),
        value: 0,
        paused: false,
    });
}

public fun increment(counter: &mut Counter, ctx: &mut TxContext) {
    assert!(!counter.paused, ENotAuthorized);
    counter.value = counter.value + 1;
    event::emit(IncrementedEvent {
        counter: object::id(counter),
        value: counter.value,
        sender: ctx.sender(),
    });
}

public fun admin_set_paused(_: &AdminCap, counter: &mut Counter, paused: bool) {
    counter.paused = paused;
}
```

Notes:

- Anyone can pass the shared `Counter` to `increment`.
- Admin control is by `AdminCap`, not by hardcoded sender.
- `AdminCap` lacks `store`, so only the defining module can use private transfer rules unless you add APIs.

## 3. Owned Object With Custom Transfer Control

Do not add `store` if public transfer is not desired.

```move
module examples::soulbound_badge;

const ENotIssuer: u64 = 0;

public struct IssuerCap has key {
    id: UID,
}

public struct Badge has key {
    id: UID,
    level: u8,
}

fun init(ctx: &mut TxContext) {
    transfer::transfer(IssuerCap { id: object::new(ctx) }, ctx.sender());
}

public fun mint(_: &IssuerCap, level: u8, recipient: address, ctx: &mut TxContext) {
    transfer::transfer(Badge { id: object::new(ctx), level }, recipient);
}

public fun level(badge: &Badge): u8 {
    badge.level
}

public fun burn(badge: Badge) {
    let Badge { id, level: _ } = badge;
    id.delete();
}
```

Notes:

- `Badge` has no `store`, so other modules cannot call `public_transfer` on it.
- The module can still transfer with `transfer::transfer`.
- This is useful for soulbound or controlled-transfer assets.

## 4. Basic NFT Object

```move
module examples::nft;

use std::string::String;

public struct MintCap has key {
    id: UID,
}

public struct NFT has key, store {
    id: UID,
    name: String,
    description: String,
    image_url: String,
}

public struct MintedEvent has copy, drop {
    id: ID,
    recipient: address,
}

fun init(ctx: &mut TxContext) {
    transfer::transfer(MintCap { id: object::new(ctx) }, ctx.sender());
}

public fun mint(
    _: &MintCap,
    name: String,
    description: String,
    image_url: String,
    recipient: address,
    ctx: &mut TxContext,
) {
    let nft = NFT {
        id: object::new(ctx),
        name,
        description,
        image_url,
    };

    let id = object::id(&nft);
    transfer::public_transfer(nft, recipient);

    event::emit(MintedEvent { id, recipient });
}
```

Production additions:

- Display V2 metadata.
- Collection object.
- Supply cap.
- Royalties or transfer policy.
- Tests for mint authorization.

## 5. Coin Creation With One-Time Witness

Shape of a custom fungible coin.

```move
module examples::my_coin;

use std::option;

public struct MY_COIN has drop {}

fun init(witness: MY_COIN, ctx: &mut TxContext) {
    let (treasury_cap, metadata) = coin::create_currency(
        witness,
        9,
        b"MYC",
        b"My Coin",
        b"Example app coin",
        option::none(),
        ctx,
    );

    transfer::public_freeze_object(metadata);
    transfer::transfer(treasury_cap, ctx.sender());
}
```

Notes:

- The one-time witness prevents arbitrary reinitialization.
- `TreasuryCap<MY_COIN>` controls minting.
- Freeze metadata if it should never change.

## 6. Minting A Coin

```move
module examples::my_coin_minter;

use examples::my_coin::MY_COIN;
use sui::coin::{Self, Coin, TreasuryCap};

public fun mint(
    cap: &mut TreasuryCap<MY_COIN>,
    amount: u64,
    recipient: address,
    ctx: &mut TxContext,
) {
    let c = coin::mint(cap, amount, ctx);
    transfer::public_transfer(c, recipient);
}

public fun mint_for_ptb(
    cap: &mut TreasuryCap<MY_COIN>,
    amount: u64,
    ctx: &mut TxContext,
): Coin<MY_COIN> {
    coin::mint(cap, amount, ctx)
}
```

Notes:

- Returning `Coin<MY_COIN>` is more composable.
- Transferring directly is convenient but less flexible.

## 7. Vault With Balance

Use `Balance<T>` inside objects.

```move
module examples::vault;

use sui::balance::{Self, Balance};
use sui::coin::{Self, Coin};

const EInsufficientBalance: u64 = 0;

public struct Vault<phantom T> has key {
    id: UID,
    balance: Balance<T>,
}

public fun new<T>(ctx: &mut TxContext): Vault<T> {
    Vault {
        id: object::new(ctx),
        balance: balance::zero(),
    }
}

public fun deposit<T>(vault: &mut Vault<T>, coin: Coin<T>) {
    vault.balance.join(coin::into_balance(coin));
}

public fun withdraw<T>(
    vault: &mut Vault<T>,
    amount: u64,
    ctx: &mut TxContext,
): Coin<T> {
    assert!(vault.balance.value() >= amount, EInsufficientBalance);
    coin::take(&mut vault.balance, amount, ctx)
}

public fun balance<T>(vault: &Vault<T>): u64 {
    vault.balance.value()
}
```

Notes:

- `Coin<T>` comes in and out.
- `Balance<T>` stays inside.
- `phantom T` marks the vault's coin type.

## 8. Exact Payment Pattern

```move
module examples::shop;

use sui::sui::SUI;
use sui::balance::{Self, Balance};
use sui::coin::{Self, Coin};

const EWrongPayment: u64 = 0;

public struct Shop has key {
    id: UID,
    price: u64,
    balance: Balance<SUI>,
}

public struct Item has key, store {
    id: UID,
}

fun init(ctx: &mut TxContext) {
    transfer::share_object(Shop {
        id: object::new(ctx),
        price: 1_000_000_000,
        balance: balance::zero(),
    });
}

public fun buy(shop: &mut Shop, payment: Coin<SUI>, ctx: &mut TxContext): Item {
    assert!(coin::value(&payment) == shop.price, EWrongPayment);
    shop.balance.join(coin::into_balance(payment));
    Item { id: object::new(ctx) }
}
```

Why exact payment:

- Frontend transaction is clearer.
- No leftover handling.
- Fewer edge cases.

If overpayment is acceptable, return change.

## 9. Overpayment With Change

```move
public fun buy_with_change(
    shop: &mut Shop,
    mut payment: Coin<SUI>,
    ctx: &mut TxContext,
): (Item, Coin<SUI>) {
    assert!(coin::value(&payment) >= shop.price, EWrongPayment);
    let paid = coin::split(&mut payment, shop.price, ctx);
    shop.balance.join(coin::into_balance(paid));
    (Item { id: object::new(ctx) }, payment)
}
```

The PTB can transfer both returned item and change.

## 10. Escrow By Wrapping

```move
module examples::escrow;

use sui::sui::SUI;
use sui::balance::{Self, Balance};
use sui::coin::{Self, Coin};

const ENotBuyer: u64 = 0;
const EWrongPayment: u64 = 1;

public struct Asset has key, store {
    id: UID,
}

public struct Listing has key {
    id: UID,
    seller: address,
    buyer: address,
    price: u64,
    asset: Asset,
}

public fun list(
    asset: Asset,
    buyer: address,
    price: u64,
    ctx: &mut TxContext,
) {
    let listing = Listing {
        id: object::new(ctx),
        seller: ctx.sender(),
        buyer,
        price,
        asset,
    };
    transfer::transfer(listing, ctx.sender());
}

public fun buy(
    listing: Listing,
    payment: Coin<SUI>,
    ctx: &mut TxContext,
): Asset {
    let Listing { id, seller, buyer, price, asset } = listing;
    assert!(ctx.sender() == buyer, ENotBuyer);
    assert!(coin::value(&payment) == price, EWrongPayment);

    id.delete();
    transfer::public_transfer(payment, seller);
    asset
}
```

Notes:

- Asset is wrapped inside listing.
- Buyer receives asset as return value; PTB transfers it.
- Seller receives SUI.
- Listing object is deleted.

## 11. Shared Marketplace With Listing Objects

Avoid storing every listing directly in one giant shared map if throughput matters.

Pattern:

- Shared marketplace holds config and fee.
- Each listing is its own object.
- Events index listings.

```move
public struct Market has key {
    id: UID,
    fee_bps: u64,
}

public struct Listing<T: key + store> has key {
    id: UID,
    seller: address,
    price: u64,
    item: T,
}

public fun create_listing<T: key + store>(
    _market: &Market,
    item: T,
    price: u64,
    ctx: &mut TxContext,
): Listing<T> {
    Listing {
        id: object::new(ctx),
        seller: ctx.sender(),
        price,
        item,
    }
}
```

Note:

- The listing can be returned and transferred to seller or shared depending on design.
- A shared market object does not need to mutate for every listing if only config is read.

## 12. Dynamic Field Registry

```move
module examples::dynamic_registry;

use sui::dynamic_field as df;

const EAlreadyExists: u64 = 0;
const EDoesNotExist: u64 = 1;

public struct Registry has key {
    id: UID,
}

public struct Record has store {
    value: u64,
}

fun init(ctx: &mut TxContext) {
    transfer::share_object(Registry { id: object::new(ctx) });
}

public fun add(registry: &mut Registry, name: vector<u8>, value: u64) {
    assert!(!df::exists(&registry.id, name), EAlreadyExists);
    df::add(&mut registry.id, name, Record { value });
}

public fun set(registry: &mut Registry, name: vector<u8>, value: u64) {
    assert!(df::exists(&registry.id, name), EDoesNotExist);
    let record: &mut Record = df::borrow_mut(&mut registry.id, name);
    record.value = value;
}

public fun remove(registry: &mut Registry, name: vector<u8>): Record {
    df::remove(&mut registry.id, name)
}
```

Note:

- Check exact API names for your target Sui version. Older code often used `exists_`; newer release notes deprecate that in favor of `exists`.

## 13. Dynamic Object Field

Use when child is an object and should remain externally visible by ID.

```move
module examples::dynamic_object_registry;

use sui::dynamic_object_field as ofield;

public struct Parent has key {
    id: UID,
}

public struct Child has key, store {
    id: UID,
    count: u64,
}

public fun add_child(parent: &mut Parent, child: Child) {
    ofield::add(&mut parent.id, b"child", child);
}

public fun increment_child(parent: &mut Parent) {
    let child: &mut Child = ofield::borrow_mut(&mut parent.id, b"child");
    child.count = child.count + 1;
}

public fun remove_child(parent: &mut Parent): Child {
    ofield::remove(&mut parent.id, b"child")
}
```

Notes:

- Child must be accessed through parent APIs after attachment.
- Direct transaction input of attached child is rejected.

## 14. Derived Object Per User Vault

```move
module examples::derived_vault;

use sui::derived_object;

const EVaultExists: u64 = 0;

public struct Registry has key {
    id: UID,
}

public struct Vault has key, store {
    id: UID,
    owner: address,
}

fun init(ctx: &mut TxContext) {
    transfer::share_object(Registry { id: object::new(ctx) });
}

public fun create_vault(registry: &mut Registry, ctx: &mut TxContext) {
    let owner = ctx.sender();
    assert!(!derived_object::exists(&registry.id, owner), EVaultExists);

    let vault = Vault {
        id: derived_object::claim(&mut registry.id, owner),
        owner,
    };

    transfer::public_transfer(vault, owner);
}

public fun assert_owner(vault: &Vault, ctx: &TxContext) {
    assert!(vault.owner == ctx.sender(), EVaultExists);
}
```

Why this is good:

- Unique vault per user.
- Offchain clients can derive vault ID.
- Vault updates do not need to mutate the registry after creation.

## 15. Transfer-To-Object Receive Pattern

```move
module examples::object_receiver;

public struct Vault has key, store {
    id: UID,
}

public struct Item has key, store {
    id: UID,
}

public fun new(ctx: &mut TxContext): Vault {
    Vault { id: object::new(ctx) }
}

public fun receive_item(vault: &mut Vault, receiving: Receiving<Item>): Item {
    transfer::public_receive(&mut vault.id, receiving)
}
```

Notes:

- A vault/object can receive assets transferred to its object ID.
- The receiver controls when to materialize the received object.

## 16. Immutable Config

```move
module examples::immutable_config;

public struct Config has key, store {
    id: UID,
    max_fee_bps: u64,
}

fun init(ctx: &mut TxContext) {
    let config = Config {
        id: object::new(ctx),
        max_fee_bps: 500,
    };
    transfer::public_freeze_object(config);
}

public fun max_fee_bps(config: &Config): u64 {
    config.max_fee_bps
}
```

Use immutable config when the values truly never change.

## 17. Party Object Shape

```move
module examples::party_object_example;

public struct Document has key, store {
    id: UID,
    version: u64,
}

public fun create_party_document(recipient: address, ctx: &mut TxContext) {
    let party = party::single_owner(recipient);
    transfer::public_party_transfer(
        Document { id: object::new(ctx), version: 1 },
        party,
    );
}

public fun bump(document: &mut Document) {
    document.version = document.version + 1;
}
```

Notes:

- Party objects are newer and should be tested against target network.
- They are useful for single-owner objects that benefit from consensus versioning.

## 18. Event Pattern

```move
module examples::events;

public struct Counter has key {
    id: UID,
    value: u64,
}

public struct CounterChangedEvent has copy, drop {
    counter: ID,
    old_value: u64,
    new_value: u64,
    sender: address,
}

public fun increment(counter: &mut Counter, ctx: &mut TxContext) {
    let old_value = counter.value;
    counter.value = old_value + 1;

    event::emit(CounterChangedEvent {
        counter: object::id(counter),
        old_value,
        new_value: counter.value,
        sender: ctx.sender(),
    });
}
```

Events should help indexers, but onchain logic should use objects.

## 19. Versioned Shared State

```move
module examples::versioned_state;

const EWrongVersion: u64 = 0;
const CURRENT_VERSION: u64 = 2;

public struct AdminCap has key {
    id: UID,
}

public struct State has key {
    id: UID,
    version: u64,
    value: u64,
}

public fun assert_current(state: &State) {
    assert!(state.version == CURRENT_VERSION, EWrongVersion);
}

public fun migrate_v1_to_v2(_: &AdminCap, state: &mut State) {
    assert!(state.version == 1, EWrongVersion);
    state.version = 2;
}
```

Use this for packages likely to upgrade.

## 20. Flash Loan Hot Potato Shape

```move
module examples::flash_loan_shape;

use sui::balance::Balance;
use sui::coin::{Self, Coin};

const EWrongRepayAmount: u64 = 0;

public struct Pool<phantom T> has key {
    id: UID,
    balance: Balance<T>,
}

public struct LoanReceipt<phantom T> {
    amount: u64,
}

public fun borrow<T>(
    pool: &mut Pool<T>,
    amount: u64,
    ctx: &mut TxContext,
): (Coin<T>, LoanReceipt<T>) {
    let coin = coin::take(&mut pool.balance, amount, ctx);
    (coin, LoanReceipt<T> { amount })
}

public fun repay<T>(
    pool: &mut Pool<T>,
    coin: Coin<T>,
    receipt: LoanReceipt<T>,
) {
    let LoanReceipt { amount } = receipt;
    assert!(coin::value(&coin) >= amount, EWrongRepayAmount);
    pool.balance.join(coin::into_balance(coin));
}
```

Because `LoanReceipt` has no abilities, it cannot be stored, copied, or dropped. The borrower must consume it in the PTB.

## 21. Signature-Gated Action Shape

Pseudocode shape:

```move
module examples::signed_action_shape;

public struct NonceBook has key {
    id: UID,
    nonce: u64,
}

public fun execute_with_signature(
    book: &mut NonceBook,
    payload: vector<u8>,
    signature: vector<u8>,
    public_key: vector<u8>,
    ctx: &mut TxContext,
) {
    // 1. Reconstruct canonical message bytes.
    // 2. Include package/domain, chain, sender, object ID, nonce, deadline.
    // 3. Verify signature with Sui crypto APIs.
    // 4. Increment nonce before or during execution.
    // 5. Execute action.
    book.nonce = book.nonce + 1;
}
```

Important:

- Bind signatures to object IDs.
- Bind to nonce.
- Bind to deadline.
- Bind to chain or domain.
- Do not sign ambiguous JSON.

## 22. Randomness Entry Shape

```move
module examples::random_shape;

public struct Game has key {
    id: UID,
}

entry fun roll(game: &mut Game, random: &Random, ctx: &mut TxContext) {
    // Use the framework randomness APIs for the target Sui version.
    // Keep the entry-only shape if docs recommend it for anti-composition safety.
}
```

Reason:

- Randomness flows can be biased if arbitrary Move code can wrap the call and branch on outputs.
- Follow the current official randomness docs for exact APIs.

## 23. Clock/Time Shape

```move
module examples::time_shape;

const ETooEarly: u64 = 0;

public struct Vesting has key {
    id: UID,
    unlock_ms: u64,
}

public fun claim(vesting: &mut Vesting, clock: &Clock) {
    let now = clock.timestamp_ms();
    assert!(now >= vesting.unlock_ms, ETooEarly);
    // release asset
}
```

Use Sui system clock, not frontend clock.

## 24. Object Display V2 Shape

Current docs recommend `sui::display_registry` for Move-created displays.

Conceptual shape:

```move
module examples::display_shape;

use std::string;

public struct NFT has key, store {
    id: UID,
    name: string::String,
    image_url: string::String,
}

fun init(ctx: &mut TxContext) {
    // Create publisher authority if needed.
    // Create Display<NFT> through display_registry APIs for target Sui version.
    // Add fields such as name, image_url, description.
    // Update version.
    // Transfer display cap to package owner/admin or secure custody.
}
```

Reason:

- Display V1 is being replaced.
- Target Object Display V2 for new projects.

## 25. Test Scenario Shape

```move
#[test_only]
module examples::counter_tests;

use examples::counter;
use sui::test_scenario as ts;

#[test]
fun test_counter_increment() {
    let alice = @0xA;
    let mut scenario = ts::begin(alice);

    {
        counter::create(ts::ctx(&mut scenario));
    };

    scenario.next_tx(alice);

    {
        let mut c: counter::Counter = scenario.take_from_sender();
        counter::increment(&mut c);
        assert!(counter::value(&c) == 1, 0);
        transfer::public_transfer(c, alice);
    };

    scenario.end();
}
```

Notes:

- Use scenario tests for ownership and transaction boundaries.
- Return objects or transfer them before ending transaction scope.

## 26. Expected Failure Test

```move
#[test, expected_failure(abort_code = ENotAuthorized)]
fun test_non_admin_rejected() {
    // Build scenario where caller lacks AdminCap.
    // Call admin function.
}
```

Test every important authorization failure.

## 27. PTB-Friendly API Design

Less composable:

```move
public fun mint_and_transfer(recipient: address, ctx: &mut TxContext) {
    transfer::public_transfer(Item { id: object::new(ctx) }, recipient);
}
```

More composable:

```move
public fun mint(ctx: &mut TxContext): Item {
    Item { id: object::new(ctx) }
}
```

Then a PTB can:

- Mint item.
- Use item in another call.
- Put it in kiosk.
- Transfer it.
- Wrap it.

Convenience wrappers are fine, but keep a composable core API.

## 28. Ability Checklist Per Struct

For each struct:

- `key`: only if it is a top-level object.
- `store`: only if it can be stored/transferred outside the module.
- `copy`: only if duplicating it is safe.
- `drop`: only if discarding it is safe.

Examples:

```move
public struct AdminCap has key {
    id: UID,
}

public struct PublicItem has key, store {
    id: UID,
}

public struct Event has copy, drop {
    id: ID,
}

public struct Receipt {
    amount: u64,
}
```

## 29. Source References

- https://docs.sui.io/develop/write-move/
- https://docs.sui.io/develop/write-move/sui-move-concepts
- https://docs.sui.io/develop/write-move/move-best-practices
- https://docs.sui.io/develop/objects/object-ownership/
- https://docs.sui.io/develop/objects/dynamic-fields
- https://docs.sui.io/develop/objects/derived-objects
- https://docs.sui.io/references/ptb-commands
- https://move-book.com/
