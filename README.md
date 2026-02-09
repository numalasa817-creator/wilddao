WildDAO lets supporters sponsor animals using on-chain STX deposits and participate in simple DAO governance. Sponsorships mint non-transferable “adoption positions” tracked in-contract; voting power is proportional to total sponsored STX. Proposals can configure DAO parameters, add/deactivate animals, and make treasury payouts.

Note: No cross-contract calls or traits are used. All logic is self-contained in a single Clarity contract.

## Core Ideas
- Sponsor animals with STX; funds accrue to the contract treasury and each animal’s funded total.
- Receive a non-transferable adoption position (ID) for each sponsorship.
- Vote on proposals with weight equal to your total sponsored STX.
- DAO can update settings, manage animals, and approve treasury payouts.

## Key Features
- Add animals with goals, fund them via sponsorships, and deactivate when appropriate.
- Governance with proposals (config change, animal mgmt, payout) and on-chain voting window.
- Quorum and majority checks before executing proposals.
- Simple, clean, single-contract architecture.

## Contract Summary
- Globals: owner, dao-active, min-quorum, voting-period, proposal-count, animal-count, position-count.
- Maps:
  - `animals` (id → {name, species, goal, funded, active})
  - `positions` (id → {owner, animal-id, amount, created-at})
  - `balances` (principal → total-sponsored)
  - `proposals` (id → details including kind, args, window, tallies)
  - `votes` ((proposal-id, voter) → {support, weight})
- Public/Read-only Functions:
  - Sponsor, list animals, list positions by owner, proposal lifecycle, governance parameters, and tallies.

## Governance
- Anyone can propose while DAO is active; pre-activation, only owner may propose.
- Voting power = sum of all your position amounts (in uSTX) at vote time.
- Min quorum (uSTX of votes) and simple majority required to pass.
- Executable proposal kinds:
  1. Config: update `min-quorum` or `voting-period`.
  2. Animal mgmt: add, deactivate, update goal.
  3. Payout: transfer STX from treasury to a recipient principal.

## Build and Check
- Create contract scaffolding: `clarinet contract new wilddao`
- Put code in `contracts/wilddao.clar`.
- Validate: `clarinet check`

## Constraints
- No cross-contract calls or traits.
- Single `.clar` contract, clean syntax, >= 200 lines.
- Uses only Clarity core functions and `stx-transfer?` to move STX.

## Security & Notes
- Sponsorships are non-refundable by design.
- Carefully review quorum/period defaults before activating DAO in production.
- This is a minimal reference implementation; extend as needed.
