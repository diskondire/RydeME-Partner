# RydeTaxi performance fix proposal

[Developer handover](README.md) · [Test history](CHANGELOG.md)

**Decision requested** — instrument the remaining synchronous fitted-kit reads first. If they dominate transition time, pursue a supported faster VISE lookup. Keep the existing fresh validation before any payment, transfer of control or entity release.

## Evidence from the private build

| Observation | Result | Interpretation |
| --- | --- | --- |
| Session 328 rental ticks | Arrival 32.2 ms, pickup 21.8 ms, return 26.7 ms, cleanup 19.9 ms | Spikes clustered around state changes |
| Session 328, two 120-sample windows | Reserved Luau p95 0.921 ms, stable Studio p95 2.226 ms | Short steady-state samples cannot exclude entry hitches |
| Single direct read on a parked candidate | 39.52 ms of a 40.22 ms diagnostic | A fitted-kit read can stall a frame. One measurement cannot establish typical cost |
| Session 329 rental ticks | Pickup, renewal and settlement 21.7 ms each, release 21.5 ms | Build 9 still has expensive transitions |
| Offline fitted-kit calls, build 8 → 9 | Crowded stock scan 11 → 3, paid flow 19 → 16, free flow 17 → 16 | Less repeated work. Counts are not frame times |

The independent audit traced the candidate to `Cabs.taxiFit` in `vehicles/cabs.luau`, which calls `VISE::_GET_VEHICLE_MOD_KIT_HASH`. Inspect callers in `dispatch/tiers.luau`, especially `payRental`, pickup, collection and crew release. The earlier VISE source reviewed is not proof of the installed implementation. Other native calls, streaming, UI and storage remain possible contributors. Existing throttled tick logs cannot attribute every spike.

Build 9 already sorts candidates by distance, rejects bad condition early, skips farther matches once an eligible nearer cab is known and uses lighter checks while browsing and preparing collection. Preserve those improvements.

## Proposed implementation order

1. **Measure without changing decisions.** Add a development-only in-memory buffer. Record frame, transition, candidate count, probe count, elapsed time per probe, total rental tick and outcome. Time stock enumeration, camera work, billing writes and attendant work separately. Flush after the trial. Avoid per-frame disk writes, personal data and extra native reads for logging.
2. **Remove only proven duplicate work.** If the same cab is checked twice during one uninterrupted read-only decision, pass the result down that call chain. Discard it on yield, new scan, handle or model change, ownership change, profile change or mutation. Keep a fresh authoritative check at every irreversible boundary. Spread passive preview work across frames and show checking while pending. A single blocking native call cannot be split by a Lua frame budget.
3. **Escalate the native path if confirmed.** Ask the VISE maintainer for a supported low-cost fitted-kit read or a batched asynchronous result with identity information. Do not assume that API exists. Reject stale completions using request generation and exact cab identity. Revalidate at commit. If verification fails, hold or cancel without charging, granting keys or releasing another entity.
4. **Roll out independently.** Compare the same route with instrumentation only, then each change separately. Keep a switch back to build 9 behavior. Roll back on a wrong cab, missed refund, duplicate debit, leaked worker or camera, or degraded normal Fleet Centre behavior.

## Acceptance plan

Use the same game build, location and camera. Record warm and cold runs separately. Repeat at least 30 times per transition for screening and collect 100 or more before interpreting p99. Compare empty, ordinary and crowded yards. Include Studio open, orbit, switch, close and reopen, remote arrival, pickup, renewal, both returns and cleanup. Capture actual frame time alongside script time.

Proposed targets for owner review are a reduction of at least 50% in matched transition p95 rental time and no rental tick above 16.7 ms in the validation sample. Report p50, p95, maximum, sample count and frames exceeding 16.7 and 33.3 ms. Report failure against either target explicitly. These targets are unverified. Keep correctness tests mandatory even if the timing improves.

Repeat with a disappearing cab, same-model replacement, interrupted attendant, failed payment and replayed confirmation. Verify zero unintended spawns, substitutions and duplicate charges. Restore standard timers, remove profiling and run one normal-timer smoke test before handoff.
