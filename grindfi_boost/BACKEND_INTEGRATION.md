# GrindFi Boost Backend Integration

This file is the backend-facing integration guide for the deployed GrindFi Sui payment contract.

Network: Sui Testnet

## 1. Contract Identity

Use these exact IDs for the current Testnet deployment.

```text
Package ID:
0x3ea5efaed708d42be29545bbb49ee617514f499941b51b87bc6e54cf5a86458c

Shared State ID:
0x17a7e7289df4b26dffd60f2b2304dd592a73a748b15302a2a0bab71cb3b1a1c4

Shared State initial version:
349181591

AdminCap ID:
0x7ce6e599eb592f7eedcdb3361a886679f9651a5258ae8138c2149d4f4e15054c

UpgradeCap ID:
0xc43102da58a808a0aa7a4f9af1e03371183c279930ac6de5bc27f3ccaacd0548
```

The backend should never trust only the module name. Always verify the full package ID and event type.

## 2. Product Boundary

Backend owns:

- task definitions
- point rewards
- boost application logic
- leaderboard
- anti-fraud rules
- user session/account linkage
- off-chain reward accounting

Contract owns:

- SUI payment collection
- boost purchase events
- paid task interaction events
- shared treasury balance
- admin pause/unpause
- admin boost configuration
- admin withdrawals

The contract intentionally does not store tasks, points, users, leaderboard entries, or reward state.

## 3. Current Live State

After smoke testing, current state is:

```text
paused: false
treasury: 1410000000 MIST
boost_price_mist: 500000000
boost_multiplier_bps: 20000
boost_duration_ms: 1209600000
boost_config_version: 2
version: 1
```

Read state with:

```bash
sui client object 0x17a7e7289df4b26dffd60f2b2304dd592a73a748b15302a2a0bab71cb3b1a1c4
```

## 4. Event Types To Index

Full event types:

```text
0x3ea5efaed708d42be29545bbb49ee617514f499941b51b87bc6e54cf5a86458c::payments::StateCreated
0x3ea5efaed708d42be29545bbb49ee617514f499941b51b87bc6e54cf5a86458c::payments::BoostPurchased
0x3ea5efaed708d42be29545bbb49ee617514f499941b51b87bc6e54cf5a86458c::payments::TaskInteractionPaid
0x3ea5efaed708d42be29545bbb49ee617514f499941b51b87bc6e54cf5a86458c::payments::BoostConfigUpdated
0x3ea5efaed708d42be29545bbb49ee617514f499941b51b87bc6e54cf5a86458c::payments::PauseStatusChanged
0x3ea5efaed708d42be29545bbb49ee617514f499941b51b87bc6e54cf5a86458c::payments::TreasuryWithdrawn
0x3ea5efaed708d42be29545bbb49ee617514f499941b51b87bc6e54cf5a86458c::payments::AdminCapTransferred
```

Backend-critical events:

- `BoostPurchased`
- `TaskInteractionPaid`
- `BoostConfigUpdated`
- `PauseStatusChanged`

Operational/admin events:

- `StateCreated`
- `TreasuryWithdrawn`
- `AdminCapTransferred`

## 5. Event Schemas

### StateCreated

Emitted once at publish/init.

```json
{
  "state_id": "0x17a7e7289df4b26dffd60f2b2304dd592a73a748b15302a2a0bab71cb3b1a1c4",
  "admin": "0x02bbc3a112138ce165741877028e89b1c4b52f56986f3ebdbcc226cae94dfa7f",
  "boost_price_mist": "1000000000",
  "boost_multiplier_bps": "15000",
  "boost_duration_ms": "604800000",
  "boost_config_version": "1",
  "version": "1"
}
```

### BoostPurchased

Backend uses this to apply a boost to a user.

```json
{
  "state_id": "0x17a7e7289df4b26dffd60f2b2304dd592a73a748b15302a2a0bab71cb3b1a1c4",
  "user": "0x02bbc3a112138ce165741877028e89b1c4b52f56986f3ebdbcc226cae94dfa7f",
  "amount_mist": "500000000",
  "multiplier_bps": "20000",
  "duration_ms": "1209600000",
  "purchased_at_ms": "1777384986878",
  "boost_config_version": "2",
  "version": "1"
}
```

Backend interpretation:

