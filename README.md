# Henchmen-U37

**Current build:** 0.10.14-alpha  
**Target:** PAYDAY 2 Update 37.1 + SuperBLT.

## One-time source import

The 0.10.14-alpha build archive is supplied separately as `Henchmen-U37-0.10.14-alpha.zip`. The GitHub connection available for this project can create Git commits and text files, but does not expose binary Release-asset upload. Therefore, the full source snapshot must be imported once from the ZIP on a PC with Git for Windows.

1. Download `Henchmen-U37-0.10.14-alpha.zip` from the build link supplied in this conversation.
2. Open your PAYDAY 2 installation folder, then `mods`.
3. Clone this repository as the mod folder (skip this step if you already cloned it):

   ```powershell
   git clone https://github.com/Jamemes/Henchmen-U37.git Henchmen-U37
   ```

4. Put the ZIP somewhere convenient, open `mods\\Henchmen-U37`, and run:

   ```powershell
   .\\IMPORT_BUILD_TO_MAIN.bat "C:\\path\\to\\Henchmen-U37-0.10.14-alpha.zip"
   ```

The script checks the archive layout, extracts the full mod source, commits it, and pushes it to `main`. It asks before copying over files with matching names.

## Later updates

After the one-time source import has been pushed, updates are simple:

```powershell
cd "PAYDAY 2\\mods\\Henchmen-U37"
git pull --ff-only origin main
```

Or run `UPDATE_MOD.bat` from the mod folder. No further ZIP handoff is needed once the initial import is complete.

## Repository status

This Git repository currently contains its bootstrap scripts and documentation. **The full playable mod source is not yet in remote `main`**; it will appear there only after `IMPORT_BUILD_TO_MAIN.bat` successfully pushes the 0.10.14-alpha ZIP contents. No GitHub Release asset is attached.

## 0.10.14-alpha validation

- 38 Lua files parsed; zero syntax errors.
- 15 regression scenarios passed (14 standalone test files plus an additional live-manager API guard).
- ZIP integrity check passed (45 entries; no CRC errors).
- SHA-256: `9b569b727bb2b48e634380e3789f26b9c200c257302acc9ace5bcae84ff55a01`.

These are static and mocked checks. PAYDAY 2 itself was not launched here. GUI rendering, live inventory callbacks, 3D previews, in-heist behavior, AI weapon behavior and multiplayer synchronization still require in-game testing. This is an alpha build.
