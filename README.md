# roblox-studio-fps-test


A modular 5v5 tactical first-person shooter (FPS) prototype built in Roblox Studio using strict Luau (`--!strict`). Inspired by Valorant and Counter-Strike, featuring round-based Attackers vs. Defenders matches, economy/buy phases, counter-strafing accuracy, recoil patterns, dynamic crosshairs, and physical weapon dropping.

## Project Structure

Scripts are organized by execution boundary and synced via Roblox Studio Script Sync (`.legacy.luau`, `.local.luau`, `.luau`):

```text
FPS-Test/
├── ReplicatedStorage/
│   └── Shared/
│       ├── GameConfig.luau             # Match rules, vitals/armor, movement, economy, and team constants
│       ├── Remotes.luau                # Centralized RemoteEvent creation (server) and resolution (client)
│       ├── SpreadMath.luau             # Counter-strafe deadzone, movement/air/bloom spread, and crosshair math
│       └── WeaponConfig.luau           # Weapon stats, recoil patterns, pricing, and default loadout
├── ServerScriptService/
│   └── Systems/
│       ├── Bootstrap.legacy.luau       # Thin server entrypoint wiring Combat, Economy, and Match services
│       ├── CombatService.luau          # Server hit validation, armor absorption, ammo, and world weapon drops
│       ├── EconomyService.luau         # Credits, kill/round rewards, loss streak bonuses, and shop validation
│       └── MatchService.luau           # Match state machine (Waiting, BuyPhase, Combat, RoundEnd, MatchEnd)
└── StarterPlayerScripts/
    └── Controllers/
        ├── ClientBootstrap.local.luau  # Thin client entrypoint initializing all local FPS controllers
        ├── CameraController.luau       # First-person camera lock, ADS FOV zoom, and recoil kick/recovery
        ├── HUDController.luau          # Dynamic crosshair, hitmarkers, vitals, ammo, kill feed, and [B] buy menu
        ├── MovementController.luau     # Shift-walk, crouch hip-height/camera lerp, and weapon speed multipliers
        ├── ViewmodelController.luau    # Procedural first-person arms/weapons, sway, bobbing, ADS, and muzzle flash
        └── WeaponController.luau       # Client fire/reload/equip/drop input, local tracers, and state sync

```

## Gameplay & Mechanics

* **Match Loop (`MatchService` & `GameConfig`):**
* **Warmup (`Waiting`):** Active when fewer than `2` players are in the server (`MinPlayersToStart = 2`). Players spawn with `$9,000` credits and respawn 2 seconds after death.
* **Competitive Rounds:** First team to `7` rounds wins (`MaxRounds = 13`), split between **Attackers** and **Defenders** with auto-generated team spawns (`DefaultTacticalSpawns`) if none exist in `Workspace`.
* **Phase Timers:** `15s` Buy Phase -> `100s` Combat Phase -> `5s` Round End -> `10s` Match End. Surviving players keep their weapons and remaining armor into the next round with refilled ammo.


* **Weapons & Ballistics (`WeaponConfig` & `SpreadMath`):**
* **Primary (Slot 1):** `Vandal` (`$2900`, 585 RPM, 40 dmg / 160 headshot) and `Phantom` (`$2900`, 660 RPM, 35 dmg / 140 headshot).
* **Secondary (Slot 2):** `Ghost` (`$500`, 405 RPM, 30 dmg / 105 headshot) and `Sheriff` (`$800`, 240 RPM, 55 dmg / 159 headshot).
* **Melee (Slot 3):** `Tactical Knife` (`$0`, 50 dmg, `1.15x` movement speed multiplier).
* **Accuracy Model:** Moving at or below `1.2` studs/s (`CounterStrafeSpeedThreshold`) grants full stationary accuracy; running, jumping, and sustained spraying expand spread and dynamically resize the HUD crosshair.


* **Economy & Armor (`EconomyService`):**
* Starting credits: `$800` (Cap: `$9,000`). Kill reward: `+$200`. Round win: `+$3,000`. Round loss: `+$1,900` base + `+$500` per consecutive loss (up to `+$1,000` bonus).
* **Light Shield (`$400`):** `25` armor. **Heavy Shield (`$1,000`, or `$600` upgrade from full Light Shield):** `50` armor. Absorbs `65%` of incoming damage before health.



## Controls

| Action | Keybind |
| --- | --- |
| Fire / Swing Melee | `Left Mouse Button` |
| Aim Down Sights (Rifles) | `Right Mouse Button` (Hold) |
| Reload | `R` |
| Equip Primary / Secondary / Melee | `1` / `2` / `3` |
| Quick-Switch Previous Slot | `Q` |
| Drop Equipped Firearm | `G` |
| Toggle Armory Buy Menu | `B` |
| Silent Walk | `Left Shift` |
| Crouch | `Left Control` or `C` |

## Setup & Studio Sync

1. Open your place in **Roblox Studio**.
2. Map folders using **Script Sync** (`.legacy.luau` = Server `Script`, `.local.luau` = `LocalScript`, `.luau` = `ModuleScript`):
* `FPS-Test/ReplicatedStorage/Shared` -> `ReplicatedStorage.Shared`
* `FPS-Test/ServerScriptService/Systems` -> `ServerScriptService.Systems`
* `FPS-Test/StarterPlayerScripts/Controllers` -> `StarterPlayer.StarterPlayerScripts.Controllers`


3. Test with **Play Solo** (enters Warmup with `$9,000` credits) or **Local Server (2 Players)** (starts a full Attackers vs. Defenders match) and verify `[Server] Tactical FPS Match, Economy & Combat Services initialized` and `[Client] Tactical FPS Full Stack Initialized` appear in the Output window.

## AI Handoff Guidelines

* Keep `--!strict` at the top of all modules and preserve the `.legacy.luau` / `.local.luau` / `.luau` naming convention.
* Register any new `RemoteEvent` instances in `ReplicatedStorage/Shared/Remotes.luau` before referencing them in services or controllers.
* Keep `CombatService.luau`, `EconomyService.luau`, and `MatchService.luau` authoritative over damage, ammo, credits, and round state.


</ElicitationsGroup>

```
