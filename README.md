# FilterHelperExt

Suggest context-aware filters and logistic requests from connected entities.

A fork of [Filter Helper](https://mods.factorio.com/mod/FilterHelper) by Momo. Open a supported entity to show suggestions from connected inventories, belts, recipes, circuit signals, fuel, and fluids, including quality and spoilage results.

## Controls

| Button | Action |
| --- | --- |
| Left-click / Right-click | Add / remove a filter; in requester and buffer chests, add / remove one stack from the request. |
| Shift + Left-click / Right-click | Containers: filter every occupied slot holding the item / remove all matching filters. Requests: add / remove five stacks. |
| Ctrl + Left-click / Right-click | Containers: filter all valid slots / remove all matching filters. Requests: fill the chest / remove the request. |
| Ctrl + Shift + Left-click | Containers: set the filter on every slot. |
| Q (pipette) | Pipette the suggested item into your cursor. |

## Settings

All settings are runtime global settings.

| Setting | Default | Options |
| --- | --- | --- |
| Enable filters when setting filter for inserter | Enabled | Enabled / disabled |
| Set an item to always show on splitters | `deconstruction-planner,no-item` | Comma-separated item names; blank disables it |
| Add compatible fuel items to filters | Enabled | Enabled / disabled |
| Only show result qualities for unlocked qualities | Disabled | Enabled / disabled |

## Installation

Install from the [Factorio mod portal](https://mods.factorio.com/mod/FilterHelperExt).

## Development

Runtime modules live in `src/`; `control.lua` registers events. See [MOD_CONVENTIONS.md](MOD_CONVENTIONS.md) for repository conventions.

Run unit tests with `docker compose run --rm test`.

## Packaging

Run `./package.ps1` in PowerShell with `7z` on PATH. The script reads the mod name and version from `info.json` and writes `dist/FilterHelperExt_<version>.zip`. It includes runtime modules, locale, metadata, changelog, and thumbnail.

Before a release, update the version in `info.json` and add a `changelog.txt` entry. Upload the archive and use `DESCRIPTION.md` for the portal listing.
