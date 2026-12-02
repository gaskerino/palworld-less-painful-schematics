# Less Painful Schematics – design notes

## Goals
1. Learning a schematic also unlocks every lower rarity of the same recipe.
2. A schematic only unlocks its recipe once the base recipe is unlocked (where a base recipe exists).
3. Tiered "essence" resource: salvaging schematics yields essence of their tier (rarer = more);
   schematic crafting recipes cost essence instead of 5x lower-rarity schematics.

How schematics work (vanilla): a schematic is never used or consumed. A recipe with an `UnlockItemID`
is available **while that schematic is in the player's inventory or in base storage** (chests,
SchematicShelf bookshelf...); lose the schematic, lose the recipe. The mod's checks must look in the
same places the game does.
So in this mod "unlock" means "available while held":
- Rule 1: holding rarity N of a family makes rarities 1..N-1 of that family available too
  (players only need to keep the highest one -> less inventory clutter).
- Rule 2: holding a schematic does nothing until the base recipe's tech is unlocked; the recipe simply
  stays hidden. The schematic is kept. No messages or save data needed.
- Salvaging a schematic gives up its recipe (unless another copy / a higher rarity is still held).

Engine hooks to investigate (`UPalTechnologyData`, header dump): `IsUnlockCraftRecipe(craftRecipeName)`,
`FilteringUnlockedRecipe(in, out)`, `IsDeniedRecipe(RecipeID)` / `DenyRecipeList`, `IsUnlockRecipeTechnology`.
Open risk: if the game calls these natively (C++ to C++), UE4SS Lua hooks won't see those calls and a
C++ UE4SS mod may be needed.

## Decided
- **One tier per armor set.** A tier starts at the tech level of that set's base body armor:
  T1 Cloth (Lv 1), T2 Pelt (12), T3 Metal/"Copper" (23), T4 Refined Metal/"Iron" (37),
  T5 Pal Metal (46), T6 Plasteel (51), T7 Hexolite (59), T8 Ancient (68).
- Tech-gated families: tier = tier of the base recipe's tech level.
- Schematic-only families: tier from item Rank, using the median tech level of gated families with
  that Rank (Rank 1 -> T1, 2 -> T3, 3 -> T4, 4 -> T6, 5 -> T7, 10 -> T8). After the exclusions below
  this only affects the Hallowed set, Excalibur, Nightglow, Terra Blade, Terraprisma, Vortex Beater (T4)
  and Multi Guided Missile Launcher (T6).
- **Kept vanilla:** boss summon slabs and the Celestial Sigil (all `PalSummon_*` families), and the Echoing Flute (`WhaleWhistle`).
- **Kept vanilla:** every family whose schematics all share one rarity (83 families): all accessories,
  baits, fishing rods, Fishing Magnet, Zoe's costume, and the Legendary-only gear
  V1/V2 Armor, Meteor Launcher, Lily's Spear, Enhanced Lily's Spear. "Vanilla" means fully untouched:
  no essence, no salvage, and rules 1 and 2 don't apply either.
- **Kept vanilla:** families where at most one rarity can be obtained in game (26 families): all 22 hats
  (only Common, from a shop), Marksman Revolver and Core Eject Shotgun (only Legendary, from a shop),
  Fire/Poison Arrow Crossbow (no schematic obtainable). "Obtainable" = referenced by loot tables,
  Pal drops, shops, pickups, arena/NPC rewards or quest blueprints (`tools\sources.ps1`).
  The 9 quest-reward schematics are all Rare and for gear that also drops elsewhere.
- Result: 88 families in the system (T1 5, T2 5, T3 12, T4 22, T5 5, T6 13, T7 12, T8 14), 116 vanilla.
  Every rarity of every in-system family is obtainable in vanilla.

- **Keep all 8 tiers** despite uneven family counts (T1 5, T2 5, T5 5 vs T4 22): each tier's essence
  comes from and is spent on its own schematics, so supply scales with demand.
- Rank-based tiers confirmed by drop location: Yakushima items (Lv 33–45 area) -> T4;
  Multi Guided Missile Launcher (oil rig pools, mostly T6 gear) -> T6.

