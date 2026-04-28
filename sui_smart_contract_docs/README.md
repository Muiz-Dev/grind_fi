# Sui Smart Contract Documentation Pack

Generated in `/Users/muizdev/grind_fi/sui_smart_contract_docs` on 2026-04-28.

This folder is a working Sui smart contract reference for development on Sui Move. It is written as a practical engineering notebook: how Sui thinks about state, how to write contracts, how to test and deploy, what changed recently, and what patterns to reach for when building real applications.

## Files

- `SUI_SMART_CONTRACTS_MASTER_GUIDE.md`
  - The main guide: Sui architecture, Move on Sui, packages, objects, ownership, PTBs, storage patterns, testing, deployment, upgrades, data access, SDKs, security, and ecosystem notes.

- `SUI_MOVE_PATTERNS_AND_EXAMPLES.md`
  - Contract patterns and annotated Move snippets for owned objects, shared objects, capabilities, coins, NFTs, dynamic fields, derived objects, escrow, marketplaces, events, object display, randomness, time, and testing.

- `SUI_BUILD_CHECKLISTS.md`
  - Build, audit, testing, deployment, upgrade, frontend, data access, and incident-response checklists.

- `LOCAL_MACHINE_REPORT.md`
  - What I checked on this Mac, what Sui version is installed, and what access I have.

## Date-Stamped Latest Notes

As of 2026-04-28, after checking the official Sui documentation and MystenLabs GitHub releases:

- Latest mainnet release observed: `mainnet-v1.70.2`, published 2026-04-22, protocol version `121`.
- Latest testnet release observed: `testnet-v1.70.2`, published 2026-04-21, protocol version `121`.
- Latest devnet prerelease observed: `devnet-v1.71.0`, published 2026-04-27, protocol version `122`.
- Sui docs currently flag `JSON-RPC` as deprecated and say to migrate to `gRPC` or `GraphQL RPC` by July 2026.
- Sui docs currently flag Object Display V2 as the replacement for Object Display V1, with V1 support ending around the end of July 2026.
- The recommended installer in the current Sui docs is `suiup`, especially because it can manage Sui stack components and switch versions.

## Main Sources Used

Primary sources:

- Official Sui docs: https://docs.sui.io/
- Install Sui: https://docs.sui.io/getting-started/onboarding/sui-install
- Configure Sui client: https://docs.sui.io/getting-started/onboarding/configure-sui-client
- Build and publish package: https://docs.sui.io/getting-started/onboarding/hello-world
- Sui architecture: https://docs.sui.io/develop/sui-architecture/
- Objects: https://docs.sui.io/develop/objects/
- Object ownership: https://docs.sui.io/develop/objects/object-ownership/
- Address-owned objects: https://docs.sui.io/develop/objects/object-ownership/address-owned
- Shared objects: https://docs.sui.io/develop/objects/object-ownership/shared
- Immutable objects: https://docs.sui.io/develop/objects/object-ownership/immutable
- Wrapped objects: https://docs.sui.io/develop/objects/object-ownership/wrapped
- Party objects: https://docs.sui.io/develop/objects/object-ownership/party
- Derived objects: https://docs.sui.io/develop/objects/derived-objects
- Dynamic fields: https://docs.sui.io/develop/objects/dynamic-fields
- Object Display: https://docs.sui.io/develop/objects/display/
- Writing Move packages: https://docs.sui.io/develop/write-move/
- Package overview: https://docs.sui.io/develop/write-move/package-overview
- Move concepts: https://docs.sui.io/develop/write-move/sui-move-concepts
- Move best practices: https://docs.sui.io/develop/write-move/move-best-practices
- Transactions and PTBs: https://docs.sui.io/develop/transactions/
- PTB commands: https://docs.sui.io/references/ptb-commands
- Sui SDKs: https://docs.sui.io/references/sui-sdks
- Sui RPC: https://docs.sui.io/references/sui-api
- Move Framework reference: https://docs.sui.io/references/framework
- The Move Book: https://move-book.com/
- MystenLabs Sui GitHub releases: https://github.com/MystenLabs/sui/releases

## How To Use This Folder

Start here:

1. Read `SUI_SMART_CONTRACTS_MASTER_GUIDE.md` sections 1 through 7 to learn the Sui mental model.
2. Use `SUI_MOVE_PATTERNS_AND_EXAMPLES.md` when writing code.
3. Use `SUI_BUILD_CHECKLISTS.md` before publishing, upgrading, or shipping a frontend.
4. Use `LOCAL_MACHINE_REPORT.md` to see what is installed locally.

## Core Mental Model

Sui is not just "Solidity but in Move". The difference that matters most:

- Ethereum-style contracts usually store application state inside account or contract mappings.
- Sui stores state as typed objects.
- Each object has an ID, version, ownership, and type.
- Transactions declare which objects they touch.
- The runtime can schedule independent transactions in parallel because object dependencies are explicit.
- Smart contracts are Move packages that define the rules for creating, mutating, transferring, sharing, freezing, wrapping, and deleting objects.

So the Sui smart contract question is usually:

> What objects should exist, who should own them, which functions may mutate them, and which transaction flow composes those objects safely?

That is the lens used in the rest of the docs.