- `user` is the Sui address that signed the transaction.
- `amount_mist` is the exact SUI amount paid into treasury.
- `multiplier_bps` is basis points. `20000` means `2.0x`.
- `duration_ms` is how long backend should keep the boost active.
- `purchased_at_ms` is read from Sui Clock inside the Move call.
- `boost_config_version` lets backend know which config was active at purchase time.

Suggested backend boost interval:

```text
boost_start_ms = purchased_at_ms
boost_end_ms = purchased_at_ms + duration_ms
multiplier = multiplier_bps / 10000
```

### TaskInteractionPaid

Backend uses this as proof of a paid task interaction.

```json
{
  "state_id": "0x17a7e7289df4b26dffd60f2b2304dd592a73a748b15302a2a0bab71cb3b1a1c4",
  "user": "0x02bbc3a112138ce165741877028e89b1c4b52f56986f3ebdbcc226cae94dfa7f",
  "task_id": "ZGFpbHktY2hlY2tpbg==",
  "amount_mist": "10000000",
  "version": "1"
}
```

Important:

- `task_id` is a `vector<u8>` in Move.
- Sui CLI/event JSON displays it as base64.
- `ZGFpbHktY2hlY2tpbg==` decodes to `daily-checkin`.

Backend can either:

- decode base64 to UTF-8 and compare with backend task IDs, or
- store/compare canonical base64 task IDs.

Recommended:

- use ASCII task IDs in frontend, such as `daily-checkin`, `x-follow`, `discord-join`.
- decode base64 on backend.
- reject decoded IDs that are not valid UTF-8 or not in the backend task table.

### BoostConfigUpdated

Backend uses this to keep config cache fresh, but boost events already include the active config at purchase time.

```json
{
  "state_id": "0x17a7e7289df4b26dffd60f2b2304dd592a73a748b15302a2a0bab71cb3b1a1c4",
  "admin": "0x02bbc3a112138ce165741877028e89b1c4b52f56986f3ebdbcc226cae94dfa7f",
  "old_price_mist": "1000000000",
  "new_price_mist": "500000000",
  "old_multiplier_bps": "15000",
  "new_multiplier_bps": "20000",
  "old_duration_ms": "604800000",
  "new_duration_ms": "1209600000",
  "boost_config_version": "2"
}
```

### PauseStatusChanged

Backend can use this to disable payment UI, but frontend should also query live state.

```json
{
  "state_id": "0x17a7e7289df4b26dffd60f2b2304dd592a73a748b15302a2a0bab71cb3b1a1c4",
  "admin": "0x02bbc3a112138ce165741877028e89b1c4b52f56986f3ebdbcc226cae94dfa7f",
  "paused": false
}
```

### TreasuryWithdrawn

Operational accounting event.

```json
{
  "state_id": "0x17a7e7289df4b26dffd60f2b2304dd592a73a748b15302a2a0bab71cb3b1a1c4",
  "admin": "0x02bbc3a112138ce165741877028e89b1c4b52f56986f3ebdbcc226cae94dfa7f",
  "recipient": "0x02bbc3a112138ce165741877028e89b1c4b52f56986f3ebdbcc226cae94dfa7f",
  "amount_mist": "100000000",
  "remaining_treasury_mist": "1410000000"
}
```

### AdminCapTransferred

Operational security event.

```json
{
  "admin": "0x...",
  "recipient": "0x..."
}
```

If this event appears, update operational assumptions about who controls admin functions.

## 6. Verification Rules

For every user reward based on an on-chain event, backend should verify:

- transaction status is success
- transaction digest has not already been processed
- event package ID equals `0x3ea5efaed708d42be29545bbb49ee617514f499941b51b87bc6e54cf5a86458c`
- event type is one of the expected full event types
- `state_id` equals `0x17a7e7289df4b26dffd60f2b2304dd592a73a748b15302a2a0bab71cb3b1a1c4`
- `user` equals the wallet/account being rewarded
- event amount matches backend expectation
- event version equals currently supported contract version, `1`

For `BoostPurchased` additionally verify:

- `amount_mist` equals the accepted boost price for the event's `boost_config_version`
- `multiplier_bps` is within backend accepted range
- `duration_ms` is within backend accepted range
- user is eligible to buy/apply boost according to backend policy
- duplicate boosts are handled according to product rules

