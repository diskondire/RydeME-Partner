# P2 Vehicle ownership · UI review 02

**Revision 02 approved for UI handoff. Pricing is provisional. Runtime work is on hold.** Offline prototype against develop f047aea2d1a0f9189f26177eb7bd33e5bf5d6522. No runtime, storage, money, CI or native validation. The shared development checkout had pending Fleet changes. The published v0.8.1 Fleet Centre HTML establishes rental scope. The later approved N1 catalogue governs grid geometry, imagery and input. The Phase 7 right-hand menu governs action hierarchy. The owner’s payment rule supersedes completed-contract examples in research.

Open [Review.html](Review.html) for 30 states or [index.html](index.html) to play through. [Navigation diagram](Flow.svg). Reload resets the in-memory scenario. Append ?goal=4 to index.html to exercise another threshold. The preview starts two payments short by default. Simulate next payment is a test control only. In game the existing payment system delivers the outcome. Rental review takes the base option for speed. Upgrades, Repairs and Insurance mark existing routes and do not simulate their internals.

## Screen contract

| Surface | Content and interaction |
|---|---|
| Fleet Centre | Keep the existing entry point, camera, class-only filters, informational service list, nine tiles, rates, availability and numbered pages. Page alone preserves selection. Vehicle details opens the selected model. Rent enters existing Add-ons and Review. Purchase replaces the secondary catalogue shortcut when eligible. Rent remains available in details. My Vehicles is local to this surface. |
| Vehicle details | Show class, rate, services, qualifying payments, progress, purchase credit and estimated or quoted price. Use the configured target in the copy and progress denominator. Cap the bar at 100%. Distinguish catalogue availability from purchase eligibility. Before unlock show a disabled Purchase with a lock. After unlock show Rent or Keep renting alongside Purchase. Returning, cancelling or declining leaves earned progress intact. |
| My Rental | Keep the actual rental payment schedule, pay-due action, upgrades, repairs, insurance and all existing return terms, including applicable collection options. Use the existing route and guards. Open Vehicle details to inspect the offer. A new qualifying renewal refreshes progress here without closing the rental. No alert, SMS or automatic purchase. |
| Confirm purchase | Show itemized signed values, final price, available and remaining balance. Insufficient funds shows the shortfall and disables confirmation. Cancel returns to the originating view. Default focus is Cancel. Preserve native confirmation hold and require release before another action. A known no-debit failure permits Refresh quote. An unknown result locks purchase until reconciliation. Never present an unverified success. |
| My Vehicles | Show a scrollable list keyed by asset ID. Each row has a model preview, make, class and text status. Selection updates the hero, upgrade value and actions. Empty state links back to Fleet. Vehicle details opens owned management. Y opens the active vehicle. Hide recurring rental charges and rental maintenance. Offer separate optional owned insurance. |
| Storage and retrieval | Stored → Retrieve → Confirm retrieval → In Use. In Use → Return to Storage → Confirm storage → Stored. Require the existing office and backend permission for both. Away, blocked bay and conflicting vehicle states explain the lock inline. Recovery Required disables actions pending authoritative reconciliation. Never offer a fee or replacement. Back leaves state unchanged. |

## Backend data requested

These are proposed fields, not existing APIs. Use stable IDs and integer currency units. Never infer a zero amount from missing data.

- **Context** — profileId, profileRevision, walletAvailable, balance, currency, atOffice, activeRentalId, activeAssetId, bayStatus, inputMode. Invalidate stale views on profile, location, rental or balance changes.
- **Catalogue** — catalogueId, modelKey as an exact 64-bit string, make, name, class, services, availability, rate, interval, previewKey, supportedViews. Rental permissions and purchase permissions are independent.
- **Progress** — profileId, creditScopeId, successfulQualifyingPayments, requiredPayments (default 10, positive configurable integer), rentalCredit, estimatedPrice, canPurchase, reason. The service deduplicates settled payment IDs, reconciles reversals and excludes failed, refunded, simulated and nonqualifying events. Initial and renewal payments use the same qualification decision. No return event needed.
- **Quote** — quoteId, revision, expiry, profileId, catalogueId, rentalId if applicable, basePrice, installedUpgradeValue, rentalCreditsApplied, paidUpgradeCreditsApplied, eligibleUpgradeIds, finalPrice, balanceBefore, balanceAfter, transition, canConfirm, reason. Display backend totals. Check that final equals base plus installed value less applied rental and upgrade credits, with a nonnegative floor. Match each eligible paid upgrade once to its included value. Exclude it from both sides if already netted. Suppress confirmation on stale, inconsistent or unavailable data.
- **Purchase** — submit quote ID and idempotency key once. Revalidate identity, eligibility, funds, configuration and revision. Disable repeat input while pending. Only a committed receipt with asset ID, new wallet revision and rental disposition can replace the rental view. Reconcile unknown outcomes before further debits or retries. Never run a second rental debit during conversion.
- **Garage** — assetId, ownerProfileId, catalogueId, configurationSummary, installedUpgradeValue, status, revision, allowedActions and disabledReason. Retrieve or store by asset ID and revision. Check office presence, bay, occupancy and existing instance again at commit. Keep previous state on refusal. Require backend verification before resolving stale entities after restart.

