# RydeME Partner

## v0.7.1 booking diagnostics

The VISE log now records the original response, streak and failed validation check for withdrawn offers. This helps investigate [issue #10](https://github.com/diskondire/RydeME-Partner/issues/10). The cause on Victory Bogdy 3.4.1 remains unconfirmed. Booking safeguards are unchanged.

[Download manual ZIP](https://github.com/diskondire/RydeME-Partner/raw/refs/heads/main/rydeme-partner/releases/v0.7.1/RydeMe.v0.7.1.zip) | [SHA-256](SHA256SUMS.txt) | [Previous v0.7 package](../v0.7/)

## Manual installation

1. Close GTA VI and the launcher. Back up your scripts, profiles and saves.
2. Compare the ZIP hash from PowerShell with SHA256SUMS.txt using `Get-FileHash .\RydeMe.v0.7.1.zip -Algorithm SHA256`.
3. Extract outside the game folder. Merge scripts into the game directory, replacing only matching runtime files. Keep scripts/.data and existing settings.
4. Confirm v0.7.1 in the VISE log. If a booking disappears, share just the adjacent `offer validation failed` and `booking withdraw` lines on issue #10. Keep save files private.

To roll back, close the game and restore matching runtime files from your backup or v0.7.

## Verification

Offline regression tests passed. Six isolated VISE MCP checks on GTA VI 1.0.2.1 with VISE 1.2.1 used the live driver and vehicle with simulated save responses, inputs and trip outcomes. Full installed gameplay, payouts and the affected Bogdy environment remain unverified.
