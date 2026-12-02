param(
    [string]$Root    = 'C:\Modding\LessPainfulSchematics',
    [string]$Exports = 'C:\Modding\FModel\Exports\Pal\Content'
)
# Generates the PalSchema data part of the mod from analysis\families.csv:
#   items\essence.json            8 "Research Notes" items (one per tier; IDs stay SR_Essence_T* so saves keep them)
#   raw\salvage_recipes.json      1 schematic -> N essence, per in-system schematic
#   raw\schematic_recipes.json    schematic crafting rewritten to cost essence
# Run tools\sources.ps1 and tools\families.ps1 first.

# ---- tuning (starting values, see DESIGN.md) ------------------------------------------------
# Rarity: 0 Common, 1 Uncommon, 2 Rare, 3 Epic, 4 Legendary
# Crafting cost = 1.2x vanilla (Legendary 150), counting 1 note = 1 Uncommon schematic (vanilla: Rare = 5 U,
# Epic = 25 U, Legendary = 125 U). Salvage gives back ~1/3 of the crafting cost (min 1), so craft-then-salvage
# never gains notes.
$craftCost    = @{ 0 = 1; 1 = 2; 2 = 6; 3 = 30; 4 = 150 }   # Uncommon 2 (not 1.2 -> 1) so salvage-craft loses a note
$salvageYield = @{ 0 = 1; 1 = 1; 2 = 2; 3 = 10; 4 = 50 }
$salvageWork  = 500.0     # vanilla schematic crafting uses 1000
$craftWork    = 1000.0
$tierNames    = @('Cloth', 'Pelt', 'Metal', 'Refined Metal', 'Pal Metal', 'Plasteel', 'Hexolite', 'Ancient')
$essenceIcon  = '/Game/Others/InventoryItemIcon/Texture/T_itemicon_Material_Blueprint.T_itemicon_Material_Blueprint'
# ---------------------------------------------------------------------------------------------

$out = Join-Path $Root 'mod\LessPainfulSchematics'
New-Item -ItemType Directory -Force "$out\items", "$out\raw" | Out-Null

function Get-Rows($path) {
    $j = Get-Content $path -Raw -Encoding UTF8 | ConvertFrom-Json
    $h = @{}
    foreach ($o in $j) { if ($o.Rows) { foreach ($p in $o.Rows.PSObject.Properties) { $h[$p.Name] = $p.Value } } }
    $h
}
function Save-Json($obj, $path) {
    $json = $obj | ConvertTo-Json -Depth 10
    [IO.File]::WriteAllText($path, $json, (New-Object Text.UTF8Encoding($false)))
}
function New-Recipe($product, $count, $work, $materialId, $materialCount, $unlock = 'None') {
    $r = [ordered]@{
        Product_Id = $product; Product_Count = $count; WorkAmount = $work; WorkableAttribute = 0
        UnlockItemID = $unlock
        Material1_Id = $materialId; Material1_Count = $materialCount
    }
    foreach ($i in 2..5) { $r["Material$($i)_Id"] = 'None'; $r["Material$($i)_Count"] = 0 }
    $r.EnergyType = 'EPalEnergyType::None'; $r.EnergyAmount = 0; $r.CraftExpRate = 1.0; $r.DenyRecipeChain = @()
    $r
}

$items   = Get-Rows "$Exports\Pal\DataTable\Item\DT_ItemDataTable.json"
$recipes = Get-Rows "$Exports\Pal\DataTable\Item\DT_ItemRecipeDataTable.json"
$craftRowByProduct = @{}
foreach ($k in $recipes.Keys) { if ($recipes[$k].Product_Id -like 'Blueprint_*' -or $recipes[$k].Product_Id -like 'PalSummon_*') { $craftRowByProduct[$recipes[$k].Product_Id] = $k } }

# ---- essence items ----
$essence = [ordered]@{}
for ($t = 1; $t -le $tierNames.Count; $t++) {
    $id = "SR_Essence_T$t"
    $name = $tierNames[$t - 1]
    $essence[$id] = [ordered]@{
        Name          = "$name Research Notes"
        Description   = "Tier $t ($name) research notes. Salvage $name-tier schematics at the Drafting Table to get them, and spend them there to craft $name-tier schematics."
        Type          = 'Generic'
        ID            = $id
        IconTexture   = $essenceIcon
        TypeA         = 'Blueprint'   # the Drafting Table only lists recipes whose product is a Blueprint item
        TypeB         = 'Blueprint'
        Rank          = 1             # Drafting Table TargetRankMax = 1
        Rarity        = 1
        Price         = 0
        MaxStackCount = 9999
        Weight        = 0.0
    }
}
Save-Json $essence "$out\items\essence.json"

