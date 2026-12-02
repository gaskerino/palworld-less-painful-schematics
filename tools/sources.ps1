param(
    [string]$Exports = 'C:\Modding\FModel\Exports\Pal\Content',
    [string]$OutDir = 'C:\Modding\LessPainfulSchematics\analysis'
)
# Finds every exported file (data tables, quest blueprints, ...) that mentions a schematic ID,
# and reports which rarities of each in-system family can actually be obtained.
$skip = 'DT_ItemDataTable|DT_ItemRecipeDataTable|ItemNameText|ItemDescriptionText|DT_ItemIconDataTable'
$refs = @{}
Get-ChildItem $Exports -Recurse -File -Filter *.json | Where-Object { $_.Name -notmatch $skip } | ForEach-Object {
    $src = $_.BaseName -replace '_Common$', ''
    foreach ($m in [regex]::Matches([IO.File]::ReadAllText($_.FullName), '\b(Blueprint_\w+|PalSummon_\w+_Parts\w*)\b')) {
        $id = $m.Groups[1].Value
        if (-not $refs[$id]) { $refs[$id] = New-Object System.Collections.Generic.HashSet[string] }
        [void]$refs[$id].Add($src)
    }
}
$refs.GetEnumerator() | ForEach-Object { [pscustomobject]@{ Id = $_.Key; Sources = ($_.Value -join ' ') } } |
    Sort-Object Id | Export-Csv "$OutDir\schematic_sources.csv" -NoTypeInformation -Encoding UTF8

$s = Import-Csv "$OutDir\schematics.csv"
$rarity = @{}; foreach ($row in $s) { $rarity[$row.Schematic] = $row.SchemRarity }
$rn = @{ '0' = 'C'; '1' = 'U'; '2' = 'R'; '3' = 'E'; '4' = 'L' }
Import-Csv "$OutDir\families.csv" -Delimiter ';' | Where-Object SuggestedTier -ne 'Vanilla' | ForEach-Object {
    $have = ''; $miss = ''; $kinds = @{}
    foreach ($id in ($_.SchematicIds -split ' ')) {
        if ($refs[$id]) { $have += $rn[$rarity[$id]]; foreach ($k in $refs[$id]) { $kinds[$k] = 1 } } else { $miss += $rn[$rarity[$id]] }
    }
    [pscustomobject]@{ Name = $_.Name; Family = $_.Family; Tier = $_.SuggestedTier; Obtainable = $have; Missing = $miss; Sources = (($kinds.Keys | Sort-Object) -join ', ') }
}
