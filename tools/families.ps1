param(
    [string]$Exports = 'C:\Modding\FModel\Exports\Pal\Content',
    [string]$OutDir = 'C:\Modding\LessPainfulSchematics\analysis',
    [int[]]$TierBreaks = @(20, 40, 60)   # tech level upper bounds for tiers 1..n-1
)

function Get-Rows($path) {
    $j = Get-Content $path -Raw -Encoding UTF8 | ConvertFrom-Json
    $h = @{}
    foreach ($o in $j) { if ($o.Rows) { foreach ($p in $o.Rows.PSObject.Properties) { $h[$p.Name] = $p.Value } } }
    $h
}

$dt      = "$Exports\Pal\DataTable"
$items   = Get-Rows "$dt\Item\DT_ItemDataTable.json"
$recipes = Get-Rows "$dt\Item\DT_ItemRecipeDataTable.json"
$tech    = Get-Rows "$dt\Technology\DT_TechnologyRecipeUnlock.json"
$names   = Get-Rows "$Exports\L10N\en\Pal\DataTable\Text\DT_ItemNameText_Common.json"

$recipeTech = @{}
foreach ($t in $tech.Keys) { foreach ($r in $tech[$t].UnlockItemRecipes) { $recipeTech[$r] = $t } }
$byProduct = @{}
foreach ($k in $recipes.Keys) { $p = $recipes[$k].Product_Id; if (-not $byProduct[$p]) { $byProduct[$p] = @() }; $byProduct[$p] += $k }

function Get-Name($id) {
    $n = $names["ITEM_NAME_$id"]
    if ($n -and $n.TextData.LocalizedString) { return $n.TextData.LocalizedString }
    $base = $id -replace '_\d+$', ''
    $n = $names["ITEM_NAME_$base"]
    if ($n -and $n.TextData.LocalizedString) { return $n.TextData.LocalizedString }
    return $id
}
# One tier per armor set; a tier starts at the tech level of that set's base armor.
$tiers = @(
    @{ Start = 1;  Name = 'Cloth' }, @{ Start = 12; Name = 'Pelt' },     @{ Start = 23; Name = 'Metal' },
    @{ Start = 37; Name = 'Refined Metal' }, @{ Start = 46; Name = 'Pal Metal' }, @{ Start = 51; Name = 'Plasteel' },
    @{ Start = 59; Name = 'Hexolite' }, @{ Start = 68; Name = 'Ancient' }
)
function Get-Tier($lv) {
    for ($i = $tiers.Count - 1; $i -ge 0; $i--) { if ($lv -ge $tiers[$i].Start) { return "T$($i + 1) $($tiers[$i].Name)" } }
}
# Schematic-only families: Rank -> median tech level of tech-gated families with that Rank.
$rankLevel = @{ 1 = 9; 2 = 24; 3 = 39; 4 = 54; 5 = 64; 10 = 73 }
# Families that need a hand-picked tier (Rank 999 placeholder): match the plain Crossbow.
$manualTier = @{ 'BowGun_Fire' = 'T2 Pelt'; 'BowGun_Poison' = 'T2 Pelt' }
# Side tiers (no number, outside the T1..T8 progression): Terraria collab gear from Yakushima island
# (Hallowed armor, Terra Blade, Excalibur...).
$ownTier = @{ '^Yakushima' = 'Hallowed' }
function Get-OwnTier($f) { foreach ($p in $ownTier.Keys) { if ($f -match $p) { return $ownTier[$p] } }; $null }
# Families the mod leaves untouched: boss summon slabs, Celestial Sigil, Echoing Flute.
$vanilla = '^(PalSummon_.*|WhaleWhistle)$'
$rarityName = @{ 0 = 'Common'; 1 = 'Uncommon'; 2 = 'Rare'; 3 = 'Epic'; 4 = 'Legendary' }

$obtainableIds = $null
if (Test-Path "$OutDir\schematic_sources.csv") {
    $obtainableIds = New-Object System.Collections.Generic.HashSet[string]
    foreach ($row in Import-Csv "$OutDir\schematic_sources.csv") { [void]$obtainableIds.Add($row.Id) }
}

