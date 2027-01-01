# RydeME Partner v0.7 driver guide

**Current release: [RydeME Partner v0.8 · RydeTaxi and Rentals](https://github.com/diskondire/RydeME-Partner/releases/tag/v0.8).** For the latest build, use its official manual ZIP and checksum, the [v0.8 installation and testing guide](releases/v0.8/), and confirm `v0.8.0` in `vise.log`. This guide describes the earlier v0.7 release; its instructions below are for that version.

Go online to see high-demand areas and suggestions between rides. **Demand map** and **Dispatcher alerts** start on unless you have switched them off. Go offline and open **Settings → Configuration** to change them independently. Home still shows pickup availability with both off.

[Verification and limitations](../docs/testing/0.7-uat.md) · [GitHub release](https://github.com/diskondire/RydeME-Partner/releases/tag/v0.7)

[v0.7 release files and rollback](releases/v0.7/) · [Driver guide](#driver-guide) · [Driver profiles](#driver-profiles) · [Credits](#credits)

Use **GTA VI 1.0.2.1 on Windows** with the full [VISE 1.2.1 runner](https://github.com/letilav0/VISE/releases/tag/v1.2.1). Install VISE separately. Partner depends on the shared helpers supplied with the runner.

## Passenger selection

Lucia and Jason choose riders from 745 looks across 521 models. Trip purpose influences the choice, and each profile rotates recent faces separately. The game can supply a nearby passenger when a catalogue pickup fails. Developer starts with **Strict** and offers **Unrestricted** in Runtime for comparison.

For occasional passenger conversation, go offline and open **Settings → Configuration → Passenger conversation**. It starts off. To inspect a finished ride, open **Activity → Rides**, select a receipt and choose **View ride performance**.

## Known issues

In-game checks remain open for phone button colour and focus, keyboard and controller input, allowance resets across reloads, wanted holds, payments and passenger cleanup. A passing offline test does not establish native behaviour.

Paid rides require enough room in the bank for the entire payment. An early story save without bank access can prevent payment. Partner never retries a failed or uncertain deposit in the wallet. An **Unconfirmed** result can mean money moved even if records are incomplete. Stop paid driving, preserve the current story save and storage, and compare the bank balance, earnings and receipt. Avoid resetting the profile or replaying the payment. An unresolved claim can block paid rides and resets for that driver.

Passenger spawning can cause a brief stutter. VISE Menu performance warnings remain under investigation. One pickup after a cinematic jump ended in a graphics driver crash. Its cause remains unknown. Native verification remains partial for payment persistence, controller input, outfit fit, blocked exits and passenger cleanup.

## Installation

**Installing v0.8 instead?** Follow the [v0.8 release instructions](https://github.com/diskondire/RydeME-Partner/releases/tag/v0.8). The steps below apply only to v0.7.

Download the [v0.7 manual ZIP](releases/v0.7/) and verify its [SHA-256](releases/v0.7/SHA256SUMS.txt). Extract it outside the game. Close the game, launcher and settings watcher. Back up the entire `scripts` folder including hidden files and `.data`, plus profiles and story saves.

Merge the ZIP's `scripts` folder into the game root. Overwrite matching Partner runtime files. Never replace the entire folder. Start the game and check `vise.log` for `v0.7.0 loaded`. For older copies and rollback see [Install and recover](#install-and-recover).

The ZIP contains no player records, personal settings, receipts or saves. VISE creates `scripts/.data/rdyeme_drivers.json` locally with a snapshot of Lucia’s latest readable career totals and Jason’s totals if created. Developer test trips are excluded. A complete backup also needs your original saves and settings. Lucia’s progress still follows the story save. Jason’s progress, ride history and settings still use `scripts/.data/rdyeme_partner.json`. Keep both files and the story saves together. Never share your `.data` folder.

- New rides still appear on the booking card and in **Driver updates**. Only the driver can accept or decline. New offers no longer trigger a native phone banner.
- Passengers send short messages when they appear near pickup. If you miss a passenger or payment banner after closing the phone, check the app. Open **Home → Up → Driver updates** for the last three messages.
- Keep your personal waypoint while following the job route. RydeME checks door and seat availability and gives boarding passengers a chance to keep up during a slow roll. Stop for reliable boarding.

### Configuration and help

Open **Settings → Configuration** before going online. Use Left and Right to adjust numbers. Select toggles switches or increases a number. Select **Restore defaults** twice to confirm, or use Back to cancel. This resets shared settings only. Driver records and booking preferences stay intact. The Developer switch controls visibility of the test profile. Switch to Lucia or Jason before hiding it.

Use the phone configuration menu. The release includes no external settings watcher.

**Daylight contrast** darkens the phone between 07:00 and 19:00 using the game clock. Switch it off to compare the original palette. Scene lighting and the HUD remain unchanged.

**Quick Phone Access (v0.6.2)** opens RydeME automatically when you open the phone online. Back from RydeME Home returns to the native grid for the rest of that opening. Offline, the phone opens normally. You can still launch RydeME from its tile.

To change the shortcut, finish your shift and open **Settings → Configuration → Quick Phone Access**, just above Passenger conversation. It starts on unless you previously turned it off.

**Settings → Help Centre** opens seven topics. Use the D-pad or arrow keys, Select to expand a question and Back to return to the last topic. Walking and riding as a passenger allow browsing. Leaving the driver seat withdraws pending offers without a rating penalty. An online driver can resume dispatch by returning to an eligible vehicle. Accepted trips retain their existing rules.

## Driver profiles

After the first splash, choose a driver or open Settings. Select a driver card to focus **Continue**, then press Select again to start. Back from Continue returns to the chosen card. **Choose driver** defaults to once per session. **Every open** repeats the chooser when offline and idle. To switch, finish any offer or trip, go offline and end navigation. Open **Career → Driver profiles**. Choose Lucia, Jason or Developer on the [driver cards](../docs/screenshots/0.4/career-drivers.png), then select **Continue** to switch. Back from Continue returns to your selection. For Lucia or Jason, **Manage active profile** opens Help Centre, career reset and, for Jason, profile deletion. Names and portraits are fixed. Confirmations start on Keep profile. Back cancels.

- Lucia retains existing per-save totals and its cross-save receipt history. No import is required. Jason stores its own totals in VISE storage across story saves. Both credit the active game account. Holds are shared between them.
- Booking preferences and enabled ride types are separate. General driving settings are shared across profiles. A script restart highlights Lucia and waits for your selection.
- Developer starts at Gold and 5.00. Selecting a level or rating seeds simulated totals. Completed test rides can then change those totals. Test receipts, simulated totals and holds last only for the session. Saved test choices survive reloads. Returning to a normal profile restores normal safety enforcement. Real game actions such as getting wanted still affect the world.
- A [confirmed profile switch](../docs/testing/0.5.5-dev13.md) returns directly to that driver's Home. Selecting Developer opens **Home → Overview**. Choose **Start testing** and close the phone. To sign out between requests, choose **Stop testing** and confirm. Use **Open booking** for a request or active trip.
- Use Left and Right on Home to change workspace tabs. Use Up and Down to focus controls. The bumpers still navigate Home, Ride Types, Activity and Career. From the tab strip, move up to **Review** or down to the first control. Select opens choices and confirms a value. Back cancels a sheet or returns from Review.
- **Overview** shows dispatch, the current simulated membership, statistics and scenario. Select the summary to open Scenario. Session activity opens Activity, Diagnostics focuses Runtime and Fuel & repair opens service navigation. Back restores the shortcut. A simulated tier can differ from the saved override.
- **Scenario** includes quick presets, booking, ride type, distance, demand, purpose, direction and airport. Presets change only scenario filters. Open **Scenario → Booking** and choose **Group 2-3 drops**, **Group 2 drops** or **Group 3 drops**. Choose the first for either route length, or the exact count you want. Keep Group enabled and use a compatible car. Three drop-offs need three reachable passenger seats. Select **RydePool 2 drops** for two separate pickups and two separate destinations. With three reachable passenger seats, choose **Pool 3P / 1D**, **Pool 3P / 2D** or **Pool 3P / 3D** for three separate pickups with one, two or three destinations. Keep RydePool enabled. These choices switch off the fixed airport test. A failed route search retries without offering fewer stops. Actual boarding can still reduce a party.
- **Driver** sets simulated membership and rating. **Runtime** sets timing, diagnostics and Strict or Unrestricted passengers. Reset simulation asks for confirmation and starts on Cancel. While online, handling a booking or navigating to a service, you can review the setup but cannot edit it. You stay online between requests until you sign out or a safety or eligibility rule stops the shift. Use RydeGo with two available seats for RydePool. Select Random for normal dispatch rules.
- Reset clears career progress, ride types and booking preferences. Lucia reset affects the current story save's totals. Reset or deletion hides that profile's receipts across saves by starting a new history. Old records still consume storage. Neither operation reverses game payments. Back up data before testing.

### Profile verification

1. Check Lucia totals against your previous session. Enter Developer and check TEST MODE, Overview, Scenario, Driver and Runtime.
2. Open Career > Booking preferences. Turn RydePool off, check the Gold benefit, then turn it back on.
3. Complete a Developer ride. Check the estimated test earnings and confirm the game balance is unchanged.
4. Go offline. Switch to Lucia and verify the original totals and history. Create Jason, try cancelling a reset, then reload and verify Lucia is highlighted and Jason is retained.

## Passenger safety and pump stops

During pickup, confirmed unrelated unarmed NPC melee triggers cancellation within 15 m. Gunfire, explosions and uncertain threats retain the 40 m safety range. **Pickup cancelled — Unsafe area** records the reason. Confirmed unrelated NPC combat preserves the streak without spending a voluntary cancellation allowance. Driver-fault penalties still apply.

The vehicle health readings measure damage from any source. Samples in a burst less than 1.2 seconds apart count together. A drop of 3 percentage points in body or engine health counts as a strike. The final strike ends the ride with one star and zero pay. Severe damage, destruction and rollover rules still apply. At 75% comfort the passenger is Uneasy.

| Ride type | Strike limit | First strike fee | Pump allowance | Comfort points lost |
| --- | ---: | ---: | ---: | ---: |
| RydeLite | 3 | 5% | 120s | 5 |
| RydeBike, RydeGo, RydeXL | 2 | 10% | 90s | 10 |
| RydePlus, RydePlus XL | 2 | 20% | 45s | 20 |
| RydeBlack | 2 | 25% | 30s | 25 |

The strike fee is a minimum when damage penalties are enabled. The higher of this fee and the damage band applies once. Safety cancellation remains active if fees are disabled.

Only a stationary stop near a detected pump with a rider on the way to the next stop counts. After five seconds the timer includes those first five seconds. This is a proxy for refuelling and can count waiting at a pump. Confirmed stops share one allowance per ride. Comfort drops once. Exceeding the allowance deducts 10% of the quoted fare once. Another 30 stopped seconds cancels the ride. Ordinary pickup deadlines still apply. Keep close to the vehicle. The mod hides its repair navigation at fuel stations. Base-game station actions are unchanged.

- [ ] Try a long destination label and check the card, prompt and full phone text.
- [ ] Decline, expire, cancel and finish separate Developer requests. Check that each replacement needs a fresh response. See [owner testing](#owner-testing) for extra checks.
- [ ] Disable RydePool at a simulated Bronze level. Check a forced RydePool request gives a reason.
- [ ] Compare a scratch, one split impact, two separate hits and a severe first hit. Confirm no extra payment.
- [ ] Stop at a pump briefly, then repeat past the allowance. Check comfort, receipt, timer and cancellation in separate jobs.
- [ ] Check repair navigation appears again after leaving the station.

## Driver guide

The introduction opens once after you choose a normal driver. Select continues to Home. Back asks whether to skip, with Keep reading selected. Open **Career → Help Centre** or **Settings → Help Centre** for the full list of topics. Ride Types shows three services per page. Move past the third card for the next set. The scrollbar tracks the page. From the Home availability card, press Up once for **Driver updates** or twice for **Settings**, then press Select. The circular logo identifies the launcher. Inside the app, the RydeME wordmark appears beside the square emblem.

Use Left and Right within a row to move between Fuel & repair and Ride activity, or between Driver updates and Settings. Use Up and Down for rows, Select to activate, and Back to return. The [footer](../docs/screenshots/0.4/footer.png) indicates the current page. Focus stops at the last control. A pink scrollbar appears on longer lists and multi-section pages. In Ride Types, Up stops at the first card.

On the four main tabs, use **LB / Page Up** for **Previous page** and **RB / Page Down** for **Next page**. The game draws the controller prompts alongside its phone controls. Keyboard tab switching also works without a controller. Pressing both bumpers together is reserved for VISE. Press **X** for Settings or **Y** for Driver updates. The X and Y keyboard keys work too. The shortcuts stay inactive in bookings, details, setup and other menus. A and B use the native phone Select and Back events.

Inside **Activity**, Left and Right cycle through Rides, Earnings and Insights. Use Up and Down to choose an Insights action. Select Ride history to browse individual receipts.

You can go online on foot. Offers start once you are driving an eligible vehicle with a free seat and a ride type enabled. The [offer card](../docs/screenshots/0.4/hud/pool.png) shows the estimated fare, surge, stops and ride duration. ETA uses the planned trip distance and current demand conditions, rounded up to minutes. Pickup and service time are separate. Accept on the HUD or phone within 30 seconds. Back returns from a booking to Home. Select **Open booking** to resume.

| Page | Features |
| --- | --- |
| Home | Shift, demand, suspension, fuel and repair, current booking |
| Ride Types | Vehicle health, usable seats, eligibility, rates and individual choices |
| Activity | Receipts and performance across saves |
| Career | Rating, dispatch, Late Pickup Protection and membership comparison, perks and booking preferences |
| Settings (from any main page or the opening driver chooser) | Impact details, comfort, driving rules, booking card, journey challenge and humour |

### Career details

- Open **Career → Perks & Rewards** to inspect your tier, remaining uses and unlocks. In Developer, open **Driver → Preview Benefits** to check simulated eligibility.

- Open **Milestones** to see membership progress and ride goals. Down shows booking performance and achievements. Up returns to goals. Select opens Booking preferences from either view.
- Open **Safety history** from Career or choose **View suspension** on Home. The safety card shows whether dispatch is blocked, the next steps and any timer. A wanted-level cooldown starts when the wanted level clears. Down shows up to five incidents. Up returns to status. Back returns to the page you came from.

## Booking types and fares

### Ride Types and vehicle eligibility

**v0.7** uses curated larger SUVs and MPVs for RydeXL and RydePlus XL. The previous v0.6.1 ZIP retains its earlier five-passenger-position XL requirement.

In v0.7, XL eligibility requires an approved larger model, three usable passenger positions, rear passenger door access and at least one accessible free seat. RydePlus XL also requires the Premium vehicle class. The Vapid Aleutian and Albany Cavalcade XL are included in the larger-vehicle category. Vehicle condition, driver rating and live seat checks still determine availability. A model name containing "XL" alone does not qualify it.

Ordinary car bookings, including RydeXL and RydePlus XL, carry at most **three passengers plus the driver**. RydeBike carries one passenger. RydeVans carries four or five passengers in the Vapid Shuttle and still requires five accessible free passenger seats. Selecting XL does not enable the Shuttle's extra booking positions.

The [vehicle database](scripts/rydeme/lib/vehicles/vehicle_db.luau) separates service classifications from display-only model names. The Help Centre lists potential Ride Types; inspect the current vehicle on Ride Types for its live eligibility.

### RydeVans

Use Lucia or Jason in a **Vapid Shuttle** with five accessible free passenger seats. Enable Group under **Career → Booking preferences**, then select **Ride Types → RydeVans** while offline. The row stays visible when locked. The XL picture is temporary. Usual rating, condition and driver checks still apply. Turn this service off to restore standard preferences.

Each booking has four or five riders, one pickup and one destination. Stop while riders board progressively and wait for everyone to exit. The pool contains three lower VCIA terminals and six hotels. A commercial transfer can connect the airport and a hotel in either direction or two distinct hotels. The passenger journey remains subject to your rating and a 7 km ceiling. An approach from elsewhere in the city can be longer.

After a hotel-to-hotel offer, the dispatcher favors VCIA at either end. It may choose a fresh airport pickup up to 3 km farther by road than the nearest fresh pickup. It keeps other checked options available. Recent destinations and the VCIA–Banner pairing get lower priority. The 55/45 airport-to-hotel mix is an approximate target across many offers, with no guaranteed sequence. After two failed pickup searches, look in **Driver updates** for guidance.

Your quote includes the $6 Group supplement. The pickup allowance earns $6 per km beyond the first 500 m up to 3.5 km, then $12 per additional km. The pickup portion caps at $120. An 8.2 km approach adds $74 plus the $6 Group amount. These additions do not surge. Acceptance locks the estimate. Cancellation pays nothing and normal deductions still apply.

### Other services

- Booking cards show why the rider is travelling. Time of day, nearby destinations and checked routes shape requests.
- Hotel, Motel, Inn and Resort Transfers work both ways. Airport transfers take priority on trips between accommodation and the airport.
- RydeBike recognises a free rear seat on supported two-person motorcycles. Stop close to the rider. If mounting stalls within two metres for five seconds, the mod can try direct seating once.
- Revised fares include longer pickup allowances, Group and RydePool supplements and new daily, weekly and shift rewards. Rating affects the maximum trip distance.

After ten completed trips and a review, route limits depend on rating. Below 4.20 the limit is 3 km in dense areas or 5 km in sparse areas. At 4.20, 4.50 and 4.80 it rises to 7, 8 and 10 km. New drivers start with 7 km.

Check the rider count and stops on the offer. A standard Group collects two or three riders together and can have up to three destinations. RydePool collects two or three riders separately. They may share a destination or split across as many destinations as there are riders. On a three-pickup ride with two destinations, rider 1 leaves first and riders 2 and 3 share the last stop. At each drop, stop and wait for the assigned rider to exit before following the next GPS target. The last stop completes one payment and one review.

If fewer riders board, the original quote stays in place. Unneeded destinations at the end are removed. An interrupted trip has no partial payout. The paid route starts at pickup 1 and includes travel to pickup 2. The existing approach allowance is separate. Proposed long-distance bonuses are off in this build.

| Ride type | Solo | Group | RydePool |
| --- | ---: | ---: | ---: |
| RydeBike | 100% | 0% | 0% |
| RydeLite | 60% | 15% | 25% |
| RydeGo | 65% | 25% | 10% |
| RydeXL | 30% | 60% | 10% |
| RydePlus | 80% | 20% | 0% |
| RydePlus XL | 35% | 65% | 0% |
| RydeBlack | 90% | 10% | 0% |

- These are selection weights when at least two passenger seats are accessible. Ordinary bookings use at most three verified passenger positions, plus the driver. With a single reachable seat the offer is Solo. Two-door cars and small cargo vans stay Solo. No passengers are displaced to create space.
- In **Career → Booking preferences**, Group is optional from Bronze. Silver starts with Reduced RydePool frequency and can switch to Normal. Gold adds Off and the trip length control. Route and vehicle checks still apply.
- Short or Long triples the corresponding distance card count when the next route deck is drawn. Route availability and pickup distance can change the final distance. Any restores the standard mix. Platinum (75 trips) and Diamond (150) draw twice from enabled ride types and use the higher multiplier. This does not guarantee higher earnings. Ratings still affect dispatch and ride type access.
- Default quotes start at $24 plus $14 per planned kilometre, scaled by service, demand up to 2x and your multiplier, with a $40 minimum. For ordinary bookings add $6 per pickup kilometre beyond 500 m, capped at $18, and $6 for Group or $16 for RydePool. These extras do not surge. A nearby 3 km RydeGo Solo at 1x quotes $66.
- Airport, nightlife, shopping and leisure favour Group. Business and commuting favour Solo.
- Each pickup gets 60 seconds plus 90 seconds per km. After any eligible grace, the 10% late fee applies once at most. Another 30 seconds late cancels the job.
- Stop near the group. Spawns are at least 1.5 seconds apart. Each companion has a bounded placement search and each rider gets a separate seat. Allow up to 25 stopped seconds for boarding. If at least one rider is seated and every remaining rider still has no route after one automatic retry, the trip can continue from 12 stopped seconds. Confirmed riders keep the original fare. If nobody boards, the attempt closes without pay or a cancellation review. RydePool can retain confirmed riders after a failed final pickup. If the middle pickup fails on a three-pickup route, the job ends without payment. Missing riders on the road cannot trigger recovery.
- The tracker appears during pickup, boarding and exit. Check Activity > Ride history for booking type, passenger count, boarding duration, stop names and any recovery reason. The optional journey challenge starts after the last pickup. Browse Activity → Rides with Up and Down, then select a receipt. Activity → Earnings → Ride summary also offers Left and Right to switch between history and insights. Select either Career benefit and use Up and Down to inspect both.
- Source settings in scripts/rydeme/lib/core/config.luau include fares, longDistance (disabled pending approval), dropoffs, groups.weights, groups.approach (175 m), groups.spawnGap, groups.stalled, groups.enterSpeed, groups.retry, groups.recover and groups.boardLimit (90 seconds). Set groups.enabled to false for Solo only. Editing runtime files changes the release checksums.

### In-game verification

1. Use a separate test save. Confirm the version in vise.log. For frequent Group requests enable only RydePlus XL on an eligible vehicle, or RydeXL if available.
2. Accept a Group request. Confirm one pickup, two or three distinct pedestrians, separate seats, matching exits and a single credit, review and receipt. Watch each spawn for a hitch.
3. Keep one passenger door obstructed and wait for retries. Check the driver retains the quoted fare if only one boards. Cancel another attempt while boarding and check all NPCs and all markers are released.
4. Enable RydeLite or RydeGo. Accept a RydePool job and confirm pickup 2 follows pickup 1. Drive to the drop-off and verify a single payment. Test Solo with a bike or a vehicle with one free seat.
5. On a Gold save switch RydePool bookings off, reload and confirm the preference. Check a lower rating does not remove the switch. Before Gold the row should show Gold required.
6. Verify damage or a wanted level never triggers a recovery payout. Test safety holds as described below.

## Career rules

Completed bookings determine membership. Lucia’s totals follow the current story save. Jason’s follow his profile across saves. Developer uses a separate simulation. Standard priority needs three reviews and a 4.20 rating. High priority starts at 4.80 with no extra wait. Low priority keeps seven extra seconds. At every tier, one review and a rounded rating of at least 4.50 give 30 seconds of pickup grace.

| Tier | Completed bookings | Extra Standard wait | Protected cancellations per day / week | Default wait after stars clear |
| --- | ---: | ---: | ---: | ---: |
| Bronze | 0 | 3 s | 0 / 0 | 60 s |
| Silver | 10 | 2 s | 1 / 1 | 54 s |
| Gold | 30 | 1 s | 1 / 2 | 48 s |
| Platinum | 75 | 0 s | 2 / 3 | 42 s |
| Diamond | 150 | 0 s | 2 / 5 | 36 s |

### Cancellation and decline protection

- Review the confirmation before cancelling. Protection applies automatically only before the first pickup arrival, deadline, boarding or meter start, whichever happens first. Pickup grace and later Pool stops cannot extend it. Each use counts against both budgets and waives the review and cancellation count. You earn $0, lose your streak and wait for the next request as usual.
- The first limit reached stops protection. Daily uses reset at game midnight and weekly uses at Monday midnight. Unused protection does not carry over. Promotions keep spent uses. If the balance cannot be verified, wait and check again.
- Without protection, the normal cancellation counts and earns $0. The default review is two stars before boarding or one afterwards. No money comes out of BuckMe or the wallet. Passenger cancellations, technical failures and safety incidents never spend protection.
- At Diamond, use **Decline & keep streak** on an unanswered phone offer once per game day while a streak is active. This counts as a decline and preserves the current streak without advancing it. It grants no fare, trip or goal credit. Ordinary declines and expiries end a streak. A withdrawn request costs no use.

### Rewards and safety

- Earn $100 on the fifth completed trip of an in-game day and $500 on the twentieth of a Monday–Sunday game week. Shift streaks also pay $50 at five and $150 at ten. Rewards can coincide on one ride. Each reward is included in the same payment as the fare. The initial weekly counter imports only the saved day's rides. No retroactive payments.
- Request statistics begin with 0.2.3. Acceptance uses accepted, declined and expired offers. The cancellation rate counts driver cancellations, including safety and late-pickup terminations charged to the driver, divided by accepted jobs.
- Achievements track the first fare, five consecutive jobs and 100 km. They carry no extra payment.
- Clear your wanted level before going online. A wanted level during a normal shift stops dispatch and interrupts open jobs without a payout. Lose the stars, wait for the unpaused cooldown based on your tier when the incident began and manually go online. Signing out or switching drivers preserves an existing penalty. Stars acquired while signed out cannot start or extend a suspension. The longer hold wins when penalties overlap.
- With a rider aboard, a grounded inversion for at least 0.7 seconds triggers a two-minute suspension. A destroyed vehicle triggers three minutes. Both end the trip with one star and zero payment. Empty rollovers warn only. A second serious incident within 30 active minutes doubles the next hold, up to ten minutes. Wanted levels are separate.
- Open Home > View suspension or Career > Safety history. The last five holds and remaining unpaused seconds use shared VISE storage across saves. Abrupt termination can replay up to five seconds of a hold. When storage fails, new events may last only until reload. A fast roll that lands on the wheels may be missed.
- Test on a disposable save. Verify an empty rollover, a jump, a sustained occupied rollover, destruction and a second incident. Check one receipt, no money, pause and reload the timer, and confirm that going online again requires a manual selection.
- The [current development XL policy](#ride-types-and-vehicle-eligibility) requires an approved larger SUV or MPV with three usable passenger positions, rear passenger door access and at least one accessible free seat. Ordinary bookings remain limited to three passengers plus the driver. Other eligible cars keep their regular ride types.

Developers can tune [career, pickup, safety, surge and HUD settings](scripts/rydeme/lib/core/config.luau) in a source checkout. Editing managed files in place breaks updater verification.

## Verification

See the [v0.7 verification record](../docs/testing/0.7-uat.md). For source checks, run `npm ci --ignore-scripts` and `npm test` from `rydeme-partner` with Node.js 22 or newer. For an unpublished candidate, run `python tools/manual_release.py --output <empty-folder>` and then repeat with `--verify` and the same folder. Published versions carry a manual ZIP and checksum. Offline checks cannot confirm in-game performance.

## Project history

See the [changelog](../CHANGELOG.md) for earlier releases and the [master specification](../docs/ai/master-specification.md) for current work.

## Owner testing

- [ ] Verify daily and weekly limits, an exhausted cancellation with no debit, manual streak protection, save changes, clock rollback and Monday midnight. Check Lucia, Jason and Developer independently.

**0.7 · Windows · GTA VI 1.0.2.1 · VISE 1.2.1**. See the [local testing handoff](../docs/ai/local-codex-handoff.md#direct-development-deployment).

**Developer shifts** continue between bookings. Select Developer, set your test options and choose **Home → Start testing** in an eligible vehicle. Completing, declining, missing or cancelling a ride keeps you online for the next eligible request. Each booking still needs your acceptance. Temporary route failures retry automatically. Even with Instant timing, a decline leaves at least three seconds to choose **Stop testing** on Home. Test earnings remain simulated.

### Booking preferences

Open **Career → Booking preferences**. Select Group bookings to switch them on or off. From Silver, choose Reduced or Normal RydePool frequency. Gold adds Off and **Any**, **Short** or **Long** trip preferences. Changes affect future offers. A safety, save, vehicle or eligibility change can still withdraw a live request.

At Platinum and Diamond, a planning range of at least 7 km gives Airport transfer, Hospitality and Business 1.4 times their usual selection weight. Diamond lets Lucia and Jason save two presets per driver and optionally choose one of eight non-Standard purposes at twice its normal weight. This replaces any 1.4 boost for that purpose and keeps the others. These weights influence the mix of offers without multiplying fares, tips or rewards.

Select **Membership benefits** to compare tiers. Back returns to the previous view. These earlier previews show the former control layout.

| Bronze · basic controls | Gold · short trips selected |
| --- | --- |
| <img src="../docs/ui-preview/booking-preferences/basic.png" width="235" alt="Bronze driver with Group enabled and two Gold locks"> | <img src="../docs/ui-preview/booking-preferences/gold.png" width="235" alt="Gold driver with both booking switches enabled and Short selected"> |

Offline previews use the phone sprite stream. In-game appearance still needs a check.

### Module layout

The ZIP maps [source modules](scripts/rydeme/lib/) to `scripts/lib/rydeme/`. The two entry scripts sit directly under `scripts/`. Keep shared VISE helpers installed separately.

### Install and recover

For v0.8 use the [current manual upgrade and rollback guide](releases/v0.8/). For v0.7 use the [v0.7 upgrade and rollback guide](releases/v0.7/). Keep current player stores and saves when restoring runtime files. Older installer receipts describe the older build only.

### Driver data

`scripts/.data/rdyeme_drivers.json` is a read-only view for players. The next confirmed snapshot replaces the old string fields under `drivers` with version 2 objects. An unknown version is preserved. Keep the original if the store is unreadable. The snapshot is never imported. Lucia (ID 1) follows the loaded story. Jason (ID 2, optional) uses the Partner store. Developer is excluded.

Each object contains `id`, `name`, `revision`, `source`, ride and offer counts, `bestStreakRides`, `distanceMeters`, `earningsDollars`, `rating` (stars, reviews and display), `career` (membership, next goal and daily/weekly counters), `lastDay` and optional `dropOffsByAreaHash`. Date codes use the game's zero-based month. Missing driving seconds indicate an unknown duration. No independent editable membership or rating is used.

For indented JSON including tips and deductions, run `python tools/driver_report.py "C:\Example\Game\scripts\.data"` with the game closed. The report reads both stores without writing them. `storedReceipts` sums completed receipts for the current driver revision only. Receipt history can span story saves. These are partial totals and must never be added to earnings. Keep the output private.

### Settings and passenger messages

Use phone settings for the manual package. VISE stores shared preferences in `scripts/.data/rdyeme_partner.json` under `pro_settings_v1`. Preserve the entire `scripts/.data` folder during upgrades. The ZIP contains runtime defaults and leaves player JSON and INI files alone. Quick Phone Access is a phone-only setting. If you maintain the optional source watcher, keep existing INI and message overrides backed up. Do not replace customized files with defaults.

VISE reads the watcher cache. Copy [messages.json](scripts/rydeme/config/messages.json) only if no custom file exists. The 23 arrays cover all Partner phone banners and Driver updates including passenger names and texts, second pickup, waiting, safety holds, cooldowns and ride payment variants. Booking offers remain in-app. HUD-only notices, other apps and game system notifications are separate.

Edit UTF-8 JSON using 1-12 distinct printable ASCII variants per key. Allow 32 characters for titles and 96 for bodies. Keep the supplied event placeholder once in every variant. Amounts include currency. Optional `{driver}` takes up to nine characters. Omit keys for built-in text or save `{}` to reset. Automatic payment totals and the Test prefix remain. Example for `second_pickup` is `["Next stop for {driver} is {pickup}"]`.

Run `python tools/sync.py "C:\Example\Game\scripts" --watch` once from this checkout. Omit `--watch` for a single refresh. The tool checks every five seconds, waits half a second for a stable edit, then updates only its own cache and reloadable entry. Invalid or deleted files retain the last valid input for that watcher session. A fresh watcher uses defaults for unavailable inputs. **System Information → Reload configuration** requests the cache. The watcher must read edits first. Overrides apply when idle and affect future events. For permanent settings, stop the watcher and use **4** with the game closed. Keep one watcher running at most.

### Owner checklist

- [ ] On both profiles, go online, back out to the grid and close the phone. Wait for consecutive HUD offers without reopening. Check decline, expiry, cancellation, completion, eligible re-entry and manual sign-in after safety clearance. During a competing native prompt, release held buttons and check that the next fresh press acts once.
- [ ] Check the Partner logo in passenger and payment banners for clipping and transparency. Check plain titles, a title-only decline, Developer **No payout** and actual normal-profile payment amounts.

- [ ] Repeat the Downtown pickup with a parked car near the pavement. Check three distinct riders or safe reduction if all spots are blocked.
- [ ] Test Group and RydePool with shared and separate drops. Check each turn, exit, final receipt, cancellation and no Developer cash.
- [ ] Compare Ride Types at noon and night on foot and in a vehicle, with Daylight contrast on and off. Check Home and Activity.
- [ ] On v0.7, check the startup log for missing imports, confirm one phone registration, then open each tab and test a request. Verify dispatch, navigation, boarding, settlement and cleanup before and after a restart.
- [ ] Check Perks & Rewards and Developer Preview Benefits, button colour, focus and Back on keyboard and controller. Try Reduced, Normal and Off, both Diamond presets and a preferred purpose. Confirm changes leave displayed quotes intact.
- [ ] Open the app once. Check the version, chooser, totals, safety holds and System Information. Decline an offer, then explicitly accept one. Offers stay off native banners.
- [ ] Complete and decline successive Developer rides without signing in again. Check that Stop testing stops new offers and the game balance stays unchanged.
- [ ] In Developer, try Solo, simultaneous Group, both RydePool pickups, a blocked seat, a reduced group and a motorcycle. Check timed pickup guidance, waiting, walking, voice, boarding retries, exits, cancellation and cleanup. Try airport and hotel routes.
- [ ] At the two Pool stops check for one passenger at a time and no repeated arrival panel. Check delayed boarding and late warnings. Compare custom messages with Driver updates with the phone open and closed.
- [ ] Confirm zero Developer cash. On a backed-up test story, complete one normal ride. Compare the bank change, receipt and earnings once, then save and reload. Check both profiles and switch story saves. Stop on any ambiguous credit.
- [ ] Repeat idle reloads only when offline, outside saves, settlement and cleanup. Check one app, no doubled input or timers, no stale passengers or GPS, and unchanged counters. Compare matched first and repeat spawns and frame hitches. Record the build and route with each observation.

See [current verification evidence](../docs/ai/master-specification.md#current-verification) for completed tests and limits.

## Credits

The phone uses the [approved version 5 artwork](../docs/ui-preview/v0.4/), the owner-supplied circular launcher mark and [vehicle artwork credited to Rockstar Games and Take-Two Interactive via Cfx.re](../docs/ui-preview/v0.4/dist/assets/vehicles/SOURCES.md). These category illustrations do not determine vehicle eligibility.

Original code by armaku, MIT. See LICENSE. The destination data comes from [Ober Driver by armaku](https://github.com/armaku-mods/OberDriver), with some positions from [gtadb.org](https://gtadb.org) and contributors under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The fork renames modules and adjusts references. The Inter and Noto Sans CJK licenses are in scripts/licenses. Phone drawing follows Sylvester404's VICEHUSTLING approach. VISE by letilav0.

Map data from [Open GTA 6 Map](https://github.com/fbritoferreira/gta6/tree/3524ee3cd83e498661b2cdd117847ae01b684bd8) by fbritoferreira and contributors. Converted 58 gas stations and 19 Pay 'n' Spray locations to world coordinates and estimated heights using nearby Ober Driver drop points. The adapted data in rdyeme_facilities.luau is licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
