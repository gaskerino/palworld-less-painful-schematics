param(
    [string]$Root    = 'C:\Modding\LessPainfulSchematics',
    [string]$Exports = 'C:\Modding\FModel\Exports\Pal\Content'
)
# Generates the PalSchema data part of the mod from analysis\families.csv:
#   items\research_notes.json     "Research Notes" items: LPS_ResearchNotes_T1..T8 (one per tier) and
#                                 LPS_ResearchNotes_<Name> per side tier (e.g. Hallowed)
#   raw\salvage_recipes.json      1 schematic -> N notes, per in-system schematic
#   raw\schematic_recipes.json    schematic crafting rewritten to cost notes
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
# Side tiers: outside the numbered progression, for a separate set of gear (families.ps1 tags them by name).
$sideTiers    = [ordered]@{ 'Hallowed' = 'the Terraria gear from Yakushima (Hallowed armor, Terra Blade, Excalibur...)' }
$essenceIcon  = '/Game/Others/InventoryItemIcon/Texture/T_itemicon_Material_Blueprint.T_itemicon_Material_Blueprint'
$notesScale   = 0.45   # salvage recipe icon: Research Notes badge size, relative to the crafted item's icon
$notesIconScale = 1.0      # Research Notes icon drawing size on its canvas (< 1 adds padding)
$salvageItemScale = 0.8    # salvage recipe icon: crafted item size on the schematic background (centred)
$notesCorner  = 'TopLeft'   # badge corner: TopLeft, TopRight, BottomLeft, BottomRight (bench count sits bottom right)
# ---------------------------------------------------------------------------------------------

$out = Join-Path $Root 'mod\LessPainfulSchematics'
New-Item -ItemType Directory -Force "$out\items", "$out\raw" | Out-Null

# ---- Research Notes icons: drawn by tools\notes-icons.ps1 into icons\LPS_ResearchNotes_T<n>.png ----
& (Join-Path $PSScriptRoot 'notes-icons.ps1') -Root $Root -Exports $Exports -Scale $notesIconScale

# ---- custom icons: icons\<ItemId>.png (e.g. Blueprint_Sword_5.png, LPS_ResearchNotes_T1.png) ----
# Copied to resources\images\ and set as the item's IconTexture. Schematics without a PNG keep the vanilla
# look (schematic picture + the crafted item's icon on top); the Lua part hides that overlay for these ids.
$modName = 'LessPainfulSchematics'
$customIcons = [ordered]@{}
$imgDir = "$out\resources\images"
if (Test-Path $imgDir) { Get-ChildItem $imgDir -Filter *.png | Remove-Item -Force -Confirm:$false }
foreach ($png in @(Get-ChildItem "$Root\icons" -Filter *.png -ErrorAction SilentlyContinue)) {
    New-Item -ItemType Directory -Force $imgDir | Out-Null
    Copy-Item $png.FullName "$imgDir\$($png.Name)" -Force
    $customIcons[$png.BaseName] = "`$resource/$modName/$($png.BaseName)"
}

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
$notesList = @(for ($t = 1; $t -le $tierNames.Count; $t++) {
    $n = $tierNames[$t - 1]
    @{ Id = "LPS_ResearchNotes_T$t"; Name = $n; Description = "Tier $t ($n) research notes. Salvage $n-tier schematics at the Drafting Table to get them, and spend them there to craft $n-tier schematics." }
}) + @(foreach ($n in $sideTiers.Keys) {
    @{ Id = "LPS_ResearchNotes_$($n -replace '\s', '')"; Name = $n; Description = "$n research notes, for $($sideTiers[$n]). Salvage their schematics at the Drafting Table to get them, and spend them there to craft their schematics." }
})
foreach ($nt in $notesList) {
    $id = $nt.Id
    $essence[$id] = [ordered]@{
        Name          = "$($nt.Name) Research Notes"
        Description   = $nt.Description
        Type          = 'Generic'
        ID            = $id
        IconTexture   = $(if ($customIcons[$id]) { $customIcons[$id] } else { $essenceIcon })
        TypeA         = 'Blueprint'   # the Drafting Table only lists recipes whose product is a Blueprint item
        TypeB         = 'Blueprint'
        Rank          = 1             # Drafting Table TargetRankMax = 1
        Rarity        = 1
        Price         = 0
        MaxStackCount = 9999
        Weight        = 0.0
    }
}
Save-Json $essence "$out\items\research_notes.json"

