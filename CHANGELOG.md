# Changelog

## 0.10.13-alpha

- Updated crafted AI weapon spread to derive the spread level from the selected player weapon statistics plus compatible blueprint-part modifiers.
- Applies standing/moving spread values and horizontal/vertical multipliers.
- Excludes forbidden parts and caches computed part statistics per assembled blueprint.
- Carries forward the Update 37.1 compatibility work for the original Crew Management component, mask-icon fallbacks, armor geometry variants and guarded manager APIs.
- Preserves native methods where they exist and adds compatibility behavior only where needed.

## 0.10.12-alpha

- Reworked the outfit slot to use Update 37.1 armor model variants instead of modern player-style APIs.
- Added compatibility tests for the U37.1 armor API and GUI selection path.

## 0.10.11-alpha

- Added additional fallbacks for mask, weapon and character icons.
- Guarded modern inventory and manager calls that are absent in Update 37.1.

## Earlier builds

See the `CHANGELOG.md` inside the source snapshot for the full build history.
