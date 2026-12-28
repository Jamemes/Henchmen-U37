# Henchmen-U37

**Build to import:** 0.10.13-alpha  
**Target:** PAYDAY 2 Update 37.1 + SuperBLT.

## One-time bootstrap

The repository is ready for source control, but the full 0.10.13 source snapshot still needs to be imported once. The connected GitHub interface can write text and Git objects, but cannot upload a large ZIP release asset directly.

1. Download the verified build archive from the build link supplied with this handoff: `Henchmen-U37-0.10.13-alpha.zip`.
2. Open your PAYDAY 2 installation folder, then `mods`.
3. Clone this repository directly as the mod folder:

   ```powershell
   git clone https://github.com/Jamemes/Henchmen-U37.git Henchmen-U37
   ```

4. Put the ZIP somewhere convenient, open `mods\Henchmen-U37`, and run:

   ```powershell
   .\IMPORT_BUILD_TO_MAIN.bat "C:\path\to\Henchmen-U37-0.10.13-alpha.zip"
   ```

The script extracts the mod into the repository root, commits the complete source snapshot, and pushes it to `main`. It asks before replacing tracked project files.

## Later updates

After the first import, updates are simple:

```powershell
cd "PAYDAY 2\mods\Henchmen-U37"
git pull --ff-only origin main
```

Or run `UPDATE_MOD.bat` from the mod folder. No more ZIP downloads are needed after the one-time bootstrap.

## Current repository state

Until the one-time import is run, this repository contains the Git bootstrap and project documentation, **not the full playable mod source**. Do not treat the current `main` checkout as an installable release before the import succeeds. No GitHub Release asset has been published yet.

## Validation of build 0.10.13-alpha

- 38 Lua files parsed with zero syntax errors.
- 15 standalone regression harnesses passed.
- ZIP archive integrity verified.
- Build SHA-256: `c9b8f5ca47c08dbbe0527521e6821fcb4b712f1c9205b6756239272371e31a12`

These are static and mocked checks. PAYDAY 2 itself was not launched here. GUI rendering, live inventory callbacks, 3D previews, in-heist behavior, AI weapon behavior and multiplayer synchronization still require in-game testing. This remains an alpha build.
