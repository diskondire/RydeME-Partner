# P2 Vehicle Ownership · Revision 02

**Owner-approved UI reference. Pricing remains provisional.** This handoff covers the interactive design only. Implementation is on hold pending owner coordination with the Settings developer. No runtime, deployment, save or wallet changes are included.

Open [Review.html](Review.html) from a local checkout for 30 screens or [index.html](index.html) for the interactive flow. No build or server is required. See the [implementation specification](Specification.md), [navigation diagram](Flow.svg) and [ownership research](../../research/vehicle-ownership/README.md).

## Development handoff

- Keep Fleet Centre navigation and use My Vehicles as a local sub-tab. No new notifications. Reuse existing rental management. Keep insurance for owned vehicles distinct from rental protection.
- The default unlock target is **10 successful qualifying rental payments**, configurable. Count successful renewals without requiring a return. Keep the purchase offer in Fleet Centre. Preserve the option to rent and credit eligible paid upgrades once.
- All displayed prices, rates, discounts, fees, premiums, deductibles and coverage examples are fixtures. Do not copy them into production configuration. The transaction and incident states demonstrate UI outcomes only. Native custody, claims, recovery, wallet safety and persistence remain unverified.
- Start with the Landstalker XL at eight payments. Rent, confirm the sample rental, simulate a renewal, then choose Vehicle details and Purchase. Store and retrieve at the office. Use the gallery to start independent insurance, incident and failure scenarios.

## File map

| Location relative to this directory | Purpose |
|---|---|
| index.html, ownership.css | Fleet layout, responsive canvas and UI components |
| app.js, protection.js | Browser-only navigation, scenarios and mock settlements |
| assets/fleet.js | 53 catalogue fixtures with exact model key strings |
| assets/word.png, assets/icons.png | Partner wordmark and six-icon strip |
| assets/Inter.ttf, assets/Inter-OFL.txt | Inter font and license |
| assets/previews.js | UI icon offsets and fallback vehicle illustrations |
| [Existing Stanier image](../../../rydeme-partner/scripts/rydeme/media/rentals/stanier.png) | Empty garage backdrop, reused directly |
| renders/, Flow.svg, Flow.png | Repository-safe review frames and navigation diagram |

The approved owner gallery uses local vehicle captures and native thumbnails. This repository copy substitutes labelled class illustrations, preserving selection and pricing behavior. For a local provider, populate window.nativePics with image URLs indexed by exact model key before assets/previews.js runs. Optional window.showroomViews entries use the viewTemplates format in app.js. Keep captures and extracted art outside Git. Native implementation should request visible models only and use the existing showroom camera. Do not ship the browser fixtures or fallback illustrations as gameplay assets.

## Reproduce the review

With Node, Playwright and its Chromium browser available, run `node render.cjs` from this directory. Optionally set P2_BROWSER to the local browser executable. The script overwrites the preview renders, prints layout and transaction checks and exercises keyboard and alternate viewport sizes. These are browser checks only.
