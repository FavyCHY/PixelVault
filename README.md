# PixelVault: On-Chain NFT Collection

PixelVault is a SIP-009 compliant NFT collection smart contract written in Clarity for the Stacks blockchain. It supports public minting, reserved minting, royalties, approvals, operator permissions, and a built-in buy-now mechanism.

The contract is designed to manage a capped NFT collection with configurable royalties and administrative controls.

---

## Overview

PixelVault is a fixed-supply NFT collection with:

* Maximum supply of 10,000 NFTs
* Configurable mint price
* Public minting toggle
* Built-in royalty system
* Token-specific royalty overrides
* Approval & operator support
* On-chain metadata tracking
* Collection locking mechanism

Each NFT is uniquely identified by a `uint` token ID.

---

## Standards Compliance

This contract implements the SIP-009 NFT trait:

* `get-last-token-id`
* `get-token-uri`
* `get-owner`
* `transfer`

It also extends the standard with:

* Operator approvals
* Token approvals
* Built-in royalty logic
* Buy-now marketplace function

---

## Collection Configuration

| Parameter       | Value          |
| --------------- | -------------- |
| Name            | PixelVault     |
| Symbol          | PVLT           |
| Max Supply      | 10,000         |
| Max Royalty     | 10% (1000 BPS) |
| Default Royalty | 2.5% (250 BPS) |

Royalty denominator: 10,000 (basis points system)

---

## Architecture

The contract includes:

* Native Clarity NFT (`define-non-fungible-token`)
* Token metadata storage map
* Approval maps (per token and per operator)
* Royalty override map
* Collection-wide configuration variables

---

## Minting

### Public Mint

Users can mint NFTs when minting is open:

```
(public-mint uri)
```

Requirements:

* Minting must be open
* Supply must not exceed MAX_SUPPLY
* URI must not be empty
* Caller pays mint price in STX

Upon success:

* NFT is minted
* Metadata stored
* Token ID increments

---

### Reserve Mint

Collection owner can mint directly to a recipient:

```
(reserve-mint recipient uri)
```

Requirements:

* Caller is collection owner
* Supply not exceeded
* URI not empty

---

## Transfers & Approvals

### Direct Transfer

```
(transfer token-id sender recipient)
```

Requirements:

* Caller must equal sender
* Sender must own token

---

### Transfer From (Approved)

```
(transfer-from token-id sender recipient)
```

Requirements:

* Caller must be approved
* Sender must own token

---

### Approve Single Token

```
(approve token-id approved)
```

Only token owner can approve.

---

### Set Operator Approval

```
(set-approval-for-all operator approved)
```

Allows operator to manage all caller’s tokens.

---

## Royalties

### Default Royalty

Stored in `royalty-bps` (basis points).
Default: 250 BPS (2.5%).

Royalty calculation:

```
royalty = sale-price × bps / 10000
```

---

### Token-Specific Royalty Override

Owner can override royalty for individual tokens:

```
(set-token-royalty-override token-id bps)
```

Constraints:

* Must not exceed MAX_ROYALTY_BPS (1000 BPS = 10%)

---

## Buy Now Mechanism

The contract includes a built-in secondary sale function:

```
(buy-now token-id max-price)
```

Behavior:

* Buyer pays mint price
* Royalty portion sent to collection owner
* Remaining proceeds sent to current owner
* NFT transferred to buyer

Checks:

* Token must exist
* Buyer cannot already own token
* max-price must be >= current price

Return value:

```
{
  price-paid: uint,
  royalty-paid: uint
}
```

---

## Admin Controls

### Set Mint Price

```
(set-mint-price new-price)
```

---

### Toggle Minting

```
(set-minting-open open)
```

---

### Set Base URI

```
(set-base-uri new-uri)
```

Blocked if collection is locked.

---

### Set Royalty BPS

```
(set-royalty-bps new-bps)
```

Must not exceed maximum.

---

### Lock Collection

```
(lock-collection)
```

Prevents future base URI changes.

---

### Transfer Ownership

```
(transfer-ownership new-owner)
```

Transfers collection control.

---

## Data Structures

### NFT

```
pixel-vault-nft uint
```

---

### Token Metadata Map

Key:

```
{ token-id: uint }
```

Value:

```
{
  uri: (string-ascii 256),
  minted-at: uint,
  minter: principal,
  edition: uint
}
```

---

### Token Approvals

Key:

```
{ token-id: uint }
```

Value:

```
{ approved: principal }
```

---

### Operator Approvals

Key:

```
{ owner: principal, operator: principal }
```

Value:

```
{ approved: bool }
```

---

### Token Royalty Overrides

Key:

```
{ token-id: uint }
```

Value:

```
{ bps: uint }
```

---

## Public Functions

### Admin

* set-mint-price
* set-minting-open
* set-base-uri
* set-royalty-bps
* set-token-royalty-override
* lock-collection
* transfer-ownership
* reserve-mint

### Public

* public-mint
* transfer
* transfer-from
* approve
* set-approval-for-all
* buy-now

---

## Read-Only Functions

* get-last-token-id
* get-token-uri
* get-owner
* get-token-metadata
* get-collection-info
* get-approved
* is-approved-for-all
* get-royalty-info

---

## Security Considerations

* Mint capped at MAX_SUPPLY
* Royalty capped at MAX_ROYALTY_BPS
* Collection owner restricted functions
* Approval cleared on transfer
* URI validation enforced
* Locking prevents metadata tampering
* Payments use native STX transfers