# Custom icons for existing (vanilla) items: PalSchema edits only the fields given.
$iconEdits = [ordered]@{}
foreach ($id in $customIcons.Keys) {
    if ($essence[$id]) { continue }
    if (-not $items[$id]) { "icon skipped (no such item): $id"; continue }
    $iconEdits[$id] = [ordered]@{ IconTexture = $customIcons[$id] }
}
$iconJson = "$out\items\schematic_icons.json"
if ($iconEdits.Count) { Save-Json $iconEdits $iconJson } elseif (Test-Path $iconJson) { Remove-Item $iconJson -Force -Confirm:$false }

# ---- recipes ----
$families = Import-Csv "$Root\analysis\families.csv" -Delimiter ';' | Where-Object { $_.SuggestedTier -ne 'Vanilla' }
$salvage = [ordered]@{}
$craft   = [ordered]@{}
$skipped = @()
$sortKeys = @()   # Drafting Table order: schematic crafting before salvage, then tier, item name, rarity
$sideNames = @($sideTiers.Keys)
foreach ($f in $families) {
    # "T3 Metal" -> LPS_ResearchNotes_T3; side tier "Hallowed" -> LPS_ResearchNotes_Hallowed
    $ess  = if ($f.SuggestedTier -match '^T(\d+) ') { "LPS_ResearchNotes_T$($Matches[1])" } else { "LPS_ResearchNotes_$($f.SuggestedTier -replace '\s', '')" }
    if (-not $essence[$ess]) { throw "No Research Notes item for tier '$($f.SuggestedTier)' ($($f.Family)): add it to `$sideTiers" }
    $tierOrder = if ($f.SuggestedTier -match '^T(\d+) ') { [int]$Matches[1] } else { 100 + [array]::IndexOf($sideNames, $f.SuggestedTier) }
    foreach ($bp in ($f.SchematicIds -split ' ')) {
        if (-not $items[$bp]) { $skipped += $bp; continue }
        $rarity = [int]$items[$bp].Rarity
        # UnlockItemID = the schematic itself: the game then lists a salvage recipe only while that schematic
        # is held (inventory or base storage), like any schematic recipe.
        $salvage["LPS_Salvage_$bp"] = New-Recipe $ess $salvageYield[$rarity] $salvageWork $bp 1 $bp
        $row = if ($craftRowByProduct[$bp]) { $craftRowByProduct[$bp] } else { $bp }
        $craft[$row] = New-Recipe $bp 1 $craftWork $ess $craftCost[$rarity]
        $sortKeys += [pscustomobject]@{ Id = $row; Tier = $tierOrder; Item = $f.Name; Rarity = $rarity; Kind = 0 }
        $sortKeys += [pscustomobject]@{ Id = "LPS_Salvage_$bp"; Tier = $tierOrder; Item = $f.Name; Rarity = $rarity; Kind = 1 }
    }
}
Save-Json ([ordered]@{ DT_ItemRecipeDataTable_Common = $salvage }) "$out\raw\salvage_recipes.json"
Save-Json ([ordered]@{ DT_ItemRecipeDataTable_Common = $craft })   "$out\raw\schematic_recipes.json"

