param([string]$Dt = 'C:\Modding\FModel\Exports\Pal\Content\Pal\DataTable', [string]$Out)

function Get-Rows($path) {
    $j = Get-Content $path -Raw -Encoding UTF8 | ConvertFrom-Json
    $h = @{}
    foreach ($o in $j) { if ($o.Rows) { foreach ($p in $o.Rows.PSObject.Properties) { $h[$p.Name] = $p.Value } } }
    $h
}

$items   = Get-Rows "$Dt\Item\DT_ItemDataTable.json"
$recipes = Get-Rows "$Dt\Item\DT_ItemRecipeDataTable.json"
$tech    = Get-Rows "$Dt\Technology\DT_TechnologyRecipeUnlock.json"
$names   = Get-Rows "$Dt\Text\DT_ItemNameText.json"

# recipe -> tech
$recipeTech = @{}
foreach ($t in $tech.Keys) { foreach ($r in $tech[$t].UnlockItemRecipes) { $recipeTech[$r] = $t } }

function Get-Name($id) {
    $n = $names["ITEM_NAME_$id"]
    if ($n -and $n.TextData) { return $n.TextData.LocalizedString }
    return ''
}

# product -> recipes
$byProduct = @{}
foreach ($k in $recipes.Keys) { $p = $recipes[$k].Product_Id; if (-not $byProduct[$p]) { $byProduct[$p] = @() }; $byProduct[$p] += $k }

$rows = foreach ($k in $recipes.Keys) {
    $r = $recipes[$k]
    if ($r.UnlockItemID -eq 'None') { continue }
    $bp = $r.UnlockItemID
    $fam = if ($k -match '^(.*Default)\d$') { $Matches[1] + '1' } elseif ($k -match '^(.*)_(\d+)$') { $Matches[1] } else { $k }
    # base recipe: a tech-unlocked recipe for the family's base product
    $base = ''
    foreach ($cand in @($fam) + @($byProduct[$fam])) {
        if ($cand -and $recipes[$cand] -and $recipes[$cand].UnlockItemID -eq 'None') { $base = $cand; break }
    }
    $craft = $recipes[$bp]
    [pscustomobject]@{
        Family        = $fam
        Recipe        = $k
        Product       = $r.Product_Id
        Name          = Get-Name $r.Product_Id
        Schematic     = $bp
        UnlockType    = if ($items[$bp]) { $items[$bp].TypeB -replace '^EPalItemTypeB::', '' } else { '?' }
        SchemRarity   = if ($items[$bp]) { $items[$bp].Rarity } else { '?' }
        ProductRarity = if ($items[$r.Product_Id]) { $items[$r.Product_Id].Rarity } else { '?' }
        Rank          = if ($items[$r.Product_Id]) { $items[$r.Product_Id].Rank } else { '?' }
        BaseRecipe    = $base
        BaseTech      = if ($base) { $recipeTech[$base] } else { '' }
        BaseTechLevel = if ($base -and $recipeTech[$base]) { $tech[$recipeTech[$base]].LevelCap } else { '' }
        DenyChain     = ($r.DenyRecipeChain -join ' ')
        CraftCost     = if ($craft) { (1..5 | ForEach-Object { $m = $craft."Material$($_)_Id"; if ($m -ne 'None') { "$($craft."Material$($_)_Count")x $m" } }) -join ', ' } else { '' }
    }
}
$rows = $rows | Sort-Object Family, Recipe
$rows | Export-Csv $Out -NoTypeInformation -Encoding UTF8

"schematic recipes: $($rows.Count)"
"families: $(($rows | Select-Object -Unique Family).Count)"
"with base recipe: $(($rows | Where-Object BaseRecipe | Select-Object -Unique Family).Count)"
"base recipe tech-unlocked: $(($rows | Where-Object BaseTech | Select-Object -Unique Family).Count)"
"no base recipe (families):"
($rows | Where-Object { -not $_.BaseRecipe } | Select-Object -ExpandProperty Family -Unique) -join ', '
"base exists but not in tech tree:"
($rows | Where-Object { $_.BaseRecipe -and -not $_.BaseTech } | Select-Object -ExpandProperty BaseRecipe -Unique) -join ', '
"schematic rarity distribution:"
$rows | Group-Object SchemRarity | Sort-Object Name | ForEach-Object { "  rarity $($_.Name): $($_.Count)" }
"family sizes:"
$rows | Group-Object Family | Group-Object Count | Sort-Object Name | ForEach-Object { "  $($_.Name) schematics: $($_.Count) families" }
"craft-cost patterns:"
$rows | Group-Object { $_.CraftCost -replace 'Blueprint_\S+', 'BP' } | Sort-Object Count -Descending | Select-Object -First 8 | ForEach-Object { "  [$($_.Count)] $($_.Name)" }
