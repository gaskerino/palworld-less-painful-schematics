param(
    [string]$Root      = 'C:\Modding\SchematicRework',
    [string]$Target    = 'Z:\Mods\NativeMods\UE4SS\Mods\PalSchema\mods\SchematicRework',
    [string]$LuaTarget = 'Z:\Mods\NativeMods\UE4SS\Mods\SchematicRework',
    [switch]$Uninstall
)
# Installs both parts of the mod:
#   data part  (PalSchema JSON)  mod\SchematicRework -> $Target
#   logic part (UE4SS Lua)       lua\SchematicRework -> $LuaTarget (enabled via enabled.txt)
# -Uninstall removes both.
# Z: is a network share: deleting a folder and recreating it right away fails there, so files are
# overwritten in place and only files that no longer exist in the source are removed.
if ($Uninstall) {
    foreach ($t in $Target, $LuaTarget) { if (Test-Path $t) { Remove-Item $t -Recurse -Force -Confirm:$false; "removed $t" } }
    return
}
function Sync-Folder($src, $dst) {
    $srcFiles = @{}
    foreach ($f in Get-ChildItem $src -Recurse -File) {
        $rel = $f.FullName.Substring($src.Length).TrimStart('\')
        $srcFiles[$rel] = $true
        $to = Join-Path $dst $rel
        New-Item -ItemType Directory -Force (Split-Path $to) | Out-Null
        Copy-Item $f.FullName $to -Force
        "installed $to"
    }
    if (Test-Path $dst) {
        foreach ($f in Get-ChildItem $dst -Recurse -File) {
            $rel = $f.FullName.Substring($dst.Length).TrimStart('\')
            if (-not $srcFiles[$rel] -and $rel -ne 'enabled.txt') { Remove-Item $f.FullName -Force -Confirm:$false; "removed $($f.FullName)" }
        }
    }
}
Sync-Folder "$Root\mod\SchematicRework" $Target
Sync-Folder "$Root\lua\SchematicRework" $LuaTarget
if (-not (Test-Path "$LuaTarget\enabled.txt")) { New-Item -ItemType File "$LuaTarget\enabled.txt" | Out-Null }
"installed $LuaTarget\enabled.txt"
