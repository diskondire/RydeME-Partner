![RydeME Partner banner with the dispatcher, demand map, taxi and Shuttle](docs/promo/rydeme-partner-banner.webp)

# RydeME Partner

**[v0.8 Alpha · RydeTaxi and Rentals](https://github.com/diskondire/RydeME-Partner/releases/tag/v0.8)**

Reserve a taxi from Rentals, collect it at the marked office and take app, stand or street fares. The lower of body and engine health must be at least 85% for rental service. Visit a workshop for $250 or opt into Auto Repair for the current rental at $325 per repair. The damage waiver covers either method at 50–84% health.

For Auto Repair, go offline, park in the driver's seat with no passengers and close the phone. Stay stopped for two seconds. Check the repair receipt before resuming service. Leave Auto Repair off for manual repairs. Return at a hub for free or request a $100 collection from a safe parking spot away from traffic.

[Manual ZIP, checksum and rollback](rydeme-partner/releases/v0.8/) · [What's new](CHANGELOG.md#v08-alpha--rydetaxi-and-rentals)

### Previous versions

[**v0.7.1 diagnostic hotfix**](rydeme-partner/releases/v0.7.1/) adds withdrawal reasons for Booking unavailable. [Download manual ZIP](https://github.com/diskondire/RydeME-Partner/raw/refs/heads/main/rydeme-partner/releases/v0.7.1/RydeMe.v0.7.1.zip)

**v0.7 · Windows · GTA VI 1.0.2.1 · VISE 1.2.1**

[Download RydeMe v0.7](https://github.com/diskondire/RydeME-Partner/releases/download/v0.7/RydeMe.v0.7.zip) · [Manual installation and checksum](rydeme-partner/releases/v0.7/) · [Previous v0.6.2 package](rydeme-partner/releases/v0.6.2/)

RydeME Partner is an independent ride-hailing career mod for GTA VI. Choose the requests you want, pick up riders in Leonida and build your reputation as a driver.

![A two-rider RydeLite request with fare, pickup distance and destination on a night drive through Leonida](docs/promo/ride-request.jpg)

**Watch on YouTube** · [RydeME Partner](https://youtu.be/6NcjltviNl0) · [Gameplay showcase](https://youtu.be/_jzvUW1z7dE) · [Earlier driver app preview](https://www.youtube.com/watch?v=iQPxPm1qmlg)

| Play | Follow the project |
| --- | --- |
| [Install or roll back](#installation) · [Driver guide](rydeme-partner/README.md#driver-guide) | [Latest update](#latest-update) · [Changelog](CHANGELOG.md) |
| [Driver app](#driver-app) · [Demand map](#gameplay-showcase) | [Trello](https://trello.com/b/7eM3HZRl/gta6-rdyme-partner) · [Roadmap](rydeme-partner/ROADMAP.md) |

## Latest update

**v0.8 Alpha · RydeTaxi and Rentals**

- **Rent a taxi.** Reserve it in Rentals and collect it at the marked office. The taxi rental starts with 30 minutes prepaid.
- **Choose how you pick up fares.** Take app bookings, wait at a taxi stand or respond to street hails. Street hails can include fare negotiation.
- **Manage the rental.** Repair at a workshop or enable Auto Repair. Return the taxi at a hub or request collection.

[Full changelog](CHANGELOG.md#v08-alpha--rydetaxi-and-rentals) · [Alpha testing and limitations](rydeme-partner/releases/v0.8/#testing)

![RydeTaxi update cover featuring Maria and the taxi fleet](docs/promo/rydetaxi-v08-cover.webp)

![Finding a fare through dispatch, taxi stands, street hails and fare negotiation](docs/promo/rydetaxi-v08-finding-a-fare.webp)

![Managing your taxi rental, meter, repairs and returns](docs/promo/rydetaxi-v08-managing-your-taxi.webp)

### v0.7 · Dynamic demand

[Release notes](https://github.com/diskondire/RydeME-Partner/releases/tag/v0.7) · [Verification and limitations](docs/testing/0.7-uat.md)

- **Find busy pickup areas.** Open RydeME Demand on the pause map while online. Amber icons identify High demand and orange-red icons identify Very high demand. Select an area to see its district where available, pickup category and demand level.
- **Get a suggestion between rides.** Check Home or watch for a dispatcher banner. Rain can raise fares. If no route reaches a pickup, Home suggests where to move.
- **Choose what you see.** Demand map and Dispatcher alerts start on. Go offline and open **Settings → Configuration** to switch either one off. Existing choices are preserved.

![RydeME Demand Map comparing high residential demand and very high nightlife demand](docs/promo/rydeme-v07-demand-map.jpg)

## Installation

**Upgrading a customised copy?** Read the [upgrade and rollback guide](rydeme-partner/releases/v0.8/) first.

1. Close GTA VI, the launcher and any tools that monitor your settings.
2. Back up your `scripts` folder (including hidden files), profiles and story saves.
3. Install the full [VISE 1.2.1 runner](https://github.com/letilav0/VISE/releases/tag/v1.2.1).
4. Download the [RydeME v0.8 Alpha manual ZIP](rydeme-partner/releases/v0.8/RydeMe.v0.8.0.zip). Check its SHA-256 against the published checksum, then extract it outside the game folder.
5. Copy the extracted `scripts` folder into your main GTA VI folder. **Merge the folders** and overwrite only matching RydeME runtime files. Keep `scripts/.data`, your settings and other mods.
6. Launch GTA VI and look for `v0.8.0` in `vise.log`.

## RydeVans

Drive a **Vapid Shuttle** to carry four or five passengers between hotels or between a hotel and the airport. While offline, turn on Group bookings, then select RydeVans under **Ride Types**. You'll need five free passenger seats. Turn RydeVans off to return to your usual rides.

Your first offer looks for a nearby pickup. Later offers can take you farther across the city. Long drives to pickup can pay extra, up to $120. Check the fare before accepting and follow the stops on your phone.

## Career progression

Open **Career → Perks & Rewards** to see your tier, what you've unlocked and how many cancellation allowances you have left.

- **Silver** lets you reduce RydePool requests and gives you allowances for eligible cancellations before pickup. Cancelling still ends your streak and pays $0.
- **Gold** lets you turn off RydePool and choose shorter or longer trips.
- **Platinum and Diamond** can give more weight to your preferred trip purposes.
- **Diamond** adds two saved presets and lets you decline a request without losing an active streak once per in-game day. Choose **Decline & keep streak** on the phone.

[Compare tier benefits, limits and reset times](rydeme-partner/README.md#career-rules)

## Returning from v0.5.5

- **More passenger variety.** The catalogue includes 745 looks across 521 models. Lucia and Jason select riders to suit the trip, with nearby passengers as a fallback. Each driver keeps a separate recent passenger history to reduce repeats.
- **Optional conversation.** Go offline and open **Settings → Configuration → Passenger conversation**. It starts off.
- **Driver controls.** Developer Home brings Overview, Scenario, Driver and Runtime together. Developer earnings remain simulated. Profile resets require a fresh confirmation for the same driver and save.
- **Multi-stop rides.** Group and RydePool check who has left and who remains seated before continuing. Wanted status is checked again before payment.
- **Payment safeguards.** Paid rides use a single bank submission with no wallet retry. An unavailable or full bank can prevent payment. If you see **Unconfirmed**, stop paid driving, preserve your saves and check your balance, receipt and earnings. An unresolved payment can block new paid jobs and resets for that driver.

## Bookings and bonuses

You have **30 seconds of active game time** to check the fare, pickup and stops before accepting a request.

| Booking | What to expect |
| --- | --- |
| Group | Pick up a group of up to three passengers at one stop. |
| RydePool | Pick up passengers at separate stops. Drop them off together or at different destinations. |
| RydeBike | Carry one passenger on a supported motorcycle with a free rear seat. |
| Airport transfer | Drive between the airport and a hotel or other accommodation. |

Trips start with a **7 km limit**. After 10 trips and at least one review, your rating determines how far you can go. A rating of 4.80 or higher unlocks trips up to 10 km.

With default fares, Group adds **$6** and RydePool adds **$16**. Ride streaks and daily or weekly milestones can earn extra bonuses on the same trip.

## Driver app

Screens and controls vary by build.

<details>
<summary>Earlier driver app screenshots (v0.4)</summary>

<p align="center">
  <img src="docs/screenshots/0.4/home.png" width="30%" alt="RydeME Partner Home">
  <img src="docs/screenshots/0.4/ride-types.png" width="30%" alt="RydeME Partner Ride Types">
  <img src="docs/screenshots/0.4/activity.png" width="30%" alt="Activity and ride history">
</p>

</details>

Go online from your phone. To get requests, drive a vehicle with a free passenger seat and enable a ride type it qualifies for.

#### Home

Check your earnings, completed trips, driver rating, demand and available bonuses at a glance.

![Home with earnings, driver rating and dispatch status](docs/promo/home.jpg)
#### Activity

Review previous trips, earnings, receipts and driving performance.

![Completed trips with individual fares and ratings](docs/promo/activity.jpg)

### 🚕 Ride Services

Choose the services you want to offer and see which ones your vehicle qualifies for on the **Ride Types** screen.

![Ride Types showing vehicle requirements for XL and premium rides](docs/promo/ride-types.jpg)

The XL definitions below apply to **v0.7**. The published v0.6.1 ZIP retains the earlier XL eligibility checks. See the [current vehicle policy](rydeme-partner/README.md#ride-types-and-vehicle-eligibility).

| Ride service | Vehicle category | Passengers per booking, excluding the driver |
| --- | --- | --- |
| RydeBike | Supported motorcycles | 1 |
| RydeLite | Affordable everyday car rides | Up to 3 |
| RydeGo | Standard car rides | Up to 3 |
| RydeXL | Eligible larger SUVs and MPVs | Up to 3 |
| RydePlus | Eligible premium vehicles | Up to 3 |
| RydePlus XL | Eligible premium larger SUVs and MPVs | Up to 3 |
| RydeBlack | Eligible executive vehicles | Up to 3 |
| RydeVans | Vapid Shuttle only | 4 or 5 |

XL describes the vehicle's larger size. Ordinary Group and RydePool bookings retain their three-passenger limit, plus the driver. The actual booking depends on accessible free seats and enabled booking preferences. Ride Types checks model eligibility, passenger access, vehicle condition and driver rating.

RydePool is a booking type available on RydeLite, RydeGo and RydeXL. It collects two or three riders at separate pickups for shared or individual destinations. RydeVans remains a standalone dispatch mode selected while offline.

### 🏆 Driver Career & Rewards

Track your reputation, unlock membership benefits, view achievements and manage driver profiles on the **Career** screen.

- Progress through five membership tiers, from Bronze to Diamond.
- Discover the benefits available at each membership level.
- Track milestones, achievements and driving performance.
- Review your safety history and understand any driving restrictions.

### ⚙️ More Control & Customisation

- **Driver Profiles** — Maintain separate driving careers for Lucia and Jason.
- **Daylight Contrast** — Improve screen visibility when driving during the day.
- **Customisable Settings** — Adjust your gameplay preferences directly from your phone.
- **Improved Navigation** — Move between screens using a simpler, controller-friendly interface.

### Help Centre

Access guides and frequently asked questions from the app.

![Help Centre topics for rides, payments and driver safety](docs/promo/help-centre.jpg)

### 🎮 Getting Around

| Button | Action |
|---|---|
| LB / RB | Switch between main pages |
| D-Pad | Navigate menus |
| X | Open Settings |
| Y | View Driver Updates |

**Phone shortcuts**

Ride Types shows all eight services across three pages. In Activity, press Left or Right to switch between Rides, Earnings and Insights. You’ll find the Help Centre in both Career and Settings. Go offline before switching between Lucia and Jason.

### ⚠️ Known Issues

In-game checks remain open for phone button colour and focus, keyboard and controller input, allowance resets across reloads, wanted holds, payments and passenger cleanup. A passing offline test does not establish native behaviour.

- **A brief pause at pickup.** The game can stutter when a passenger appears, especially on your first pickup. We’re also looking into separate performance warnings from the VISE menu.
- **RydeBike passengers can struggle to get on.** Stop within two metres. If the rider still can’t get on after five seconds, the mod can try seating them once. We still need to check that fallback in game and test more bikes.
- **Hotel and airport stops.** The game uses the existing pickup and drop-off points. We haven’t checked whether they line up with the valet area at each location.
- **Crash after a cinematic jump.** We’ve had a report of the game crashing after a jump. We don’t know what caused it yet. If it happens to you, please [tell us where you were and what happened](https://github.com/diskondire/RydeME-Partner/issues).

RydeME Partner remains under active development. Feedback and bug reports are always welcome through [GitHub Issues](https://github.com/diskondire/RydeME-Partner/issues).

*Go online. Accept a ride. Build your reputation.*

## Gameplay showcase

### Where are riders waiting?

Check the demand map before heading across town. This early view shows Little Cuba and a ride offer with a surge bonus. The current version colours the icon rims and uses the game's own circle shading.

![Development preview of the demand map, ride offer and phone route in Vice City](docs/promo/demand-preview.jpg)

### One trip, several stops

Compare the full route on your phone with the compact request on the road. This test shows three RydePool riders and six stops. For four or five passengers, use **RydeVans** with the Vapid Shuttle.

![Three RydePool pickups and three drop-offs shown on the phone and driving HUD in test mode](docs/promo/multi-stop.jpg)

## Community feedback

When reporting a bug, include your game and mod versions, what you were doing, what you expected and what happened instead.

## Project files

| Documentation | Archive |
| --- | --- |
| [Research register](docs/research/README.md) · [Master coordination](docs/ai/MASTER-COORDINATION.md) · [Master specification](docs/ai/master-specification.md) | [Performance tests](docs/testing/performance-vise-0.9.5.md) · [HUD previews](docs/screenshots/0.4/hud/) · [Group ride](docs/screenshots/0.4/group-ride.png) · [Driver chooser](docs/screenshots/0.4/career-drivers.png) |

Work on `develop` for development, testing, research and documentation. Stable public releases use `main`. See [branches and checkpoints](docs/ai/MASTER-COORDINATION.md#branches-and-checkpoints).

[Game scripts](rydeme-partner/scripts/) | [Tests](rydeme-partner/tests/) | [Build tools](rydeme-partner/tools/) | [Release archive](rydeme-partner/releases/) | [Documentation and agent handoffs](docs/README.md)

## AI usage disclosure

The project uses AI tools to assist with coding, refactoring, debugging, technical research, documentation, interface design, graphical assets, gameplay planning, code analysis and automated testing.

People set the creative direction, choose features and decide development priorities. AI-assisted implementations are subject to review, refinement and in-game testing. They may still contain errors or cause compatibility issues and unexpected behaviour.

## Credits

RydeME Partner began as a fork of [OberDriver by armaku-mods](https://github.com/armaku-mods/OberDriver). The original developer's work provided the foundation for this independent project, which focuses on expanding ride-hailing into a driver career.

Credit remains with the original creators, including armaku-mods, the VISE developers and contributors from the wider modding community.

[MIT license](LICENSE) · Adapted destination data is licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). See the [full credits](rydeme-partner/README.md#credits).
