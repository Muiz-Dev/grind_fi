# GrindFi Boost Testnet Deployment

Published on Sui Testnet.

## Transaction

- Transaction digest: `23qnn4LjMgdfRw1EPk9aQXTX1XVo4iawwFVUaeexzjMG`
- Sender/Admin address: `0x02bbc3a112138ce165741877028e89b1c4b52f56986f3ebdbcc226cae94dfa7f`
- Executed epoch: `1083`

## Objects

- Package ID: `0x3ea5efaed708d42be29545bbb49ee617514f499941b51b87bc6e54cf5a86458c`
- Shared State ID: `0x17a7e7289df4b26dffd60f2b2304dd592a73a748b15302a2a0bab71cb3b1a1c4`
- Shared State initial version: `349181591`
- AdminCap ID: `0x7ce6e599eb592f7eedcdb3361a886679f9651a5258ae8138c2149d4f4e15054c`
- UpgradeCap ID: `0xc43102da58a808a0aa7a4f9af1e03371183c279930ac6de5bc27f3ccaacd0548`

## Initial Config

- Boost price: `1000000000` MIST
- Boost multiplier: `15000` bps
- Boost duration: `604800000` ms
- Config version: `1`
- Contract version: `1`

## Current Smoke-Tested State

- Treasury: `1410000000` MIST
- Paused: `false`
- Boost price: `500000000` MIST
- Boost multiplier: `20000` bps
- Boost duration: `1209600000` ms
- Config version: `2`
- Contract version: `1`

## Module

- Module: `payments`
- State type: `0x3ea5efaed708d42be29545bbb49ee617514f499941b51b87bc6e54cf5a86458c::payments::State`
- AdminCap type: `0x3ea5efaed708d42be29545bbb49ee617514f499941b51b87bc6e54cf5a86458c::payments::AdminCap`

## Smoke Tests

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