For `TaskInteractionPaid` additionally verify:

- decode `task_id` from base64
- decoded task ID exists in backend
- task is active
- user has not already completed a one-time task
- amount matches backend task price
- event timestamp/transaction checkpoint is inside task validity window if the task has one

## 7. Idempotency

Use a unique event key:

```text
event_id = "<transaction_digest>:<event_sequence>"
```

Examples:

```text
AMmh4doNqXXNGnX5DeJr65HMX6XTW6gYoLrkBURaJeM6:0
DxySjmDUZ5ahA7Mhi9sD8CuyXo3D8fqr8Y7nsUhoWuPq:0
```

Store processed event IDs permanently.

Do not award points twice for the same event ID.

For task completion, also enforce a product-level uniqueness key:

```text
task_completion_key = "<user_address>:<task_id>"
```

For repeatable tasks:

```text
task_completion_key = "<user_address>:<task_id>:<period>"
```

## 8. Frontend Transaction Builders

### Purchase Boost

The frontend should:

- query `State`
- read `paused`
- read `boost_price_mist`
- split exact payment from selected SUI coin
- call `purchase_boost`
- pass Sui Clock object `0x6`

CLI equivalent:

```bash
sui client ptb \
  --split-coins gas "[500000000]" \
  --assign payment \
  --move-call 0x3ea5efaed708d42be29545bbb49ee617514f499941b51b87bc6e54cf5a86458c::payments::purchase_boost \
    @0x17a7e7289df4b26dffd60f2b2304dd592a73a748b15302a2a0bab71cb3b1a1c4 \
    payment.0 \
    @0x6 \
  --gas-budget 10000000
```

### Pay Task Interaction

The frontend should:

- get task ID and expected amount from backend
- split exact payment
- pass task ID as a UTF-8 string or bytes
- pass expected amount
- call `pay_task_interaction`

CLI equivalent:

```bash
sui client ptb \
  --split-coins gas "[10000000]" \
  --assign payment \
  --move-call 0x3ea5efaed708d42be29545bbb49ee617514f499941b51b87bc6e54cf5a86458c::payments::pay_task_interaction \
    @0x17a7e7289df4b26dffd60f2b2304dd592a73a748b15302a2a0bab71cb3b1a1c4 \
    '"daily-checkin"' \
    10000000 \
    payment.0 \
  --gas-budget 10000000
```

## 9. Admin CLI Commands

### Pause

```bash
sui client ptb \
  --move-call 0x3ea5efaed708d42be29545bbb49ee617514f499941b51b87bc6e54cf5a86458c::payments::pause \
    @0x7ce6e599eb592f7eedcdb3361a886679f9651a5258ae8138c2149d4f4e15054c \
    @0x17a7e7289df4b26dffd60f2b2304dd592a73a748b15302a2a0bab71cb3b1a1c4 \
  --gas-budget 10000000
```

### Unpause

```bash
sui client ptb \
  --move-call 0x3ea5efaed708d42be29545bbb49ee617514f499941b51b87bc6e54cf5a86458c::payments::unpause \
    @0x7ce6e599eb592f7eedcdb3361a886679f9651a5258ae8138c2149d4f4e15054c \
    @0x17a7e7289df4b26dffd60f2b2304dd592a73a748b15302a2a0bab71cb3b1a1c4 \
  --gas-budget 10000000
```

### Update Boost Config

```bash
sui client ptb \
  --move-call 0x3ea5efaed708d42be29545bbb49ee617514f499941b51b87bc6e54cf5a86458c::payments::set_boost_config \
    @0x7ce6e599eb592f7eedcdb3361a886679f9651a5258ae8138c2149d4f4e15054c \
    @0x17a7e7289df4b26dffd60f2b2304dd592a73a748b15302a2a0bab71cb3b1a1c4 \
    500000000 \
    20000 \
    1209600000 \
  --gas-budget 10000000
```

### Withdraw Treasury

```bash
sui client ptb \
  --move-call 0x3ea5efaed708d42be29545bbb49ee617514f499941b51b87bc6e54cf5a86458c::payments::withdraw \
    @0x7ce6e599eb592f7eedcdb3361a886679f9651a5258ae8138c2149d4f4e15054c \
    @0x17a7e7289df4b26dffd60f2b2304dd592a73a748b15302a2a0bab71cb3b1a1c4 \
    100000000 \
    @0x02bbc3a112138ce165741877028e89b1c4b52f56986f3ebdbcc226cae94dfa7f \
  --gas-budget 10000000
```

