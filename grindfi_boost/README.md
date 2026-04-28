# GrindFi Boost Sui Contract

Minimal Sui Move payment and treasury contract for the GrindFi rewards app.

## V1 Scope

Backend owns:

- task definitions
- points
- leaderboard
- boost application logic
- reward accounting

Contract owns:

- SUI boost payments
- SUI paid task interactions
- treasury balance
- admin-controlled boost configuration
- pause/unpause
- withdrawal
- events used by the backend as proof

## Package

- Package name: `grindfi_boost`
- Main module: `grindfi_boost::payments`
- Shared object: `payments::State`
- Admin object: `payments::AdminCap`

## Main Calls

```move
purchase_boost(state, payment, clock, ctx)
pay_task_interaction(state, task_id, expected_amount_mist, payment, ctx)
set_boost_config(admin_cap, state, price_mist, multiplier_bps, duration_ms, ctx)
pause(admin_cap, state, ctx)
unpause(admin_cap, state, ctx)
withdraw(admin_cap, state, amount_mist, recipient, ctx)
transfer_admin_cap(admin_cap, recipient, ctx)
```

## Events

- `StateCreated`
- `BoostPurchased`
- `TaskInteractionPaid`
- `BoostConfigUpdated`
- `PauseStatusChanged`
- `TreasuryWithdrawn`
- `AdminCapTransferred`

## Notes

- The contract stores no tasks on-chain.
- The contract stores no per-user points or boost records on-chain.
- `purchase_boost` requires exact payment equal to current boost price.
- `pay_task_interaction` requires exact payment equal to the frontend/backend-provided expected amount.
- Backend should verify event type, package ID, state ID, sender, amount, task ID, and transaction success before assigning points.

## Integration Docs

- Testnet deployment: `deployments/testnet.md`
- Backend integration: `BACKEND_INTEGRATION.md`

## Commands

This package currently targets Testnet dependencies.

When Sui CLI is installed:

```bash
sui move build --build-env testnet
sui move test --build-env testnet
sui client publish
```