- **No technical manuals in schematic recipes (for now):** lower-grade manuals become scarce at higher
  levels, so a tier-matched manual cost would bottleneck. Crafting costs are essence only.

## Essence numbers (starting values, per tier – tune during testing)
Vanilla schematic drop share (in-system families, loot tables): Uncommon 54.6%, Rare 27.3%, Epic 12.8%, Legendary 3.2%.

**Decided (2026-12-02): Legendary costs 150 notes, other rarities scaled the same = 1.2x vanilla**, counting
1 note = 1 Uncommon schematic (vanilla chain: Rare = 5 U, Epic = 25 U, Legendary = 125 U). Reason: no
lower-rarity schematics are needed any more, and notes pool across every item of a tier, so it costs more
than vanilla. (First tried 1.5x = Legendary 188; the user settled on 150.)

| Rarity    | Salvage gives | Crafting costs |
|-----------|---------------|----------------|
| Common    | 1             | 1              |
| Uncommon  | 1             | 2              |
| Rare      | 2             | 6              |
| Epic      | 10            | 30             |
| Legendary | 50            | 150            |

Salvage returns ~1/3 of the crafting cost (min 1) so craft-then-salvage can't create notes (Common/Uncommon
: Common breaks even; Uncommon set to 2 on purpose so it doesn't). Average drop ≈ 4 notes, so a Legendary ≈ 38 same-tier schematic drops (Epic ≈ 8). No tier
conversion yet. (Earlier starting values: salvage 1/2/5/15, cost 3/6/15/50.)

## Salvage station
- **Decided:** salvage at an existing workbench (data-only recipes, one per in-system schematic: 1 schematic -> N essence).
- How benches pick recipes (from the header dump): `UPalMapObjectConvertItemModel` /
  `UPalMapObjectItemConverterParameterComponent` list a recipe if its **product's** item type is in the
  bench's `TargetTypesA`/`TargetTypesB` (and rank <= `TargetRankMax`). PalSchema can edit these, as KeyItems does.
- Plan: give essence items TypeA/TypeB = Blueprint, so salvage recipes show up on the same bench that
  crafts schematics today. Side effect: essence also fits SchematicShelf's schematic-only bookshelf.
- The schematic bench is the **Drafting Table** (`BP_BuildObject_CompositeDesk`, build id `CompositeDesk`):
  `TargetTypesA/B = Blueprint`, `TargetRankMax = 1`, so essence items need Rank <= 1. It is the only
  build object that targets Blueprint items. Unlocked by tech `CompositeDesk` at **Lv 45**.
- **Decided: keep the Drafting Table at Lv 45 (vanilla timing).** T1–T4 schematics are collected until
  then and salvaged/crafted from Lv 45 on, same as vanilla schematic crafting.

## Naming and icons
- **Decided: the tiered resource is called "Research Notes"** ("<Tier> Research Notes"). Item IDs are
  `LPS_ResearchNotes_T1..T8` (were `SR_Essence_T*` until 2026-12-02); "essence" in older notes means Research Notes.
- **Tested OK:** salvaging pulls the schematic from base storage.
- **Decided: salvage recipes keep the shared Research Notes icon.** A recipe row has no icon of its own:
  the bench shows the product's icon and name, so per-schematic icons would need one product item per
  schematic (363 "Salvage: <schematic>" items) plus a Lua hook that swaps them for Research Notes.
  Considered and dropped as not worth it; revisit if the salvage list proves too hard to search.
- PalSchema loads PNG icons from `<mod>\resources\images\<name>.png` via `"IconTexture": "$resource/<Mod>/<name>"`
  (seen in PalVariantPandemonium), so no UE cooking is needed for icons.
- All 578 schematic items use the same `IconName` "Blueprint" in DT_ItemDataTable; per-item art (if any) is
  drawn by the UI. Composite = item icon (`T_itemicon_*` of the unlocked product) + schematic/notes badge.

## Open
- Rule 2 behaviour for a schematic used too early: block it, or consume it and defer the unlock.
- Essence yield per rarity, crafting costs, salvage station.

