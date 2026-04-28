module grindfi_boost::payments;

use sui::balance::{Self, Balance};
use sui::clock::{Self, Clock};
use sui::coin::{Self, Coin};
use sui::event;
use sui::object::{Self, ID, UID};
use sui::sui::SUI;
use sui::transfer;
use sui::tx_context::{Self, TxContext};

const CURRENT_VERSION: u64 = 1;
const BPS_DENOMINATOR: u64 = 10_000;
const DEFAULT_BOOST_PRICE_MIST: u64 = 1_000_000_000;
const DEFAULT_BOOST_MULTIPLIER_BPS: u64 = 15_000;
const DEFAULT_BOOST_DURATION_MS: u64 = 604_800_000;
const MAX_BOOST_MULTIPLIER_BPS: u64 = 100_000;
const MAX_BOOST_DURATION_MS: u64 = 7_776_000_000;
const MAX_TASK_ID_BYTES: u64 = 128;

const EPaused: u64 = 0;
const EInvalidBoostPayment: u64 = 1;
const EInvalidTaskPayment: u64 = 2;
const EInvalidBoostConfig: u64 = 3;
const EInsufficientTreasury: u64 = 4;
const EInvalidTaskId: u64 = 5;
const EZeroAmount: u64 = 6;

public struct AdminCap has key {
    id: UID,
}

public struct State has key {
    id: UID,
    version: u64,
    paused: bool,
    boost_price_mist: u64,
    boost_multiplier_bps: u64,
    boost_duration_ms: u64,
    boost_config_version: u64,
    treasury: Balance<SUI>,
}

public struct StateCreated has copy, drop {
    state_id: ID,
    admin: address,
    boost_price_mist: u64,
    boost_multiplier_bps: u64,
    boost_duration_ms: u64,
    boost_config_version: u64,
    version: u64,
}

public struct BoostPurchased has copy, drop {
    state_id: ID,
    user: address,
    amount_mist: u64,
    multiplier_bps: u64,
    duration_ms: u64,
    purchased_at_ms: u64,
    boost_config_version: u64,
    version: u64,
}

public struct TaskInteractionPaid has copy, drop {
    state_id: ID,
    user: address,
    task_id: vector<u8>,
    amount_mist: u64,
    version: u64,
}

public struct BoostConfigUpdated has copy, drop {
    state_id: ID,
    admin: address,
    old_price_mist: u64,
    new_price_mist: u64,
    old_multiplier_bps: u64,
    new_multiplier_bps: u64,
    old_duration_ms: u64,
    new_duration_ms: u64,
    boost_config_version: u64,
}

public struct PauseStatusChanged has copy, drop {
    state_id: ID,
    admin: address,
    paused: bool,
}

public struct TreasuryWithdrawn has copy, drop {
    state_id: ID,
    admin: address,
    recipient: address,
    amount_mist: u64,
    remaining_treasury_mist: u64,
}

public struct AdminCapTransferred has copy, drop {
    admin: address,
    recipient: address,
}

fun init(ctx: &mut TxContext) {
    let admin = tx_context::sender(ctx);
    let admin_cap = AdminCap { id: object::new(ctx) };
    transfer::transfer(admin_cap, admin);

    let state = new_state(
        DEFAULT_BOOST_PRICE_MIST,
        DEFAULT_BOOST_MULTIPLIER_BPS,
        DEFAULT_BOOST_DURATION_MS,
        ctx,
    );
    let state_id = object::id(&state);

    event::emit(StateCreated {
        state_id,
        admin,
        boost_price_mist: DEFAULT_BOOST_PRICE_MIST,
        boost_multiplier_bps: DEFAULT_BOOST_MULTIPLIER_BPS,
        boost_duration_ms: DEFAULT_BOOST_DURATION_MS,
        boost_config_version: 1,
        version: CURRENT_VERSION,
    });

    transfer::share_object(state);
}

public entry fun purchase_boost(
    state: &mut State,
    payment: Coin<SUI>,
    clock: &Clock,
    ctx: &mut TxContext,
) {
    assert_not_paused(state);

    let amount_mist = coin::value(&payment);
    assert!(amount_mist == state.boost_price_mist, EInvalidBoostPayment);

    balance::join(&mut state.treasury, coin::into_balance(payment));

    event::emit(BoostPurchased {
        state_id: object::id(state),
        user: tx_context::sender(ctx),
        amount_mist,
        multiplier_bps: state.boost_multiplier_bps,
        duration_ms: state.boost_duration_ms,
        purchased_at_ms: clock::timestamp_ms(clock),
        boost_config_version: state.boost_config_version,
        version: state.version,
    });
}

public entry fun pay_task_interaction(
    state: &mut State,
    task_id: vector<u8>,
    expected_amount_mist: u64,
    payment: Coin<SUI>,
    ctx: &mut TxContext,
) {
    assert_not_paused(state);
    assert!(expected_amount_mist > 0, EZeroAmount);
    assert!(task_id.length() > 0 && task_id.length() <= MAX_TASK_ID_BYTES, EInvalidTaskId);

    let amount_mist = coin::value(&payment);
    assert!(amount_mist == expected_amount_mist, EInvalidTaskPayment);

    balance::join(&mut state.treasury, coin::into_balance(payment));

    event::emit(TaskInteractionPaid {
        state_id: object::id(state),
        user: tx_context::sender(ctx),
        task_id,
        amount_mist,
        version: state.version,
    });
}

