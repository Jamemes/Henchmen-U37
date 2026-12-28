# Henchmen-U37

Original PAYDAY 2 Crew Management interface port for PAYDAY 2 Update 37.1.

**Current build:** 0.10.13-alpha

## Install directly with Git

Open a terminal in the PAYDAY 2 installation folder and run:

```powershell
cd .\mods
git clone https://github.com/Jamemes/Henchmen-U37.git Henchmen-U37
```

For later updates:

```powershell
git -C .\Henchmen-U37 pull --ff-only
```

The repository root is the mod root. Clone it directly into `PAYDAY 2\mods\Henchmen-U37`.

## Manual install

Download the build archive from the repository's Releases or the `dist` folder and extract the `Henchmen-U37` directory into `PAYDAY 2\mods\`.

## Compatibility

Target version: PAYDAY 2 Update 37.1 with SuperBLT.

The port reuses the original Crew Management GUI structure and conditionally adapts APIs missing from Update 37.1. Existing game methods are preserved when present.

## Verification

The repository includes Lua regression harnesses under `tests/`. Passing static tests does not replace in-game testing. Real gameplay, multiplayer synchronization, inventory navigation, 3D preview, and AI weapon behavior must be verified in PAYDAY 2 Update 37.1.

## Development

- `hooks/` — game hooks and compatibility adapters
- `loc/` — English and Russian localization
- `tests/` — Lua regression harnesses
- `CREW_MANAGEMENT_API_AUDIT.md` — API compatibility audit
- `TESTING.md` — validation notes
- `CHANGELOG.md` — changes by build
