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
- **Research Notes icons (2026-12-02, decided):** original drawn icons, one per tier: two paper sheets with ruled
  lines, the tier's body armor sketched in ink, and a tier-coloured bookmark with the tier number.
  `tools\notes-icons.ps1` draws them into `icons\LPS_ResearchNotes_T<n>.png` (called by `build-mod.ps1`), so they go
  through the custom icon path. Game icons (Technical Manuals, treasure map scroll) were considered and rejected.
- **Salvage recipe icons (2026-12-02, tested OK: grid, detail pane, hover popup):** schematic background + crafted
  item's icon + the tier's Research Notes icon as a badge (`$notesScale` = 45%, `$notesCorner` = TopLeft: the
  bench count sits bottom right). **No extra items** (fake product/icon items were rejected).
  `build-mod.ps1` composites the PNGs from the FModel texture export (`Others/InventoryItemIcon/Texture`) into
  `lua\...\icons\salvage\` (88 images, shared per crafted icon + tier) and writes `Scripts\salvage_icons.lua`.
  Lua loads them with `KismetRenderingLibrary:ImportFileAsTexture2D` (cached while the texture is alive).
  **UE4SS gotcha:** for Blueprint functions the hook callback runs *after* the function body, and the "post"
  callback is never called. So we can't pre-empt the game's async notes-texture load; instead:
  - grid row: `WBP_PalItemIconBase:Setup` hook clears a per-widget salvage mark; `WBP_PalConvertItemMenu_RecipeSlotButton:Setup`
    hook (runs after, Setup is nested) marks the row's `WBP_PalInGameMenuItemIcon` and sets the PNG;
    `WBP_PalInGameMenuItemIcon:LoadedTextureEvent` hook puts the PNG back after the notes texture arrives.
  - detail pane: `WBP_IngameMenu_WorkSpace:OnClickedRecipeSlot` (recipe from `LastSelectedSlot.RecipeID`) marks
    its icon the same way and sets `Image_Icon_Shadow`.
  - hover popup: `WBP_InventoryEquipment_ItemInfo:SetupByDisplayInfo` (recipe in `CachedDisplayInfo.RecipeID`)
    sets `Image_ItemIcon` / `Image_ItemIconShadow`, hides `Image_ItemIcon_BP`.
  The row and popup widget classes load only when their menu opens: registration is retried on ClientRestart
  (with `LoadAsset` of the widget) and on every bench list build.
- **How the schematic icon is drawn** (bytecode of `WBP_PalItemIconBase`, 2026-12-02): `Setup(id)` loads the
  item's own `IconTexture` into the main image, then `Set BPIcon(id)` calls `BP_PalUIFunctionLibrary:GetBlueprintItemIcon`
  and, if valid, shows the crafted item's icon on top (`Image_Main_BP` in `WBP_PalInGameMenuItemIcon`;
  `WBP_PalCommonItemIcon` ignores the overlay and only shows `IconTexture`).
- **Custom schematic icons (tested OK 2026-12-02 with placeholder PNGs on a schematic and on Research Notes):** `icons\<ItemId>.png` -> `build-mod.ps1` copies it to
  `resources\images\`, sets the item's `IconTexture` (`items\schematic_icons.json` for vanilla schematics, or the
  Research Notes entry) and lists the id in `Scripts\icons.lua`. `main.lua` post-hooks `Set BPIcon` and collapses
  `Image_Main_BP` for listed ids. Ids without a PNG keep the vanilla overlay (fallback). The PNG is the whole icon:
  draw the schematic background into it if wanted. Not covered: any widget that calls `GetBlueprintItemIcon` itself.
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
- Debug (both off by default): `DEBUG = true` in main.lua logs bench lists and hook registration;
  `DEBUG_KIT = true` binds Ctrl+F8 to a test kit (cloth/pelt/bow/sword/ancient/hallowed Legendary schematics +
  Research Notes).

## Data and tools
- Game exports (FModel): `C:\Modding\FModel\Exports`
- `tools\families.ps1` -> `analysis\families.csv` (one row per family with tier). Tier rules live at the top of the script.
- `tools\analyze.ps1` -> `analysis\schematics.csv` (one row per schematic).
- `tools\sources.ps1` -> `analysis\schematic_sources.csv` (where each schematic can be obtained). Run it
  before `families.ps1`, which uses it to drop families with one obtainable rarity.
  Exports needed: `Pal/DataTable` and `Pal/Blueprint/Quest`.
- `tools\armor.ps1` lists armor/shield/glider progression in the tech tree.
- Relevant functions from the UE4SS header dump: `IsUnlockRecipeTechnology`, `RequestUnlockRecipeTechnology`, `GetRecipeTechlonogy`.
