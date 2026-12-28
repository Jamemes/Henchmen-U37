# Henchmen-U37

**Current build: 0.10.13-alpha**  
Target: PAYDAY 2 Update 37.1 + SuperBLT.

This repository publishes tested source snapshots and a one-command updater. The complete mod source is included in the release archive under `releases/`.

## One-time setup

1. Install Git for Windows.
2. Clone this repository somewhere outside the game's `mods` folder:

   ```powershell
   git clone https://github.com/Jamemes/Henchmen-U37.git
   cd Henchmen-U37
   ```

3. Run `UPDATE_MOD.bat`. It pulls the newest `main` and installs the release into `PAYDAY 2/mods/Henchmen-U37`. Pass the game folder as an argument if it is not detected automatically:

   ```powershell
   .\UPDATE_MOD.bat "C:\Program Files (x86)\Steam\steamapps\common\PAYDAY 2"
   ```

## Updating

Run `UPDATE_MOD.bat` again. It performs `git pull --ff-only`, stages the new package, then replaces the installed mod. You do not need to manually download or extract release archives.

## Manual source access

The package contains the full `Henchmen-U37/` source folder. Extract it with Windows `tar.exe`:

```powershell
tar -xJf .\releases\Henchmen-U37-0.10.13-alpha.tar.xz
```

## Validation for 0.10.13-alpha

- 38 Lua files parsed with zero syntax errors.
- 14 standalone regression test files pass (including compatibility guards for Update 37.1 APIs).
- Archive integrity verified.
- SHA-256: `3232c756f7c26e688467ac7f8a1277213be5e723968859ddf7cd5908b4813977`

These checks are static/mocked checks. PAYDAY 2 itself has not been launched here. The UI rendering, live inventory callbacks, 3D preview, in-heist behavior, three-bot spawning and multiplayer synchronization still require in-game testing. This remains an alpha build; back up your save files and avoid public multiplayer until those paths are tested.

## Repository layout

- `releases/` — complete versioned source archives.
- `UPDATE_MOD.bat` — pull and install latest main build.
- `CHANGELOG.md` — release notes.
- `VALIDATION.md` — what was and was not verified.