## 10. Smoke Test Ledger

These transactions were executed successfully on Testnet.

| Flow | Digest | Result |
| --- | --- | --- |
| Publish | `23qnn4LjMgdfRw1EPk9aQXTX1XVo4iawwFVUaeexzjMG` | Package, State, AdminCap, UpgradeCap created |
| Boost purchase at config v1 | `AMmh4doNqXXNGnX5DeJr65HMX6XTW6gYoLrkBURaJeM6` | Treasury + `1000000000` |
| Task interaction | `DxySjmDUZ5ahA7Mhi9sD8CuyXo3D8fqr8Y7nsUhoWuPq` | Treasury + `10000000` |
| Pause | `ATkJCZ9S36g5enNgYkNrVuVAzVgqpuRnXobmASRxPBXj` | `paused = true` |
| Paused payment rejection | `2WXVWxfpmaYtcFzSRwJc3233V1rqiaBLF3HSVLwUYgqX` | Aborted with code `0` |
| Unpause | `3JUjH1STLyvLpwU2JnsEHfBXzPQw3hMAtgpV4ALmURZw` | `paused = false` |
| Config update | `4xHdQY2TzB5fiuyWWisEg6PTgzypFzGZVaCudETjTpZj` | Config version `2` |
| Boost purchase at config v2 | `5hgRJugpFaVqA9B8D4cLoUFQQjHiaALkBh5E9NRp3wbr` | Treasury + `500000000` |
| Withdraw | `31tUQGfbHLjMwpzevK2fNsD9PbhRu5EBkgZPA1nxHdUc` | Treasury - `100000000` |

## 11. Error Codes

From `payments.move`:

```text
0 = EPaused
1 = EInvalidBoostPayment
2 = EInvalidTaskPayment
3 = EInvalidBoostConfig
4 = EInsufficientTreasury
5 = EInvalidTaskId
6 = EZeroAmount
```

Backend/frontend should map these to user-friendly messages.

Suggested messages:

- `EPaused`: Payments are temporarily paused.
- `EInvalidBoostPayment`: Boost payment amount is no longer current. Refresh and try again.
- `EInvalidTaskPayment`: Task payment amount does not match expected amount.
- `EInvalidBoostConfig`: Invalid admin boost configuration.
- `EInsufficientTreasury`: Treasury balance is too low for withdrawal.
- `EInvalidTaskId`: Task identifier is missing or too long.
- `EZeroAmount`: Amount must be greater than zero.

## 12. Amount Units

SUI uses MIST.

```text
1 SUI = 1_000_000_000 MIST
0.5 SUI = 500_000_000 MIST
0.01 SUI = 10_000_000 MIST
```

Store amounts as integer strings or bigints in backend code. Do not use floating point for money.

## 13. Security Notes

Backend must not award points based only on user-submitted transaction digest.

Required flow:

1. User submits digest to backend, or backend watches events directly.
2. Backend fetches transaction/event from trusted Sui RPC/indexer.
3. Backend confirms transaction success.
4. Backend confirms event package/type/state/user/amount/task.
5. Backend applies reward idempotently.

Do not accept:

- events from another package
- events from another state object
- failed transactions
- already-processed event IDs
- task IDs not defined by backend
- wrong amounts
- boost events with unsupported config versions

## 14. Operational Notes

The current `AdminCap` and `UpgradeCap` are owned by:

```text
0x02bbc3a112138ce165741877028e89b1c4b52f56986f3ebdbcc226cae94dfa7f
```

For production:

- move `AdminCap` to a safer admin wallet or multisig
- move `UpgradeCap` to secure custody
- define a policy for upgrades
- consider pausing before emergency upgrades
- monitor `AdminCapTransferred` and package upgrade events

## 15. Future Upgrade Ideas

Possible v2 features:

- backend signer authorization for task payments
- per-user anti-replay nonce for off-chain signed paid actions
- dedicated treasury recipient object
- optional per-user on-chain boost receipt object
- airdrop claim module with Merkle or signature proofs
- multisig/governance custody for admin operations
- event-authenticated streams if backend needs light-client verifiability