# ---- salvage recipe icons ----
# A bench row shows its product's icon, which for every salvage recipe is the same Research Notes. So per
# salvage recipe we composite <crafted item icon> + <notes icon at $notesScale, in $notesCorner> into a PNG in the
# Lua part (lua\...\icons\salvage\). The Lua part loads it at runtime (ImportFileAsTexture2D) and puts it on
# the row's icon image: no extra items. Identical images (same crafted icon + same notes icon) are shared.
Add-Type -AssemblyName System.Drawing
$texDir = "$Exports\Others\InventoryItemIcon\Texture"
$allItems = Get-Rows "$Exports\Pal\DataTable\Item\DT_ItemDataTable_Common.json"
foreach ($k in $items.Keys) { $allItems[$k] = $items[$k] }
$iconRows = Get-Rows "$Exports\Pal\DataTable\Item\DT_ItemIconDataTable.json"
function Get-IconPng($itemId) {
    $iconName = $allItems[$itemId].IconName
    if (-not $iconName -or -not $iconRows[$iconName]) { return $null }
    $tex = ($iconRows[$iconName].Icon.AssetPathName -split '\.')[-1]
    $png = "$texDir\$tex.png"
    if (Test-Path $png) { $png } else { $null }
}
# Layers: schematic background (full size) -> crafted item -> Research Notes badge in $notesCorner.
function New-Composite($bgPng, $basePng, $badgePng, $outPng) {
    $bg    = [Drawing.Image]::FromFile($bgPng)
    $base  = [Drawing.Image]::FromFile($basePng)
    $badge = [Drawing.Image]::FromFile($badgePng)
    try {
        $bmp = New-Object Drawing.Bitmap $base.Width, $base.Height, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $g = [Drawing.Graphics]::FromImage($bmp)
        $g.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $g.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::HighQuality
        $g.PixelOffsetMode = [Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $g.DrawImage($bg, 0, 0, $base.Width, $base.Height)
        $iw = [int][Math]::Round($base.Width * $salvageItemScale); $ih = [int][Math]::Round($base.Height * $salvageItemScale)
        $g.DrawImage($base, [int](($base.Width - $iw) / 2), [int](($base.Height - $ih) / 2), $iw, $ih)
        $s = [int][Math]::Round($base.Width * $notesScale)
        $x = if ($notesCorner -like '*Left')  { 0 } else { $base.Width - $s }
        $y = if ($notesCorner -like 'Top*')   { 0 } else { $base.Height - $s }
        if ($badgePng -eq $bgPng) {
            # Fallback badge = the schematic picture itself: dark backing so it stands out from the background.
            $brush = New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(230, 8, 20, 30))
            $g.FillRectangle($brush, $x, $y, $s, $s)
            $brush.Dispose()
        }
        if ($badgePng -eq $bgPng) { $g.DrawImage($badge, $x, $y, $s, $s) }
        else {
            # Our notes icons carry padding: draw them larger so the drawing itself fills the badge corner.
            $s2 = [int][Math]::Round($s / $notesIconScale); $off = [int](($s2 - $s) / 2)
            $g.DrawImage($badge, $x - $off, $y - $off, $s2, $s2)
        }
        $g.Dispose()
        $bmp.Save($outPng, [Drawing.Imaging.ImageFormat]::Png)
        $bmp.Dispose()
    } finally { $bg.Dispose(); $base.Dispose(); $badge.Dispose() }
}
$schematicProduct = @{}
foreach ($k in $recipes.Keys) {
    $u = $recipes[$k].UnlockItemID
    if ($u -and $u -ne 'None' -and -not $schematicProduct[$u]) { $schematicProduct[$u] = $recipes[$k].Product_Id }
}
$essencePng = "$texDir\$(($essenceIcon -split '\.')[-1]).png"
$salvageImgDir = Join-Path $Root 'lua\LessPainfulSchematics\icons\salvage'
if (Test-Path $salvageImgDir) { Get-ChildItem $salvageImgDir -Filter *.png | Remove-Item -Force -Confirm:$false }
New-Item -ItemType Directory -Force $salvageImgDir | Out-Null
$salvageIconOf = [ordered]@{}   # salvage recipe id -> @(png file name, notes item id)
$madeImages = @{}
$noIcon = @()
foreach ($rid in $salvage.Keys) {
    $bp    = $rid.Substring('LPS_Salvage_'.Length)
    $notes = $salvage[$rid].Product_Id
    $basePng = if ($schematicProduct[$bp]) { Get-IconPng $schematicProduct[$bp] } else { $null }
    if (-not $basePng) { $noIcon += $bp; continue }
    $badgePng = if ($customIcons[$notes]) { "$Root\icons\$notes.png" } else { $essencePng }
    # Name: crafted icon texture + notes tier (the badge only differs per tier when tiers have custom icons).
    $file = "$([IO.Path]::GetFileNameWithoutExtension($basePng))_$($notes -replace '^LPS_ResearchNotes_','').png"
    if (-not $madeImages[$file]) { New-Composite $essencePng $basePng $badgePng "$salvageImgDir\$file"; $madeImages[$file] = $true }
    # Rarity of the crafted item: the bench row is coloured with it instead of the notes' rarity.
    $salvageIconOf[$rid] = @($file, $notes, [int]$allItems[$schematicProduct[$bp]].Rarity)
}
"salvage icons:      $($madeImages.Count) images for $($salvageIconOf.Count) salvage recipes"
if ($noIcon) { "salvage icon missing (row keeps the notes icon): $($noIcon -join ', ')" }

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