public entry fun set_boost_config(
    _: &AdminCap,
    state: &mut State,
    price_mist: u64,
    multiplier_bps: u64,
    duration_ms: u64,
    ctx: &mut TxContext,
) {
    assert_valid_boost_config(price_mist, multiplier_bps, duration_ms);

    let old_price_mist = state.boost_price_mist;
    let old_multiplier_bps = state.boost_multiplier_bps;
    let old_duration_ms = state.boost_duration_ms;

    state.boost_price_mist = price_mist;
    state.boost_multiplier_bps = multiplier_bps;
    state.boost_duration_ms = duration_ms;
    state.boost_config_version = state.boost_config_version + 1;

    event::emit(BoostConfigUpdated {
        state_id: object::id(state),
        admin: tx_context::sender(ctx),
        old_price_mist,
        new_price_mist: price_mist,
        old_multiplier_bps,
        new_multiplier_bps: multiplier_bps,
        old_duration_ms,
        new_duration_ms: duration_ms,
        boost_config_version: state.boost_config_version,
    });
}

public entry fun pause(_: &AdminCap, state: &mut State, ctx: &mut TxContext) {
    set_pause_status(state, true, tx_context::sender(ctx));
}

public entry fun unpause(_: &AdminCap, state: &mut State, ctx: &mut TxContext) {
    set_pause_status(state, false, tx_context::sender(ctx));
}

public entry fun withdraw(
    _: &AdminCap,
    state: &mut State,
    amount_mist: u64,
    recipient: address,
    ctx: &mut TxContext,
) {
    assert!(amount_mist > 0, EZeroAmount);
    assert!(balance::value(&state.treasury) >= amount_mist, EInsufficientTreasury);

    let withdrawn = coin::from_balance(balance::split(&mut state.treasury, amount_mist), ctx);
    let remaining_treasury_mist = balance::value(&state.treasury);

    transfer::public_transfer(withdrawn, recipient);

    event::emit(TreasuryWithdrawn {
        state_id: object::id(state),
        admin: tx_context::sender(ctx),
        recipient,
        amount_mist,
        remaining_treasury_mist,
    });
}

public entry fun transfer_admin_cap(admin_cap: AdminCap, recipient: address, ctx: &mut TxContext) {
    event::emit(AdminCapTransferred {
        admin: tx_context::sender(ctx),
        recipient,
    });
    transfer::transfer(admin_cap, recipient);
}

public fun state_id(state: &State): ID {
    object::id(state)
}

public fun version(state: &State): u64 {
    state.version
}

public fun is_paused(state: &State): bool {
    state.paused
}

public fun boost_price_mist(state: &State): u64 {
    state.boost_price_mist
}

public fun boost_multiplier_bps(state: &State): u64 {
    state.boost_multiplier_bps
}

public fun boost_duration_ms(state: &State): u64 {
    state.boost_duration_ms
}

public fun boost_config_version(state: &State): u64 {
    state.boost_config_version
}

public fun treasury_balance_mist(state: &State): u64 {
    balance::value(&state.treasury)
}

fun new_state(
    price_mist: u64,
    multiplier_bps: u64,
    duration_ms: u64,
    ctx: &mut TxContext,
): State {
    assert_valid_boost_config(price_mist, multiplier_bps, duration_ms);

    State {
        id: object::new(ctx),
        version: CURRENT_VERSION,
        paused: false,
        boost_price_mist: price_mist,
        boost_multiplier_bps: multiplier_bps,
        boost_duration_ms: duration_ms,
        boost_config_version: 1,
        treasury: balance::zero(),
    }
}

fun assert_not_paused(state: &State) {
    assert!(!state.paused, EPaused);
}

fun assert_valid_boost_config(price_mist: u64, multiplier_bps: u64, duration_ms: u64) {
    assert!(price_mist > 0, EInvalidBoostConfig);
    assert!(
        multiplier_bps >= BPS_DENOMINATOR && multiplier_bps <= MAX_BOOST_MULTIPLIER_BPS,
        EInvalidBoostConfig,
    );
    assert!(duration_ms > 0 && duration_ms <= MAX_BOOST_DURATION_MS, EInvalidBoostConfig);
}

fun set_pause_status(state: &mut State, paused: bool, admin: address) {
    state.paused = paused;
    event::emit(PauseStatusChanged {
        state_id: object::id(state),
        admin,
        paused,
    });
}

#[test_only]
public fun init_for_testing(
    price_mist: u64,
    multiplier_bps: u64,
    duration_ms: u64,
    ctx: &mut TxContext,
): (AdminCap, State) {
    (
        AdminCap { id: object::new(ctx) },
        new_state(price_mist, multiplier_bps, duration_ms, ctx),
    )
}

#[test_only]
public fun destroy_for_testing(admin_cap: AdminCap, state: State): u64 {
    let AdminCap { id: admin_id } = admin_cap;
    object::delete(admin_id);

    let State {
        id,
        version: _,
        paused: _,
        boost_price_mist: _,
        boost_multiplier_bps: _,
        boost_duration_ms: _,
        boost_config_version: _,
        treasury,
    } = state;

    object::delete(id);
    balance::destroy_for_testing(treasury)
}