$fam = @{}
foreach ($k in $recipes.Keys) {
    $r = $recipes[$k]
    if ($r.UnlockItemID -eq 'None') { continue }
    $f = if ($k -match '^(.*Default)\d$') { $Matches[1] + '1' } elseif ($k -match '^(.*)_(\d+)$') { $Matches[1] } else { $k }
    if (-not $fam[$f]) { $fam[$f] = @() }
    $fam[$f] += [pscustomobject]@{ Recipe = $k; Product = $r.Product_Id; Schematic = $r.UnlockItemID; Rarity = [int]$items[$r.UnlockItemID].Rarity }
}

$rows = foreach ($f in $fam.Keys) {
    $members = @($fam[$f] | Sort-Object Rarity)
    # Families whose schematics all share one rarity have nothing to tier or cascade: keep vanilla.
    $single = @($members | Select-Object -ExpandProperty Rarity -Unique).Count -eq 1
    # Same when at most one rarity can actually be obtained in game (loot, drops, shops, quests...).
    # Needs analysis\schematic_sources.csv from tools\sources.ps1; skipped if that file is missing.
    $obtainable = @($members | Where-Object { $obtainableIds -eq $null -or $obtainableIds.Contains($_.Schematic) })
    $oneObtainable = -not $single -and @($obtainable | Select-Object -ExpandProperty Rarity -Unique).Count -le 1
    $base = ''
    foreach ($cand in @($f) + @($byProduct[$f])) {
        if ($cand -and $recipes[$cand] -and $recipes[$cand].UnlockItemID -eq 'None') { $base = $cand; break }
    }
    $baseTech = if ($base) { $recipeTech[$base] } else { $null }
    $lv = if ($baseTech) { [int]$tech[$baseTech].LevelCap } else { $null }
    $nameId = if ($base) { $recipes[$base].Product_Id } else { $members[0].Product }
    $item = $items[$nameId]
    $gate = if ($baseTech) { 'Tech' } elseif ($base) { 'Base not in tech tree' } else { 'None (schematic only)' }
    [pscustomobject]@{
        Name           = Get-Name $nameId
        Family         = $f
        Category       = if ($item) { ($item.TypeB -replace '^EPalItemTypeB::', '') } else { '' }
        Gate           = $gate
        BaseRecipe     = $base
        TechLevel      = $lv
        SuggestedTier  = if ($f -match $vanilla -or $single -or $oneObtainable) { 'Vanilla' } elseif (Get-OwnTier $f) { Get-OwnTier $f } elseif ($lv) { Get-Tier $lv } elseif ($item -and $rankLevel[[int]$item.Rank]) { Get-Tier $rankLevel[[int]$item.Rank] } elseif ($manualTier[$f]) { $manualTier[$f] } else { '' }
        TierSource     = if ($f -match $vanilla) { 'Excluded (kept vanilla)' } elseif ($single) { 'Excluded (single rarity)' } elseif ($oneObtainable) { 'Excluded (one obtainable rarity)' } elseif (Get-OwnTier $f) { 'Side tier' } elseif ($lv) { 'Tech level' } elseif ($item -and $rankLevel[[int]$item.Rank]) { 'Rank' } elseif ($manualTier[$f]) { 'Manual' } else { '' }
        Rank           = if ($item) { [int]$item.Rank } else { '' }
        ProductRanks   = ((@($members | ForEach-Object { if ($items[$_.Product]) { [int]$items[$_.Product].Rank } }) | Select-Object -Unique) -join ', ')
        Schematics     = $members.Count
        Rarities       = (($members | ForEach-Object { $rarityName[$_.Rarity] }) -join ', ')
        Obtainable     = if ($obtainableIds) { (($obtainable | ForEach-Object { $rarityName[$_.Rarity] }) -join ', ') } else { '?' }
        SchematicIds   = (($members | ForEach-Object { $_.Schematic }) -join ' ')
    }
}
$rows = $rows | Sort-Object @{e = { if ($_.TechLevel) { 0 } else { 1 } } }, @{e = { [int]$_.TechLevel } }, Category, Name
$rows | Export-Csv "$OutDir\families.csv" -NoTypeInformation -Encoding UTF8 -UseCulture
$rows