## Rendering and controls

Use a centered 1780 × 1000 canvas. Scale by the lesser viewport ratio and invert the same offsets for hit tests. Preserve the x962 divider. Grid origin (997,263), 238 × 194 cells, gaps 14 × 15 and 234 × 117 complete 2:1 frames. Use the original Partner wordmark, Inter, pink #FF3287, pale pink #FF89B8, mint #82E7C1 and ink #0C0A10. Keep selection pink and focus white. Render text separately from artwork. Use 21–23 unit body text, 17–19 minimum for secondary text and 36–41 for headings. Measure native glyphs and shorten or wrap labels before clipping amounts. Use plain rectangles for progress and dividers. Keep one live camera. Preview fades are illustrative. Reuse atlas icons and request only visible preview keys. Discard stale completions. Use the car or lock fallback on a missing image without changing eligibility. Target at most 340 sprites with a 400 ceiling subject to native measurement.

| Keyboard | Standard controller | Effect |
|---|---|---|
| Arrows | D-pad | Browse cards or move focus in the action list |
| Q / E | LB / RB | Change class |
| Page Up / Down | LT / RT | Change page without changing selected vehicle |
| [ / ] | L3 / R3 | Cycle available camera angles |
| Enter | A | Details or select focused action |
| G / Y | X / Y | My Vehicles or active management |
| Esc | B | Back one step or exit at Fleet |

Click labeled controls directly. Wheel pages the catalogue. Skip disabled actions and ignore repeat confirmation. Keep bindings contextual. Preserve existing Add-ons reset bindings outside P2. Browser gamepad polling uses standard mapping. Physical controller, native font/atlas limits, input isolation, hold timing and live bay behavior need in-game QA.

## Provisional economics and integration assumptions

For the rental purchase offer, only the default ten successful qualifying payments and configurable target are directed balancing inputs. All sample money, including rental rates, a 60% credit example, a $28,000 base and $1,200 fully credited upgrades, is illustrative. The example active path starts at $36,000, pays two $50 rentals and a $27,700 purchase, ending at $8,200. A standalone quote starts at $36,000 and leaves $8,300.

The mock groups by model, shows one owned entry per model, keeps a converted active vehicle In Use and starts a catalogue purchase Stored. It assumes one active vehicle. These are review assumptions. Qualification criteria, credit scope and caps, duplicate ownership, conversion safety, upgrade valuation and recovery policy require product and engineering decisions.

## Artwork and publication boundary

No new vehicle illustrations or replacement thumbnails are needed. Progress, status, lock and focus use existing primitives and icons. The empty state uses the unchanged repository image rydeme-partner/scripts/rydeme/media/rentals/stanier.png. The illustrative showroom and N1 preview files are private local review assets. Thumbnail finishes can differ from the showroom view. Do not commit extracted game imagery, local captures or the private preview bundle. The published preview uses assets/previews.js for labelled illustrations. See README.md for the image provider contract.


## Review 02 · proposed insurance and impound rules

All new terms and amounts are examples. Open My Vehicles → Vehicle details → Add insurance. Review the premium, covered event, deductible, exclusions and balance. Confirm once or cancel. Active policy → View insurance. One optional premium of $1,400 covers one future verified total loss, including submersion, with a $500 deductible. No automatic renewal or ordinary maintenance. Prior rental protection remains separate.

- **Impounded → Review release → Pay release fee → Stored.** Use a verified impound record only. The illustrated $250 release fee is excluded from insurance. Keep the policy and installed upgrades. The existing Rental Office handles settlement and later retrieval. Never treat every arrest, abandonment, missing entity or restart as an impound.
- **Destroyed → Review claim or Review restoration → Stored.** Check coverage at incident time. A $5,600 example restoration less $5,100 insurance contribution leaves $500. Uninsured owners pay the quoted restoration. Restore verified eligible upgrades without rebilling. Consume coverage only after successful claim settlement. Block retroactive purchase.
- **Unverified loss → Recovery Required.** No fee, replacement or claim consumption until the backend reconciles the asset. Check native impound custody and release authority before any duplicate can spawn. If reliable signals are unavailable leave this integration disabled.
- **Guards.** Require office presence for claim, restoration and release. Show a shortfall and disable payment when funds are insufficient. Preserve ownership and policy on cancellation or failed payment. Lock ambiguous settlements pending reconciliation. No new messages or tabs.
- **Data.** Add policyId, assetId, revision, coveredEvents, effectiveAt, claimsRemaining, premium, deductible, incidentId, kind, verifiedAt, occurredAt, custodyState, policyAtLoss, contribution, releaseFee, amountDue and allowedActions. Revalidate event order, profile and quote. Deduplicate purchases and settlements. Reconcile wallet, policy and custody transitions on restart.
- **Evidence.** Local development dispatch/fleet.luau contains rental protection pricing and excess logic. The fetched develop revision has rental waiver UI. Neither establishes native impound integration or durable ownership claims. Browser fixtures in protection.js simulate confirmed incidents separately. The policy purchase, release and claim actions operate only in memory. Review 01 is retained separately. No new bitmap artwork required.