# ---- recipes ----
$families = Import-Csv "$Root\analysis\families.csv" -Delimiter ';' | Where-Object { $_.SuggestedTier -ne 'Vanilla' }
$salvage = [ordered]@{}
$craft   = [ordered]@{}
$skipped = @()
foreach ($f in $families) {
    $tier = [int]($f.SuggestedTier -replace '^T(\d+).*$', '$1')
    $ess  = "SR_Essence_T$tier"
    foreach ($bp in ($f.SchematicIds -split ' ')) {
        if (-not $items[$bp]) { $skipped += $bp; continue }
        $rarity = [int]$items[$bp].Rarity
        # UnlockItemID = the schematic itself: the game then lists a salvage recipe only while that schematic
        # is held (inventory or base storage), like any schematic recipe.
        $salvage["SR_Salvage_$bp"] = New-Recipe $ess $salvageYield[$rarity] $salvageWork $bp 1 $bp
        $row = if ($craftRowByProduct[$bp]) { $craftRowByProduct[$bp] } else { $bp }
        $craft[$row] = New-Recipe $bp 1 $craftWork $ess $craftCost[$rarity]
    }
}
Save-Json ([ordered]@{ DT_ItemRecipeDataTable_Common = $salvage }) "$out\raw\salvage_recipes.json"
Save-Json ([ordered]@{ DT_ItemRecipeDataTable_Common = $craft })   "$out\raw\schematic_recipes.json"

# ---- schematic names: "Sword Schematic 3" -> "Sword Schematic (Epic)" (in-system families only) ----
$nameRows = Get-Rows "$Exports\L10N\en\Pal\DataTable\Text\DT_ItemNameText_Common.json"
$rarityLabel = @{ 0 = 'Common'; 1 = 'Uncommon'; 2 = 'Rare'; 3 = 'Epic'; 4 = 'Legendary' }
$renames = [ordered]@{}
foreach ($f in $families) {
    foreach ($bp in ($f.SchematicIds -split ' ')) {
        $row = $nameRows["ITEM_NAME_$bp"]
        if (-not $row -or -not $items[$bp]) { continue }
        $base = $row.TextData.LocalizedString -replace '\s+\d+$', ''
        $renames["ITEM_NAME_$bp"] = "$base ($($rarityLabel[[int]$items[$bp].Rarity]))"
    }
}
New-Item -ItemType Directory -Force "$out\translations\en" | Out-Null
Save-Json ([ordered]@{ DT_ItemNameText_Common = $renames }) "$out\translations\en\schematic_names.json"
"schematic names:    $($renames.Count)"

# ---- Lua data for rules 1 and 2 (lua\LessPainfulSchematics\Scripts\data.lua) ----
# Per family: the gear recipes (rows with an UnlockItemID) with their schematic rarity, and the
# technology that unlocks the base recipe (rule 2; empty for schematic-only families).
$tech = Get-Rows "$Exports\Pal\DataTable\Technology\DT_TechnologyRecipeUnlock.json"
$recipeTech = @{}
foreach ($t in $tech.Keys) { foreach ($r in $tech[$t].UnlockItemRecipes) { $recipeTech[$r] = $t } }
$recipesBySchematic = @{}
foreach ($k in $recipes.Keys) {
    $u = $recipes[$k].UnlockItemID
    if ($u -and $u -ne 'None') { if (-not $recipesBySchematic[$u]) { $recipesBySchematic[$u] = @() }; $recipesBySchematic[$u] += $k }
}
$lua = New-Object Text.StringBuilder
[void]$lua.AppendLine('-- Generated by tools\build-mod.ps1 - do not edit.')
[void]$lua.AppendLine('-- families[i] = { tech = <technology that unlocks the base recipe or "">, recipes = { {id, rarity}, ... } }')
[void]$lua.AppendLine('return {')
$luaRecipes = 0
foreach ($f in $families) {
    $techName = if ($f.BaseRecipe -and $recipeTech[$f.BaseRecipe]) { $recipeTech[$f.BaseRecipe] } else { '' }
    $entries = foreach ($bp in ($f.SchematicIds -split ' ')) {
        foreach ($rk in @($recipesBySchematic[$bp])) { if ($rk) { "{`"$rk`",$([int]$items[$bp].Rarity)}" } }
    }
    $entries = @($entries)
    $luaRecipes += $entries.Count
    [void]$lua.AppendLine("  { tech = `"$techName`", recipes = { $($entries -join ', ') } }, -- $($f.Name)")
}
[void]$lua.AppendLine('}')
$luaDir = Join-Path $Root 'lua\LessPainfulSchematics\Scripts'
New-Item -ItemType Directory -Force $luaDir | Out-Null
[IO.File]::WriteAllText("$luaDir\data.lua", $lua.ToString(), (New-Object Text.UTF8Encoding($false)))

$replaced = @($craft.Keys | Where-Object { $recipes[$_] }).Count
"lua data:           $($families.Count) families, $luaRecipes gear recipes"
"essence items:      $($essence.Count)"
"salvage recipes:    $($salvage.Count)"
"schematic recipes:  $($craft.Count)  ($replaced replace vanilla rows, $($craft.Count - $replaced) new)"
if ($skipped) { "skipped (item not found): $($skipped -join ', ')" }
