# RydeME Partner v0.8

RydeTaxi adds app bookings, taxi stands, street hails and fare negotiation. Rent a taxi from the phone or a rental office. The first 30 minutes are prepaid. Cancel before pickup for a refund.

## Repairs and returns

- Both engine and body health must be at least 85% for rental service.
- A workshop repair costs $250. Auto Repair is off by default for each rental. Enable it in Rentals for $325 per repair. The damage waiver covers repairs at 50-84% health.
- Go offline, close the phone and park in the driver's seat without passengers for two seconds. Payment follows repair verification.
- Return at a hub for free or request collection for $100. Park clear of traffic. The proximity check cannot predict approaching traffic.

## Manual installation

1. Close GTA VI and the launcher. Back up your scripts, profiles and saves.
2. Download `RydeMe.v0.8.0.zip` and `SHA256SUMS.txt` from the [official v0.8 release](https://github.com/diskondire/RydeME-Partner/releases/tag/v0.8). Verify the ZIP using `Get-FileHash`.
3. Extract outside the game directory. Merge the scripts folder into the game directory, replacing matching runtime files. Keep scripts/.data and existing settings.
4. Confirm v0.8.0 in the VISE log. To roll back, close the game and restore the previous scripts backup.

## Testing

Tested on GTA VI 1.0.2.1 with VISE 1.2.1. The offline suite passed 96 scenarios and 28 trace comparisons. Live Developer testing verified engine lockout, the Auto Repair toggle and a simulated repair. Real-money game balance changes were tested only with offline fixtures. The traffic clearance check was exercised with live vehicle queries and offline fixtures. The delayed collection handoff still needs a full live retest.