# Items with their own icon (the Lua part hides the crafted-item overlay for these).
$iconLua = New-Object Text.StringBuilder
[void]$iconLua.AppendLine('-- Generated by tools\build-mod.ps1 - do not edit.')
[void]$iconLua.AppendLine('-- Items with a custom icon (icons\<id>.png): the schematic overlay is hidden for these.')
[void]$iconLua.AppendLine('return {')
foreach ($id in $customIcons.Keys) { if ($essence[$id] -or $iconEdits[$id]) { [void]$iconLua.AppendLine("  [`"$id`"] = true,") } }
[void]$iconLua.AppendLine('}')
[IO.File]::WriteAllText("$luaDir\icons.lua", $iconLua.ToString(), (New-Object Text.UTF8Encoding($false)))

# Salvage recipe -> { icon item, notes item } for the bench row hook.
$salvageLua = New-Object Text.StringBuilder
[void]$salvageLua.AppendLine('-- Generated by tools\build-mod.ps1 - do not edit.')
[void]$salvageLua.AppendLine('-- salvage recipe id -> { PNG in icons/salvage/ shown in the bench row, Research Notes item it produces,')
[void]$salvageLua.AppendLine('--                       rarity of the crafted item (bench row colour, 0 Common .. 4 Legendary) }')
[void]$salvageLua.AppendLine('return {')
foreach ($rid in $salvageIconOf.Keys) { $s = $salvageIconOf[$rid]; [void]$salvageLua.AppendLine("  [`"$rid`"] = { `"$($s[0])`", `"$($s[1])`", $($s[2]) },") }
[void]$salvageLua.AppendLine('}')
[IO.File]::WriteAllText("$luaDir\salvage_icons.lua", $salvageLua.ToString(), (New-Object Text.UTF8Encoding($false)))

# Drafting Table sort order: recipe id -> position (all crafting, then all salvage; each by tier, item name, rarity).
$sortLua = New-Object Text.StringBuilder
[void]$sortLua.AppendLine('-- Generated by tools\build-mod.ps1 - do not edit.')
[void]$sortLua.AppendLine('-- recipe id -> position in the Drafting Table list (crafting, then salvage; each by tier, item name, rarity)')
[void]$sortLua.AppendLine('return {')
$pos = 0
foreach ($k in ($sortKeys | Sort-Object Kind, Tier, Item, Rarity)) { $pos++; [void]$sortLua.AppendLine("  [`"$($k.Id)`"] = $pos,") }
[void]$sortLua.AppendLine('}')
[IO.File]::WriteAllText("$luaDir\sort.lua", $sortLua.ToString(), (New-Object Text.UTF8Encoding($false)))

$replaced = @($craft.Keys | Where-Object { $recipes[$_] }).Count
"lua data:           $($families.Count) families, $luaRecipes gear recipes"
"research notes:     $($essence.Count)"
"custom icons:       $($customIcons.Count)"
"salvage recipes:    $($salvage.Count)"
"schematic recipes:  $($craft.Count)  ($replaced replace vanilla rows, $($craft.Count - $replaced) new)"
if ($skipped) { "skipped (item not found): $($skipped -join ', ')" }
