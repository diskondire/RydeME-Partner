# P7 RydeTaxi development changelog

[Developer handover](README.md) · [Performance proposal](PERFORMANCE.md)

This is an engineering history of the private P7 work through 2 January 2027. Build numbers refer to local integration snapshots. No release or runtime merge is implied.

## Design and offline implementation

- Reviewed Fleet Centre, phone bookings, dispatch, taxi stands, metering, fares, HUD and rewards. Kept the Partner app as the entry point. The owner selected the Fleet Centre Studio design with yellow taxi accents. No separate taxi app, rewards rewrite or new fare economy.
- Replaced the initial standalone presentation with the rental layout for fleet browsing, add-ons, review, My Rental and billing. Included Sojourn, Granger, Vivanite, Allander and Stanier G2. Model listings and verified available vehicles are different states.
- Connected the depot camera to existing parked vehicles. Added angle controls, left-drag orbit, blocked-view handling and cleanup. Removed the fallback that could prepare a vehicle and retired the player-facing rehearsal flow. Early offline rehearsal checks remain historical test evidence.
- Added fitted taxi photos, stand routing, request origin and itemized waiting charges. Reviewed stand, hail, route and rental prompts. The nearby stand instruction became “Park at the marked taxi stand.” Check remaining shared prompts in context before editing them.
- Built and independently reviewed the offline QA runner. The early audit found 12 failures that were corrected and covered by regressions. The original snapshot passed 391 stress scenarios, 40 extra handset checkouts, 13 passenger/navigation suites with two fixture adaptations and 17 Partner Office checks. These totals describe the earlier snapshot only.

## Private integration through build 6

The installed baseline initially lacked P7 Studio. Vehicles → RydeTaxi had opened Partner recovery during the prior handoff. Treat that as a routing regression case, especially with a missing or streamed-out owned car. Earlier phone and Studio screenshots predate the final rental-style revisions.

- Added a second confirmation for cancellation. Preserved the booking when confirmation expires. Aligned protection rows, cost breakdown, billing history and taxi receipts with Fleet Centre.
- Routed rented taxi repairs to the VCIA Taxi Centre. Auto Repair requires the correct bay, offline parking and a two-second delay. Waiver coverage applies at 50–84% health. The option does not authorize continuous repairs while driving.
- Added carried rent and partial collection on sign-in. Collect only what remains due, without an extra fine. Offline evidence covered $78 due, $20 recovered, $58 carried, another $78 accrued and $136 recovered once. A repeat sign-in collected $0.
- Reworked paid collection after reports of a generic cancellation and missing Maria. Show applicable repairs in the quote, close the phone, initiate exit, verify the attendant and charge once. Offline examples included $100 undamaged, $100 covered at 78% and $350 uncovered at 49%. Missing pavement, changed price, failed attendant and cancelled pickup produced no collection debit.
- Offline repair checks rejected the wrong bay and verified two separate $325 repairs without replay. These amounts are scenario results. No blanket claim about all models or the original reported live deduction.

## Builds 7–8 and session 328

- Added a ten-minute remote request. Show stock as on request until the depot finds a valid parked cab. Charge only after confirmation. Recheck player, profile, location, elevation and expiry before commitment.
- Allowed walking on foot at arrival. Preserved early deadlines, guaranteed a two-minute minimum after a late match and synchronized the overview countdown with rental details.
- **Live** — requested a Sojourn away from VCIA without a debit. The first cancellation press prompted again and timed out without cancelling. At VCIA one $50 charge was recorded. The matched cab unlocked and the driver entered. Free bay return closed the rental with a $0 receipt. The attendant boarded and drove away. Studio showed five available models and native Down changed camera target.
- **Open after this run** — intermittent input after reopen, isolated rental ticks, last-second expiry and continuous walking across the yard boundary. Prompt timeout did not exercise an actual refund.

## Build 9 and sessions 329–330

- Reduced repeated depot checks and revised native depot navigation and cancellation handling. Preserved guarded confirmation. Updated departing crew cleanup for verified free returns. Native Right moved from Sojourn to Granger and native Cancel restored gameplay twice. Short injected keyboard arrows and Backspace remained unreliable after reopening. Further input work was deferred.
- **Live session 329** — the Stanier G2 first payment was $40. Driver handoff at 234.2 seconds led to exactly one $40 renewal at 264.3 seconds. The next timer showed 28:53. Paid collection closed the phone and initiated exit. Maria was requested at 348.3 seconds and verified at 348.6. One $100 debit included $0 repairs. She was driving by 365.0 and released to traffic at 377.6. Total debits were $180.
- **Restoration** — session 330 reloaded the normal build with the temporary first-period override removed. No active rental, booking, phone or shift remained at handoff. Fleet Centre received control.
- **Offline regression** — Studio, paid and free returns, damage, delayed and failed collection, billing, stress and one-shot renewal passed. Partner regression reported 44,531 checks across 389 entries. The instrumented Studio fixture made no fitted-kit calls, so it cannot establish native performance.
- **Diagnostic exception** — the eleven-vehicle simulation needed more scan time. Both builds initially reported 121 seconds where the assertion expected 120, then showed 117 seconds correctly. Only the crowded diagnostic accepted either initial value so the remaining checks could run. Investigate rounding before closing this issue.

## Still open

Performance spikes remain the first priority. Verify ordinary keyboard and mouse behavior, billing banners that can expire behind the phone, late worker cleanup during interrupted creation, and the one-second timer discrepancy. Repeat live tests for damaged collection, covered and uncovered repair, confirmed cancellation and refund, partial recovery, changed stock and the revised free-return cleanup. Test shared Fleet Centre integration separately before declaring release readiness.
