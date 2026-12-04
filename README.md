# Less Painful Schematics

A Palworld mod that makes schematics less of a grind.

- **Higher rarities include the lower ones.** A Legendary schematic also gives you the Epic, Rare and
  Uncommon recipes of the same item, so you only need to keep the best one.
- **Schematics follow the tech tree.** A schematic's recipes stay hidden until you have unlocked the base
  recipe's technology. Your schematic is kept and starts working the moment you unlock it.
- **Research Notes instead of schematic chains.** Salvage schematics you don't need into Research Notes, and
  spend the notes to craft any schematic of the same tier. No more crafting 5 Rares into an Epic of the same item.
- **Readable names.** "Sword Schematic 3" becomes "Sword Schematic (Epic)".

As in vanilla, a schematic is never used up: its recipes are available while it is in your inventory or base storage.

> [!WARNING]
> **Vibe coded.** This mod was built largely with an AI coding assistant (Claude). The design decisions are
> mine and everything was tested in game, but only in single player and on throwaway saves. The code has not
> had a thorough human review. Use it at your own risk and **back up your saves** before installing.

## Research Notes

There are 8 tiers of notes, one per armor set: Cloth, Pelt, Metal, Refined Metal, Pal Metal, Plasteel,
Hexolite and Ancient. Each schematic belongs to the tier of its item's technology level (or, for schematic-only
gear, its item rank). The Terraria gear from Yakushima (Hallowed armor, Terra Blade, Excalibur...) has its own
side tier outside that progression, Hallowed Research Notes.

The Drafting Table list shows all schematic crafting recipes first, then all salvage recipes, each sorted by tier,
then item, then rarity. Each salvage recipe has the rarity colour of the item its schematic crafts.

Salvaging and crafting happen at the **Drafting Table** (unlocked at level 45, same as vanilla schematic crafting).
The Drafting Table only lists salvage recipes for schematics you currently hold.

| Rarity    | Salvage gives | Crafting costs |
|-----------|---------------|----------------|
| Common    | 1             | 1              |
| Uncommon  | 1             | 2              |
| Rare      | 2             | 6              |
| Epic      | 10            | 30             |
| Legendary | 50            | 150            |

Crafting costs about 1.2x vanilla (vanilla: 125 Uncommon schematics of the same item make one Legendary), because
notes pool across every item of a tier and lower-rarity schematics are no longer needed. Salvage returns about a
third of the crafting cost, so crafting and salvaging back never gains notes.

## What stays vanilla

Schematics that have nothing to stack or that are special are left untouched (no notes, no salvage, rules above
don't apply):

- Boss summon slabs, the Celestial Sigil and the Echoing Flute
- Schematics that only exist in one rarity: accessories, baits, fishing rods, Fishing Magnet, Zoe's costume,
  V1/V2 Armor, Meteor Launcher, Lily's Spear, Enhanced Lily's Spear
- Families where only one rarity can be obtained in game: hats, Marksman Revolver, Core Eject Shotgun,
  Fire/Poison Arrow Crossbow

That leaves 88 item families (363 schematics) in the system.

## Requirements

- [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) (tested with v4.0.0)
- [PalSchema](https://github.com/Okaetsu/PalSchema) (tested with 0.6.72)

## Installation

The mod has two parts. Copy both into your game's UE4SS mods folder
(`Pal\Binaries\Win64\ue4ss\Mods\` or wherever your UE4SS `Mods` folder is):

| From this repo                      | To                                       |
|-------------------------------------|------------------------------------------|
| `mod\LessPainfulSchematics\`        | `Mods\PalSchema\mods\LessPainfulSchematics\` |
| `lua\LessPainfulSchematics\`        | `Mods\LessPainfulSchematics\`            |

Then create an empty `enabled.txt` in `Mods\LessPainfulSchematics\` (or add `LessPainfulSchematics : 1` to
`mods.txt`). Restart the game; data changes only load at startup.

To uninstall, delete both folders. Research Notes items in your saves will become unknown items, so use the
notes or salvage results up before removing the mod, and back up your save.

## Known limitations

- Only tested in single player. Multiplayer and dedicated servers are untested.
- Rarity names are English only; other languages keep the numbered names.

## How it works

- **Data part (PalSchema JSON, `mod\`):** adds the 9 Research Notes items (8 tiers + the Hallowed side tier), one salvage recipe per schematic
  and rewrites schematic crafting recipes to cost notes, and overrides the schematic names.
- **Logic part (UE4SS Lua, `lua\`):** hooks `UPalUIUtility::FilteringWorkSpaceRecipe`, the function that
  filters a bench's recipe list down to the schematics you hold. Rule 1 adds back lower-rarity recipes of any
  family the game kept; rule 2 removes families whose base technology isn't unlocked yet.
- **Icons:** each tier of Research Notes has its own icon, and a salvage recipe shows the schematic's item with
  a notes badge instead of a plain notes icon (bench list, recipe details and hover popup). The Lua part swaps
  these in at runtime from PNGs in `icons\salvage\`; schematics can also get their own icon from `icons\` (see
  `icons\README.md`).

## Building from source

Everything in `mod\` and `lua\...\data.lua` is generated by PowerShell scripts from the game's data tables.

1. Export `Pal/Content/Pal/DataTable`, `Pal/Content/Pal/Blueprint/Quest`, `Pal/Content/L10N/en` and (as PNG
   textures, for the icons) `Pal/Content/Others/InventoryItemIcon/Texture` with
   [FModel](https://fmodel.app) (needs a `.usmap` mappings file) to `C:\Modding\FModel\Exports`.
2. Run, in order:
   ```powershell
   .\tools\sources.ps1     # where each schematic can be obtained -> analysis\schematic_sources.csv
   .\tools\families.ps1    # groups schematics into families and tiers -> analysis\families.csv
   .\tools\build-mod.ps1   # generates mod\, lua\...\*.lua and all icons (tuning values at the top; custom icons from icons\)
   .\tools\install.ps1     # copies both parts into the game (-Uninstall removes them)
   ```
   Paths are parameters with defaults for the author's setup; pass `-Exports`, `-Root`, `-Target` etc. to change them.

Design decisions and their reasons are in [DESIGN.md](DESIGN.md).
