param([string]$Exports = 'C:\Modding\FModel\Exports\Pal\Content')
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
foreach ($t in $tech.Keys) {
    foreach ($r in $tech[$t].UnlockItemRecipes) {
        $p = if ($recipes[$r]) { $recipes[$r].Product_Id } else { $r }
        $it = $items[$p]
        if (-not $it -or $it.TypeB -notmatch 'ArmorBody|ArmorHead|Shield|Glider') { continue }
        $n = $names["ITEM_NAME_$p"]
        [pscustomobject]@{
            Level = [int]$tech[$t].LevelCap; Tech = $t; Item = $p
            Name = if ($n) { $n.TextData.LocalizedString } else { $p }
            Type = $it.TypeB -replace '^EPalItemTypeB::', ''; Rank = $it.Rank
            Boss = [bool]$tech[$t].IsBossTechnology
        }
    }
}
