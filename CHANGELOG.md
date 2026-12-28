# Changelog

## 0.10.14-alpha

- Fixed early loading of Crew Management compatibility code: adapters are now installed when the Crew Management GUI is created, after the required game manager class is available.
- Made the compatibility file safe when evaluated before BlackMarketManager and related GUI classes are defined.
- Added guarded handling for missing crew_blackmarket_boolean methods to prevent page navigation and mouse-wheel crashes.
- Fixed the Update 37.1 populate_characters path where the optional BlackMarketGui argument may be nil; added a checked fallback to the active menu component.
- Added a regression harness for early compatibility-file loading and nil GUI callback arguments.

## 0.10.13-alpha

- Updated crafted AI weapon spread to derive the spread level from selected player weapon statistics plus compatible blueprint-part modifiers.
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
