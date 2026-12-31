# v0.8.1 — RydeME Fleet Centre rental UI proposal

**Status:** Owner requested publication for developer review on 31 December 2026. Design reference only; no runtime implementation or deployment authorized by this handoff.

## Visual reference

Open [rydeme-fleet-centre.html](rydeme-fleet-centre.html) locally in a desktop browser. The self-contained HTML is the original preview supplied to the owner. It demonstrates the layout and interaction, not the game's native UI.

## Owner requirements

- Homestead-inspired compact fleet browser, with grouped vehicle tiles, category navigation, service eligibility and a contextual selected-vehicle panel.
- Use the same design for RydeME Partner and RydeME Taxi rentals; preserve Taxi's separate operational scope and existing physical depot collection flow.
- Limit rental add-ons to Collision Damage Waiver (CDW), Full Damage Protection (FDP) and Roadside Assistance.
- Retain the existing rental management menu and behavior. The My Rental tab is an integration entry point, not a redesign.

## Proposed layout and behavior

The main screen uses a dark translucent-style surface, purple focus treatment, compact cards, fleet availability counts, current funds, and footer controls. The sidebar provides Fleet, Add-ons and My Rental. Fleet categories are Motorcycle, Economy, Executive, XL, Luxury, Vans and Taxi. Categories are presentation groupings; service eligibility is a separate filter and may overlap. Show eligible services on cards and the full eligibility list for the selected vehicle. Show unavailable vehicles as disabled; handle empty filters and invalid selections gracefully.

Use the existing canonical vehicle and dispatch eligibility rules, not the sample HTML data. Preserve current capacity policy (XL classification does not automatically increase ordinary ride passenger limits). Show only fleets available at the current depot and applicable to the installed product. Preserve existing rental ownership, billing and return behavior. Do not change dispatch eligibility by adding a presentation category.

## Rental fleet TODO — Shuttle van

- [ ] Add the Vapid Shuttle van to the rental fleet at applicable rental locations, including the airport rental location where supported.
- [ ] Display it in the Vans category and derive its actual service eligibility from the canonical vehicle registry.
- [ ] Verify vehicle model, depot spawn/collection clearance, passenger capacity, rental pricing, protection options and return flow before marking complete.

Exact depot allocation and pricing remain to be confirmed. This is a rental availability requirement, not authorization to implement a separate Shuttle service or luggage system.

## Add-on configuration

| Option | Proposed behavior |
| --- | --- |
| No damage waiver | Default existing liability |
| CDW | Reduces covered collision damage liability |
| FDP | Further reduces covered damage liability; replaces CDW |
| Roadside Assistance | Independently selectable optional assistance |

CDW and FDP are mutually exclusive in the preview; this is a design assumption, not a separately confirmed financial policy. Display a recalculated quote before handing off to the existing rental flow. Do not imply actual recovery, damage coverage, excess or settlement support until implemented and verified. All example rates, funds, vehicles, availability and protection terms are placeholders; obtain owner approval for final economic and coverage rules.

## Developer handoff and acceptance criteria

- Review this preview against the latest develop baseline and current rental implementation before coding. Translate the approved design into the existing Luau/VISE renderer using the repository UI handoff workflow; HTML is not directly executable in-game.
- Reuse existing verified vehicle artwork where available. SVG silhouettes in the preview are placeholders, not final native assets.
- Verify keyboard/controller navigation, focus, filter changes, disabled/unavailable vehicles, empty states, correct eligibility and quote calculation.
- Verify Partner and Taxi independently; avoid introducing a cross-product runtime dependency or changing Taxi dispatch/collection rules.
- Verify the existing rental management entry point, saved rentals, payment/return behavior and cancellation/back navigation remain intact. Preserve player data.
- Verify CDW/FDP exclusivity and independent roadside selection; test quote consistency and avoid duplicate charges. Native coverage and recovery feasibility remain unverified.
- Preview limitations: browser interaction and native performance have not been tested; responsive narrow layouts hide the selected-vehicle detail panel. The preview is a desktop layout reference, not evidence of implementation readiness.

No code, release, packaging or game launch changes are included in this documentation proposal.
