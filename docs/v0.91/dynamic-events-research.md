# Dynamic events in GTA VI for RydeME Partner

**Research date:** 31 December 2026  
**Status:** Feasibility research only; no implementation or native acceptance.  
**Owner-requested filing:** v0.91. This filing does not approve a roadmap change.  
**Publication baseline:** [develop a207c0d003f987b7d6cde71746e2df442998da73](https://github.com/diskondire/RydeME-Partner/commit/a207c0d003f987b7d6cde71746e2df442998da73), verified at filing time; offline Luau CI passed. The original research could not establish the exact HEAD it inspected, so the publication baseline is not a claim about the original research revision.

## Executive assessment

A RydeME-owned dynamic-event director is feasible in principle using documented VISE/Luau primitives. There is no verified supported API for launching arbitrary Rockstar interactive events by identifier. Use custom ride-event state machines as the primary design, and treat native-event detection/reuse as a separate experimental track.

| Approach | Evidence / recommendation |
| --- | --- |
| Launch Rockstar IE_* events | Unproven; do not depend on this |
| Observe native world activity | Plausible; validate individual natives and effects |
| Reuse game entities/scenarios | Possible where ownership is clear |
| Custom Luau event state machines | Recommended primary architecture |
| Spawn event-specific entities | Documented tracked spawning; native testing required |
| Global spawn interception | Documented VISE capability; avoid initially due to compatibility risk |

## RAGE tools and Rockstar event architecture

[RAGE tools](https://rage.tools/) exposes compiled script programs and their native-call relationships, natives and hashes, parser structures, locations/interiors, scenarios, crimes, weather, peds, vehicles, objects and other asset categories. It is a reverse-engineering reference, not a supported event SDK. Some native names are tentative or unnamed; a mapped hash is not proof of semantics or safe invocation.

[LeonidaPedia random-event analysis](https://leonidapedia.wiki/code/how/random-events) reports 174 programs carrying IE_ mission keys, including IE_CCRASH (Car Crash). Its interpretation is that events are individual programs operating as state machines over named actors, vehicles, props and trigger areas supplied by world data. Researcher-identified names include VI_GET_SCRIPT_ENTITY_BY_NAME, VI_GET_SCRIPT_VEHICLE_BY_NAME, VI_GET_SCRIPT_PERSCHAR_BY_NAME and VI_GET_SCRIPT_AREA_BY_NAME. These are research leads, not verified production calls. The analysis does not resolve global event selection or frequency, which may reside in engine/trigger data. See also [World Events shared library](https://leonidapedia.wiki/code/programs/worldevents).

```text
World/mission data (trigger areas, named actors, vehicles, props)
    -> IE_* program
    -> retrieve named entities
    -> evaluate world/player conditions
    -> advance internal state
    -> resolve and clean up
```

Verified database evidence: exposed data categories and script/native relationships. Reverse-engineering interpretation: named-entity state machines. Unverified: a generic launch/detection interface for arbitrary Rockstar events. The client-rendered RAGE tools interface prevented reliable extraction of individual event/native search results during this research.

## VISE capabilities

The research identified VISE 1.2.2 (30 December 2026, release commit f7af7c8) as the latest visible release, not necessarily the current main tip. RydeME stable v0.7 documentation referenced VISE 1.2.1. Verify the installed runtime and exact upstream revision before any trial. GTA VI native catalogue build: 1.0.2.1.

| Documented primitive | Proposed use |
| --- | --- |
| vise.on_tick | Eligibility polling and lifecycle advancement |
| vise.on_unload | Mod-owned cleanup safety net; verify actual behavior |
| vise.events | Internal semantic pub/sub, not Rockstar world-event API |
| vise.storage | Optional persistent cooldown/history |
| vise.native.call | Build-validated world observations and owned entity operations |
| VISE::_CREATE_PED_TRACKED / _CREATE_VEHICLE_TRACKED / _CREATE_OBJECT_TRACKED | Exact creation ownership |
| VISE::_CREATE_RESULT / _CREATE_RELEASE | Retrieve exact result and release request |
| vise.spawn | Ambient spawn interception; experimental only |
| Offline Mod Test Kit | Simulate lifecycle with fake natives |

Validate names, hashes, signatures and ABI hazards against the exact runtime catalogue and VISE validator; documentation on main may differ from released behavior. The event bus has bounded delivery/recursion and automatic subscription cleanup. Proposed internal names such as rydeme:event:started, rydeme:event:resolved and rydeme:event:aborted are custom namespaces, not game identifiers.

Sources: [VISE modding guide](https://github.com/letilav0/VISE/blob/main/docs/modding-guide.md), [Luau cookbook](https://github.com/letilav0/VISE/blob/main/docs/luau-cookbook.md), [ABI](https://github.com/letilav0/VISE/blob/main/docs/abi.md), [spawn interception](https://github.com/letilav0/VISE/blob/main/docs/spawn-intercept.md), [releases](https://github.com/letilav0/VISE/releases).

## Integration architecture

Reuse existing dispatch, demand, passenger controller, progressive boarding, safety, routing, fare/settlement, UI/receipts and diagnostics. Treat an event as a dispatch modifier or ride subtype, not a second mission framework. Preserve explicit acceptance, accepted quotes, safety precedence, ownership, route validation and Developer isolation.

```text
GTA VI world state + RydeME state
    -> compact observation snapshot
    -> eligibility and candidate scoring
    -> event director (cooldowns, exclusivity, budgets)
    -> event lifecycle
    -> existing dispatch/passenger/safety/routing/settlement adapters
    -> cleanup, telemetry, cooldown
```

See [Master Specification](https://github.com/diskondire/RydeME-Partner/blob/develop/docs/ai/master-specification.md) and [Master Coordination](https://github.com/diskondire/RydeME-Partner/blob/develop/docs/ai/MASTER-COORDINATION.md). Revalidate current integration points before coding.

## Candidate events

| Concept | Trigger | Additional entities | Phase |
| --- | --- | --- | --- |
| Rain pickup surge | Rain, high demand, idle driver | None | PoC |
| Airport arrival rush | VCIA proximity and demand/time gate | Existing riders | PoC |
| Venue closing wave | Nightlife area and time window | Existing riders | PoC |
| Rider changed pickup | Blocked/unsafe curb on accepted ride | None | Phase 2 |
| Stranded rider | Eligible quiet roadside | One tracked ped | Phase 2 |
| Breakdown rescue ride | Suitable roadside and service eligibility | Ped plus prop/vehicle | Later |
| Native-event-aware pickup | Verified nearby world event | Usually none | Experimental |

Airport Arrival Rush is the recommended first zero-extra-entity trial because existing airport/hotel logic, location demand and RydeVans infrastructure provide integration points. Illustrative, unapproved configuration: idle driver, VCIA, demand >= 1.25, verified clear wanted/safety state, 900-second cooldown, exclusive ride-world-event group, standard or van offer, optional 1.10 fare modifier. Never change an already accepted quote. These values are design examples, not approved balancing.

Stranded Rider is the next ownership trial: reserve event slot, submit tracked ped spawn, bind exact handle, offer ride, release on decline or failure, hand off to normal passenger controller on acceptance, settle once and clean up. Never delete nearby ambient peds based on proximity/model alone.

Native-world-aware dispatch should initially observe a verified world condition (crime, explosion, scenario or named entity) only as an eligibility input; no direct Rockstar script launching.

## Lifecycle, ownership and safety

```text
DISCOVER -> ELIGIBLE -> RESERVED -> PREPARE -> OFFER -> ACTIVE
              |            |          |         |       |
           invalid      busy       failure   decline  unsafe/invalid
              |            |          |         |       |
             IDLE         IDLE        +---------+-------+-> ABORT/CLEANUP
                                                        |
ACTIVE -> RESOLVED -> CLEANUP -> COOLDOWN <-------------+
```

Eligibility snapshot: driver and ride state, vehicle/service eligibility, wanted/safety status, world position, time/weather, demand, recent event history and entity budget. Missing safety telemetry must not be interpreted as clear.

Use per-event, per-location/category and global cooldowns. Session-local cooldowns are the simplest default; persistent history requires owner approval. Start with one active event, one preparing event, one or two event-owned peds and no event-owned vehicles. Ordinary rides should remain dominant; safety and active rides take precedence.

Each event instance records its ID, lifecycle state, start time, owned entity handles, pending spawn request IDs, route/blip IDs, subscription tokens and any previous state requiring restoration. Cleanup must be idempotent on completion, decline, timeout, cancellation, entity disappearance and unload. Explicitly verify ownership and request lifetime, including handoff to the existing passenger controller. Do not manipulate or delete ambient entities without proven ownership.

## Performance

Suggested initial eligibility cadence: 250–1000 ms, rather than per rendered frame. Gate expensive route validation and streaming/spawn preparation behind cheap eligibility checks; stage creation submissions and instrument each stage. Treat these intervals and budgets as proposals requiring measurement.

Historical RydeME reports documented synchronous ped-creation spikes: roughly 23–48 ms in earlier reports and 19–22 ms in later RydeME gameplay measurements. The standalone reproduction had not yet independently reproduced the spike in native gameplay at the reported stage. Do not infer current performance from these older builds or from reduced native-call counts. Recheck released fixes and collect matched native frame-time measurements. Sources: [VISE issue #378](https://github.com/letilav0/VISE/issues/378), [issue #484](https://github.com/letilav0/VISE/issues/484).

## Staged proof of concept

| Stage | Acceptance condition |
| --- | --- |
| Research freeze | Exact develop SHA, game build, VISE runtime/revision and CI recorded |
| Pure Luau event core | Deterministic catalogue and state-machine offline tests |
| Eligibility | Mock snapshots prove selection, exclusions and cooldowns |
| Zero-extra-entity PoC | Airport or nightlife demand event works without new spawning |
| Entity PoC | One tracked stranded rider, exact handle, reliable cleanup |
| Native UAT | Owner-authorized GTA VI session with separate gameplay evidence |
| Stress pass | Repeated eligibility/spawn/abort cycles without leaks |
| Integration review | Dispatch/safety/settlement compatibility and owner approval |
| Rollback | Feature disabled or baseline restored; ordinary rides unaffected |

Offline cases: eligibility lost mid-preparation, ordinary ride starts, wanted state, unsafe pickup, spawn timeout, entity disappearance, hot reload, duplicate trigger, cooldown behavior, route failure, decline, cancellation, payment failure and normal cleanup. Validate native identifiers statically, but do not confuse fake-native tests with actual spawning, boarding, visual behavior or cleanup.

Native evidence should record exact game/host/mod build and separately log actual entity appearance, tracked handle confirmation, boarding, cleanup, failed cases and timing. No native gameplay evidence was produced by this research.

Rollback: feature gate off by default for the trial, no persisted ride/payment schema changes, no Rockstar world-data overrides and no global spawn filters in the initial implementation. Disable the module or revert the isolated change without touching existing player stores.

## Decisions requiring owner approval

- Developer-only trial versus commercial rides.
- Event fare modifiers and accepted quote rules.
- Persistent versus session-local cooldowns.
- Whether ambient entities may ever be adopted instead of observed.
- Whether native IE_* detection/reuse warrants further research.
- Entity and event concurrency budgets.
- Idle-only offers versus interruption of ordinary dispatch.
- Failure effects on streaks, cancellation allowances and safety cancellation policy.
- Any global spawn interception.

## Evidence limitations and next action

The original Deep Research report could not retrieve exact live HEAD SHAs for RydeME develop or VISE main, nor reliably inspect individual client-rendered RAGE tools event/native search results. The filing-time RydeME SHA above was subsequently verified through GitHub; it does not retroactively identify the original research snapshot. VISE release f7af7c8 is not asserted to be main HEAD. No PoC, offline experiment or native gameplay test was performed for this report. All event examples, budgets and configuration values are proposals.

Recommended next step after owner approval: verify exact runtime/catalogue and current source, implement a feature-gated zero-extra-entity event director prototype, then separately prove tracked ownership and cleanup. Keep Rockstar native-event reuse a distinct research track.

This document is a condensed Markdown transcription of the completed Deep Research report, with its source links, findings, proposed architecture, limitations and approval gates retained. No runtime, release or central research-register changes are authorized by this filing.
