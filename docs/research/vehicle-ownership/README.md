# P2 — Vehicle ownership: findings and Codex handoff

Date: 2027-01-02 (SGT). Status: research/planning only; owner requested handoff and findings, not runtime implementation. Initial inspected develop checkpoint: 95410cbfc5ed09ed4017b1bd6b8e5b48c6060e4b. Re-fetch develop and record the exact current SHA and CI before starting.

## Owner scope
- Rent-to-Own system and permanent vehicle ownership.
- Rental history tracking and purchase discounts based on accumulated rentals.
- Purchase credits for previously purchased upgrades.
- Owned vehicle management and retrieval.
- Persistent ownership across game restarts.

## Findings and evidence boundaries
- The existing rental-office QA document (docs/ai/RYDEME-RENTAL-OFFICE-QA.md) describes a rental office, vehicle bay, clearance/ground checks, return, repair, waiver and separate taxi hubs. It explicitly lists live checks still required; do not treat the document as proof of native acceptance.
- rydeme-partner/scripts/rydeme/lib/career/profiles.luau uses vise.storage.get/set, the rdyeme_profiles_v1 key, guarded table reads, successful-write checks and separate Developer preferences. It distinguishes Lucia, Jason and Developer and has a unified migration fixture guard. This is a useful existing persistence pattern, not proof of durable vehicle ownership or atomic wallet transactions.
- The repository contains vehicle database, seat and cab modules. Inspect actual rental lifecycle, spawn/release authority, wallet/payment implementation, upgrade state and storage migration before designing integration. The inspected economy/taxi.luau is a fare negotiation/meter module, not evidence of purchase functionality.
- Mod-managed ownership appears technically feasible in principle: persist a logical asset record and reconstruct a vehicle at an approved retrieval point. No native garage, exact configuration restoration, crash-safe payment or restart persistence has been proven for this feature.
- Native Rockstar garage/personal vehicle registration is a separate unverified research question. Verify current installed VISE version, upstream bindings and signatures; do not assume GTA V natives exist or behave identically in GTA VI.

## Proposed gameplay (not approved balancing)
Rent a catalogue vehicle -> complete legitimate paid rental usage -> accumulate history/credit -> unlock a purchase offer -> explicitly accept and pay -> convert the rental or create an owned asset safely -> My Vehicles -> store/retrieve through rental office. Declining must not remove earned credits or force purchase.
Track by stable catalogue ID/model and profile; track physical ownership by unique asset ID, not model hash, plate or transient entity handle. Confirm whether repeat rentals of the same model or exact configuration should pool credits. Do not count menu clicks, failed/refunded rentals, simulated rides, or immediate return/re-rent exploits. Define a qualifying rental using verified payment and meaningful usage; evaluate completed paid bookings or distance/time with the owner.
Illustrative only: offer after 10 qualifying rentals; 60% of eligible base rental payments credited, capped at 30% of base retail price. Insurance, repairs, fines, refunds and deposits excluded. Example: $28,000 base, 15 rentals at $350, $3,150 rental credit. If the configured vehicle includes $2,000 of eligible upgrades already paid, gross configured price $30,000 minus $2,000 upgrade credit minus $3,150 rental credit = $24,850. Do not subtract upgrade credits from a base price that never included those upgrades; cap credits against eligible value, avoid stacking or negative prices, and retain an auditable quote. Actual prices, threshold, credit percentage, eligibility and offer frequency require owner approval. No retroactive credits without reliable transaction records. No automatic purchase.
Owned vehicles no longer pay rental fees; preserve service eligibility, profile restrictions, existing taxi-only hubs and rental-office-only ordinary vehicle retrieval. No new interiors. Keep taxi isolation and avoid changes to dispatch, fares and ride types. Insurance, damage recovery, sale, financing, direct purchase and fleet size limits require policy review rather than silent implementation.

