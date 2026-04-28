#[test_only]
module grindfi_boost::payments_tests;

use grindfi_boost::payments::{Self, AdminCap, State};
use sui::balance;
use sui::clock;
use sui::coin::{Self, Coin};
use sui::event;
use sui::sui::SUI;
use sui::tx_context::{Self, TxContext};

const ADMIN: address = @0xA;
const USER: address = @0xB;
const RECIPIENT: address = @0xC;

const BOOST_PRICE: u64 = 1_000_000_000;
const BOOST_MULTIPLIER_BPS: u64 = 15_000;
const BOOST_DURATION_MS: u64 = 604_800_000;

#[test]
fun init_for_testing_sets_expected_defaults() {
    let mut ctx = new_ctx(ADMIN, 0);
    let (admin_cap, state) = setup(&mut ctx);

    assert!(payments::version(&state) == 1, 0);
    assert!(!payments::is_paused(&state), 0);
    assert!(payments::boost_price_mist(&state) == BOOST_PRICE, 0);
    assert!(payments::boost_multiplier_bps(&state) == BOOST_MULTIPLIER_BPS, 0);
    assert!(payments::boost_duration_ms(&state) == BOOST_DURATION_MS, 0);
    assert!(payments::boost_config_version(&state) == 1, 0);
    assert!(payments::treasury_balance_mist(&state) == 0, 0);

    let remaining = payments::destroy_for_testing(admin_cap, state);
    assert!(remaining == 0, 0);
}

#[test]
fun purchase_boost_accepts_exact_payment() {
    let mut ctx = new_ctx(USER, 1);
    let (admin_cap, mut state) = setup(&mut ctx);
    let mut clock = clock::create_for_testing(&mut ctx);
    clock::set_for_testing(&mut clock, 1_700_000_000_000);

    payments::purchase_boost(&mut state, sui_coin(BOOST_PRICE, &mut ctx), &clock, &mut ctx);

    assert!(payments::treasury_balance_mist(&state) == BOOST_PRICE, 0);
    assert!(event::num_events() == 1, 0);

    clock::destroy_for_testing(clock);
    let remaining = payments::destroy_for_testing(admin_cap, state);
    assert!(remaining == BOOST_PRICE, 0);
}

#[test, expected_failure(abort_code = 1)]
fun purchase_boost_rejects_wrong_payment() {
    let mut ctx = new_ctx(USER, 2);
    let (admin_cap, mut state) = setup(&mut ctx);
    let clock = clock::create_for_testing(&mut ctx);

    payments::purchase_boost(&mut state, sui_coin(BOOST_PRICE - 1, &mut ctx), &clock, &mut ctx);

    clock::destroy_for_testing(clock);
    let remaining = payments::destroy_for_testing(admin_cap, state);
    assert!(remaining == 0, 0);
}

#[test]
fun pay_task_interaction_accepts_exact_expected_payment() {
    let mut ctx = new_ctx(USER, 3);
    let (admin_cap, mut state) = setup(&mut ctx);

    payments::pay_task_interaction(
        &mut state,
        b"join-discord",
        250_000_000,
        sui_coin(250_000_000, &mut ctx),
        &mut ctx,
    );

    assert!(payments::treasury_balance_mist(&state) == 250_000_000, 0);
    assert!(event::num_events() == 1, 0);

    let remaining = payments::destroy_for_testing(admin_cap, state);
    assert!(remaining == 250_000_000, 0);
}

#[test, expected_failure(abort_code = 2)]
fun pay_task_interaction_rejects_amount_mismatch() {
    let mut ctx = new_ctx(USER, 4);
    let (admin_cap, mut state) = setup(&mut ctx);

    payments::pay_task_interaction(
        &mut state,
        b"daily-checkin",
        250_000_000,
        sui_coin(200_000_000, &mut ctx),
        &mut ctx,
    );

    let remaining = payments::destroy_for_testing(admin_cap, state);
    assert!(remaining == 0, 0);
}

#[test, expected_failure(abort_code = 5)]
fun pay_task_interaction_rejects_empty_task_id() {
    let mut ctx = new_ctx(USER, 5);
    let (admin_cap, mut state) = setup(&mut ctx);

    payments::pay_task_interaction(
        &mut state,
        b"",
        1,
        sui_coin(1, &mut ctx),
        &mut ctx,
    );

    let remaining = payments::destroy_for_testing(admin_cap, state);
    assert!(remaining == 0, 0);
}