## Build (data part, PalSchema)
- `tools\build-mod.ps1` -> `mod\LessPainfulSchematics\` (tuning values at the top of the script):
  - `items\research_notes.json`: `LPS_ResearchNotes_T1..T8` ("<Tier> Research Notes"), TypeA/B Blueprint, Rank 1,
    schematic icon, stack 9999, weight 0.
  - `raw\salvage_recipes.json`: `LPS_Salvage_<schematic>` = 1 schematic -> N notes (363 recipes).
  - `raw\schematic_recipes.json`: every in-system schematic craftable from its tier's essence
    (275 vanilla rows replaced, 88 new rows for each family's lowest rarity).
  - `translations\en\schematic_names.json`: in-system schematics are renamed from "Sword Schematic 3" to
    "Sword Schematic (Epic)" (vanilla name minus the trailing number + rarity). English only.
- Common-rarity schematics (11 Yakushima/oil-rig families) weren't in the table: using salvage 1, craft 2.
- `tools\install.ps1` copies it to `Z:\Mods\NativeMods\UE4SS\Mods\PalSchema\mods\LessPainfulSchematics`
  (`-Uninstall` removes it).
- Rules 1 and 2 (logic part) are not built yet.

## Build (logic part, UE4SS Lua)
- Source `lua\LessPainfulSchematics\Scripts\main.lua`, installed to `Z:\Mods\NativeMods\UE4SS\Mods\LessPainfulSchematics`
  (with `enabled.txt`) by `tools\install.ps1`. Logs to UE4SS.log with prefix `[LPS]`.
- Probe results (2026-12-02): `UPalUIUtility::FilteringWorkSpaceRecipe(World, In, Out)` fires every time a bench
  list opens and is the schematic filter (weapon bench: in 1005 -> out 728, removed = recipes whose schematic
  isn't held). `IsUnlockCraftRecipe`, `FilteringUnlockedRecipe`, `IsDeniedRecipe` never reach Lua (native-only).
  Starting production calls `ChangeRecipe_ServerInternal`.
- Implementation: post hook on `FilteringWorkSpaceRecipe`. Rule 1 = if Out keeps any recipe of a family, add that
  family's lower-rarity recipes from In (the game's own filter decides what is held, so inventory + base storage
  are covered for free). Rule 2 = drop a family's recipes while its base tech isn't in the local player's
  `UnlockedTechnologyNameArray` (via `UPalUtility::GetLocalTechnologyData`). Family data: `Scripts\data.lua`,
  generated by `build-mod.ps1`.
- Salvage recipes have `UnlockItemID` = the schematic they consume, so the Drafting Table only lists salvage
  for schematics you hold.
- **Tested OK (2026-12-02, single player):** rule 1 (weapon bench 1005 -> game 727 -> +45 lower rarities, and
  they craft: no server re-check), salvage list limited to held schematics, rarity names.
- **Rule 2 tested OK (2026-12-02, new save + Ctrl+F8 test kit):** locked families hidden (`-rule2=6`); after
  unlocking Cloth Outfit all four rarities appeared (`+rule1=3 -rule2=5`).
- Multiplayer/dedicated server untested.
- Debug: `DEBUG_KIT = true` in main.lua binds Ctrl+F8 to a test kit (cloth/pelt/bow/sword/ancient/hallowed
  Legendary schematics + Research Notes). **Turn off before release.**

## Data and tools
- Game exports (FModel): `C:\Modding\FModel\Exports`
- `tools\families.ps1` -> `analysis\families.csv` (one row per family with tier). Tier rules live at the top of the script.
- `tools\analyze.ps1` -> `analysis\schematics.csv` (one row per schematic).
- `tools\sources.ps1` -> `analysis\schematic_sources.csv` (where each schematic can be obtained). Run it
  before `families.ps1`, which uses it to drop families with one obtainable rarity.
  Exports needed: `Pal/DataTable` and `Pal/Blueprint/Quest`.
- `tools\armor.ps1` lists armor/shield/glider progression in the tech tree.
- Relevant functions from the UE4SS header dump: `IsUnlockRecipeTechnology`, `RequestUnlockRecipeTechnology`, `GetRecipeTechlonogy`.