## Recommended architecture to evaluate
1. Versioned per-profile ledger: unique settled rental event IDs, catalogue ID, eligible paid amount, refunds, qualification, upgrade purchase receipts, credit used. Separate normal profiles; Developer uses disposable simulation. Keep history bounded or aggregated without losing credit correctness or idempotency.
2. Owned asset record: unique asset ID, owner/profile, catalogue/model identifier, purchase transaction, configuration (only fields proven readable/restorable), status, condition/insurance policy, revision. Never persist raw entity handles as durable identity. Use explicit states such as stored, deployed, recovery-required, destroyed (policy pending).
3. Purchase quote: immutable eligible-credit snapshot, upgrade valuation and final price; revalidate profile, funds, rental, revision and quote on confirmation. Investigate whether payment and ownership can share an atomic commit. If not, design durable transaction intents, reconciliation and fail-closed handling; never blindly retry ambiguous debits or spawn duplicates. No real wallet testing during research.
4. Retrieval: reuse approved rental-office spawn clearance and model acquisition safeguards; track one live instance per asset; commit only verified transitions. Do not delete occupied or unrelated ambient vehicles. On restart reconcile stale deployed state without assuming the old entity survives or blindly respawning it. Define safe recovery if a vehicle is lost, destroyed or still present through a native save. Preserve upgrades only where round-trip verified.
5. UI: existing Vehicle Services/Rentals surface with My Vehicles, rental history, credit progress, purchase offer/confirmation, stored/deployed/recovery states. Reuse existing renderer, navigation and artwork. No UI implementation in this research task.

## Codex handoff — research only
Use an isolated worktree from verified origin/develop. Read docs/ai/MASTER-COORDINATION.md, docs/ai/master-specification.md, rental-office QA, relevant current rental source, existing tests and upstream VISE documentation/source. Record exact SHA, installed/API version if accessible, and relevant file/line references. Do not repeat completed rental catalogue research.
A. Trace rental start/payment/return/refund, upgrade purchase and profile/reset lifecycle; identify authoritative transaction IDs, actual schemas, durable writes, and source-to-runtime paths. Determine whether sufficient historical records exist.
B. Map native getter/setter coverage for model, plate, colours, liveries/decals, modification slots, extras, condition and taxi equipment. Identify unsupported fields and safe fallback. Check native personal vehicle/garage registration, persistence, retrieval and cleanup independently. Record exact signatures and evidence, not guesses.
C. Propose a versioned ownership schema, migration/rollback, credit accounting, ownership/retrieval state machine, transaction journal and reconciliation design. Identify duplicate/charge risks and whether existing wallet API can support safe purchase. Compare mod-managed vs native ownership and recommend the least risky path.
D. Produce a test matrix and minimal isolated POC design; offline mocks may be used for research if isolated and non-deploying. Native POC requires separate owner authorization, exclusive control and safe backup. Do not launch GTA, change runtime files, deploy, edit saves, charge real funds, manipulate ambient vehicles, or publish a release.
E. Return evidence-backed findings, exact reusable modules and limitations, recommended scope/order, open owner decisions and acceptance criteria. Stop at research checkpoint; do not start implementation. Update this topic document with results through the existing research publication workflow; no master specification or Trello status changes without authorization.

## Proposed acceptance matrix (not executed)
| Test | Expected |
| --- | --- |
| Failed/refunded rental and duplicate event | No credit; a valid event counted once |
| Qualifying rentals reach threshold | One eligible offer; no automatic debit |
| Upgrade credit | Credited once against included eligible value; no negative price |
| Decline/insufficient funds | No debit or ownership change |
| Confirm purchase / repeat confirm | One debit, one asset, no duplicate rental charge |
| Interrupted debit/write and restart | Reconcile or fail closed; no duplicate charge or asset |
| Store/retrieve with blocked bay | No spawn/charge/state loss |
| Full GTA restart and retrieval | Same logical asset and verified supported configuration; no extra instance |
| Character switch / Developer | No cross-profile assets, credits or real payment |
| Destroyed/abandoned vehicle | Explicit recovery state; no free duplication |
| Legacy upgrade, corrupt store, reset, rollback | Preserve existing records; reject unsafe writes; documented recovery |
| Existing taxi/rental/dispatch regression | Existing behavior unchanged |

## Open decisions / blockers
Qualifying rental definition, offer threshold and economics, model-level vs exact-configuration credit, upgrade valuation, insurance/destroyed vehicle policy, fleet cap and direct purchase remain proposals. Native garage access, exact configuration restoration and durable wallet reconciliation remain unverified. No game tests, CI certification of this feature or implementation were performed. Recommended first milestone: mod-managed ownership feasibility, with native integration optional only after proof.