#[test]
fun admin_can_update_boost_config() {
    let mut ctx = new_ctx(ADMIN, 6);
    let (admin_cap, mut state) = setup(&mut ctx);

    payments::set_boost_config(&admin_cap, &mut state, 2_000_000_000, 20_000, 1_209_600_000, &mut ctx);

    assert!(payments::boost_price_mist(&state) == 2_000_000_000, 0);
    assert!(payments::boost_multiplier_bps(&state) == 20_000, 0);
    assert!(payments::boost_duration_ms(&state) == 1_209_600_000, 0);
    assert!(payments::boost_config_version(&state) == 2, 0);
    assert!(event::num_events() == 1, 0);

    let remaining = payments::destroy_for_testing(admin_cap, state);
    assert!(remaining == 0, 0);
}

#[test, expected_failure(abort_code = 3)]
fun admin_config_rejects_zero_price() {
    let mut ctx = new_ctx(ADMIN, 7);
    let (admin_cap, mut state) = setup(&mut ctx);

    payments::set_boost_config(&admin_cap, &mut state, 0, 20_000, BOOST_DURATION_MS, &mut ctx);

    let remaining = payments::destroy_for_testing(admin_cap, state);
    assert!(remaining == 0, 0);
}

#[test, expected_failure(abort_code = 0)]
fun pause_blocks_boost_purchase() {
    let mut ctx = new_ctx(ADMIN, 8);
    let (admin_cap, mut state) = setup(&mut ctx);
    payments::pause(&admin_cap, &mut state, &mut ctx);

    let mut user_ctx = new_ctx(USER, 9);
    let clock = clock::create_for_testing(&mut user_ctx);
    payments::purchase_boost(&mut state, sui_coin(BOOST_PRICE, &mut user_ctx), &clock, &mut user_ctx);

    clock::destroy_for_testing(clock);
    let remaining = payments::destroy_for_testing(admin_cap, state);
    assert!(remaining == BOOST_PRICE, 0);
}

#[test]
fun unpause_allows_user_flow_again() {
    let mut ctx = new_ctx(ADMIN, 10);
    let (admin_cap, mut state) = setup(&mut ctx);
    payments::pause(&admin_cap, &mut state, &mut ctx);
    payments::unpause(&admin_cap, &mut state, &mut ctx);

    let mut user_ctx = new_ctx(USER, 11);
    let mut clock = clock::create_for_testing(&mut user_ctx);
    clock::set_for_testing(&mut clock, 1_700_000_000_000);
    payments::purchase_boost(&mut state, sui_coin(BOOST_PRICE, &mut user_ctx), &clock, &mut user_ctx);

    assert!(payments::treasury_balance_mist(&state) == BOOST_PRICE, 0);

    clock::destroy_for_testing(clock);
    let remaining = payments::destroy_for_testing(admin_cap, state);
    assert!(remaining == BOOST_PRICE, 0);
}

#[test]
fun admin_can_withdraw_treasury() {
    let mut ctx = new_ctx(ADMIN, 12);
    let (admin_cap, mut state) = setup(&mut ctx);
    let mut clock = clock::create_for_testing(&mut ctx);

    payments::purchase_boost(&mut state, sui_coin(BOOST_PRICE, &mut ctx), &clock, &mut ctx);
    payments::withdraw(&admin_cap, &mut state, 400_000_000, RECIPIENT, &mut ctx);

    assert!(payments::treasury_balance_mist(&state) == 600_000_000, 0);

    clock::destroy_for_testing(clock);
    let remaining = payments::destroy_for_testing(admin_cap, state);
    assert!(remaining == 600_000_000, 0);
}

#[test, expected_failure(abort_code = 4)]
fun withdraw_rejects_insufficient_treasury() {
    let mut ctx = new_ctx(ADMIN, 13);
    let (admin_cap, mut state) = setup(&mut ctx);

    payments::withdraw(&admin_cap, &mut state, 1, RECIPIENT, &mut ctx);

    let remaining = payments::destroy_for_testing(admin_cap, state);
    assert!(remaining == 0, 0);
}

fun setup(ctx: &mut TxContext): (AdminCap, State) {
    payments::init_for_testing(BOOST_PRICE, BOOST_MULTIPLIER_BPS, BOOST_DURATION_MS, ctx)
}

fun new_ctx(sender: address, hint: u64): TxContext {
    tx_context::new_from_hint(sender, hint, 0, 0, 0)
}

fun sui_coin(amount: u64, ctx: &mut TxContext): Coin<SUI> {
    coin::from_balance(balance::create_for_testing<SUI>(amount), ctx)
}
