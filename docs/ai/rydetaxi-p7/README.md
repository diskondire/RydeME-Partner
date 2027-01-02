# P7 RydeTaxi developer handover

2 January 2027 · Private build 9 · Live sessions 328–330 · **Integration pending**

[Performance fix proposal](PERFORMANCE.md) · [Development changelog and evidence](CHANGELOG.md) · [Project coordination](../MASTER-COORDINATION.md)

**Start here.** The next RydeTaxi task is to measure and reduce the synchronous fitted-kit check at rental transitions. Fleet Centre received game control after session 330. Coordinate with its owner before another live run. Leave keyboard changes with Fleet Centre until the owner resumes that work.

This publication records private work. It does not install build 9 or make it available from a checkout. The GitHub documentation baseline was `55e7845`. Obtain the private normal-timer build from the P7 coordinator before porting changes. The original P4 booking snapshot and early offline patches predate the live fixes.

## What the player should experience

1. Open Partner → Vehicles → RydeTaxi. Browse Fleet, Add-ons and My Rental in the yellow Fleet Centre layout. The regular Partner rental theme remains separate.
2. Away from VCIA, select a model and review Standard or Taxi waiver. A remote request starts a **10-minute** window and sets a route. There is no charge or guaranteed vehicle yet. Cancelling from the phone requires confirmation.
3. Arrive on foot at the VCIA yard. The depot checks parked stock. A successful match prepays the first period once. An early match preserves the request deadline. A late match leaves at least two minutes to collect. Cancellation before pickup refunds a confirmed prepayment. An uncharged request needs no refund.
4. Alternatively, open Studio at the depot. Browse actual parked taxis and orbit the selected vehicle. If it disappears, reselect. Never spawn a replacement or silently swap a quoted vehicle.
5. Enter the matched cab. Rental time runs in **30-minute** periods at the wheel. Review receipts in Billing history. For repair, go offline and park in the VCIA Taxi Centre bay. Auto Repair has a stationary delay and coverage rules. Crossing a damage threshold alone should not immediately debit the player.
6. Return at the depot for free collection or park offline near a usable sidewalk and review paid collection, including any repair charge. Confirmation should close the phone, start exit and request Maria. Verify the attendant and quote before charging. Track boarding and departure separately.

## Integration map

Paths below are relative to the private `scripts/rydeme/lib` tree. Compare against the current Fleet Centre work before applying individual changes.

| Area | Inspect first | Preserve |
| --- | --- | --- |
| Depot and lease lifecycle | `dispatch/tiers.luau`, `vehicles/cabs.luau` | Model, fitted kit, exact entity, ownership, deadlines and single settlement |
| Partner phone | `ui/fleet.luau`, `ui/screen.luau` | Provider-specific navigation, cancellation guard, shared countdown and billing views |
| Depot presentation | `ui/office.luau`, `ui/taxi_studio.luau` | Camera cleanup, drag, native Cancel and Partner Office behavior |
| Receipts | Locate `taxi_billing.luau` and its callers | Driver-scoped history, outstanding balance, replay protection and failure recovery |

## Next developer checklist

- Compare shared modules against Fleet Centre first. Preserve pending work, settings, profiles and garage assets. Check module registration and imports together. A successful script reload alone does not establish that the intended menu opened.
- Use the private build 9 snapshot as the comparison point. Its normal `dispatch/tiers.luau` SHA-256 is `96D2037CE0316E8CE10E7073D2740C60C145BFCC29EBCC33D76685447571CF16`. Exclude the temporary test build. Verify normal periods after every accelerated run.
- Run stock, stale selection, cancellation, refund, failed attendant, damage, partial payment and Partner regressions. Then follow the [measurement plan](PERFORMANCE.md). Retest free return on the integrated build because its cleanup changed after session 328.
- Verify ordinary keyboard taps and left-drag after reopening. Test walking across the yard boundary, a last-second match, streaming loss, an empty yard and a profile switch during checkout. Confirm no stale camera, lease or duplicate debit survives.
- Owner direction for development and QA allows using in-game funds without imposing a player-balance spending cap. Preserve production affordability checks, debt collection and receipt accuracy. Never edit the wallet to manufacture a pass.
- On a regression, restore the matching complete private snapshot and verify module versions and normal timers. Preserve player data. Reconcile uncertain charges before retrying.

Private evidence index for the coordinator — `P7-offline/qa/live328/REPORT.md`, `qa/live329/REPORT.md`, `merge323/QA-BUILD6.md`, `merge323/profile9.mjs` and `merge323/perf-build*.log` under the same P7 root. The early offline runner is documented in `qa/README.md`. These local artifacts, screenshots and runtime backups are excluded from this publication.
