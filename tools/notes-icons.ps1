param(
    [string]$Root    = 'C:\Modding\LessPainfulSchematics',
    [string]$Exports = 'C:\Modding\FModel\Exports\Pal\Content',
    [string]$Sheet   = '',   # optional: also write a preview sheet of all icons to this PNG
    [double]$Scale   = 0.8   # drawing size on the 256px canvas; game item icons leave ~25px of padding
)
# Draws the Research Notes icons into icons\LPS_ResearchNotes_<T<n> or side tier>.png (picked up by build-mod.ps1 as
# custom icons): two paper sheets with ruled lines, the tier's body armor sketched in ink on the front
# sheet, and a tier-coloured bookmark with the tier number. Called by build-mod.ps1.
Add-Type -AssemblyName System.Drawing
$texDir = "$Exports\Others\InventoryItemIcon\Texture"
$outDir = "$Root\icons"
$tiers = @(
    @{ n = 1; name = 'Cloth';         armor = 'ClothArmor';   color = '#B89A6A' },
    @{ n = 2; name = 'Pelt';          armor = 'FurArmor';     color = '#8A5A3C' },
    @{ n = 3; name = 'Metal';         armor = 'CopperArmor';  color = '#C0703A' },
    @{ n = 4; name = 'Refined Metal'; armor = 'IronArmor';    color = '#6F7C88' },
    @{ n = 5; name = 'Pal Metal';     armor = 'StealArmor';   color = '#2E8C8C' },
    @{ n = 6; name = 'Plasteel';      armor = 'PlasticArmor'; color = '#4F7FC4' },
    @{ n = 7; name = 'Hexolite';      armor = 'SFArmor';      color = '#7A4FC4' },
    @{ n = 8; name = 'Ancient';       armor = 'AncientArmor'; color = '#D4A82A' },
    # side tier: no number, a star on the bookmark instead
    @{ n = 9; id = 'Hallowed'; star = $true; name = 'Hallowed'; armor = 'YakushimaArmor001'; color = '#D25FA0' }
)
foreach ($t in $tiers) { if (-not $t.id) { $t.id = "T$($t.n)" } }
$S = 256
function Rect($x, $y, $w, $h) { New-Object Drawing.RectangleF $x, $y, $w, $h }
function Draw-Sheet($g, $angle, $fill, $edge) {
    $st = $g.Save()
    $g.TranslateTransform($S / 2, $S / 2); $g.RotateTransform($angle); $g.TranslateTransform(-$S / 2, -$S / 2)
    $shadow = New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(90, 0, 0, 0))
    $g.FillRectangle($shadow, (Rect 50 34 168 204)); $shadow.Dispose()
    $b = New-Object Drawing.SolidBrush ([Drawing.ColorTranslator]::FromHtml($fill))
    $g.FillRectangle($b, (Rect 44 28 168 204)); $b.Dispose()
    $p = New-Object Drawing.Pen ([Drawing.ColorTranslator]::FromHtml($edge)), 2
    $g.DrawRectangle($p, 44, 28, 168, 204); $p.Dispose()
    $g.Restore($st)
}
New-Item -ItemType Directory -Force $outDir | Out-Null
foreach ($t in $tiers) {
    $bmp = New-Object Drawing.Bitmap $S, $S, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.TextRenderingHint = [Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    # Everything below is drawn in 256px coordinates, scaled down around the centre for padding.
    $g.TranslateTransform($S / 2, $S / 2); $g.ScaleTransform($Scale, $Scale); $g.TranslateTransform(-$S / 2, -$S / 2)
    Draw-Sheet $g -9 '#DCD3BC' '#B8AD92'     # back sheet
    Draw-Sheet $g 4 '#F3EEDF' '#C9BFA4'      # front sheet
    # front sheet content, in its rotated frame
    $st = $g.Save()
    $g.TranslateTransform($S / 2, $S / 2); $g.RotateTransform(4); $g.TranslateTransform(-$S / 2, -$S / 2)
    $line = New-Object Drawing.Pen ([Drawing.Color]::FromArgb(110, 90, 130, 190)), 1.5
    for ($y = 60; $y -le 220; $y += 16) { $g.DrawLine($line, 52, $y, 204, $y) }
    $line.Dispose()
    $margin = New-Object Drawing.Pen ([Drawing.Color]::FromArgb(120, 200, 70, 70)), 1.5
    $g.DrawLine($margin, 70, 30, 70, 230); $margin.Dispose()
    # the tier's armor, recoloured to dark blue ink
    $armor = [Drawing.Image]::FromFile("$texDir\T_itemicon_Armor_$($t.armor).png")
    $cm = New-Object Drawing.Imaging.ColorMatrix
    $cm.Matrix00 = 0.15; $cm.Matrix01 = 0.15; $cm.Matrix02 = 0.15
    $cm.Matrix10 = 0.30; $cm.Matrix11 = 0.30; $cm.Matrix12 = 0.30
    $cm.Matrix20 = 0.05; $cm.Matrix21 = 0.05; $cm.Matrix22 = 0.05
    $cm.Matrix40 = 0.10; $cm.Matrix41 = 0.16; $cm.Matrix42 = 0.32
    $cm.Matrix33 = 0.85
    $ia = New-Object Drawing.Imaging.ImageAttributes
    $ia.SetColorMatrix($cm)
    $g.DrawImage($armor, (New-Object Drawing.Rectangle 66, 52, 148, 148), 0, 0, $armor.Width, $armor.Height, [Drawing.GraphicsUnit]::Pixel, $ia)
    $armor.Dispose(); $ia.Dispose()
    $g.Restore($st)
    # bookmark with the tier number, top right
    $pts = [Drawing.PointF[]]@(
        (New-Object Drawing.PointF 172, 10), (New-Object Drawing.PointF 220, 10),
        (New-Object Drawing.PointF 220, 92), (New-Object Drawing.PointF 196, 76),
        (New-Object Drawing.PointF 172, 92))
    $sh = New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(100, 0, 0, 0))
    $g.TranslateTransform(3, 3); $g.FillPolygon($sh, $pts); $g.TranslateTransform(-3, -3); $sh.Dispose()
    $bb = New-Object Drawing.SolidBrush ([Drawing.ColorTranslator]::FromHtml($t.color)); $g.FillPolygon($bb, $pts); $bb.Dispose()
    $ep = New-Object Drawing.Pen ([Drawing.Color]::FromArgb(160, 0, 0, 0)), 2; $g.DrawPolygon($ep, $pts); $ep.Dispose()
    $font = New-Object Drawing.Font 'Segoe UI', 30, ([Drawing.FontStyle]::Bold), ([Drawing.GraphicsUnit]::Pixel)
    $sf = New-Object Drawing.StringFormat; $sf.Alignment = 'Center'; $sf.LineAlignment = 'Center'
    if ($t.star) {
        # five-pointed star centred where the number would be
        $cx = 196; $cy = 40; $ro = 15; $ri = 6.5
        $star = [Drawing.PointF[]]@(for ($i = 0; $i -lt 10; $i++) {
            $r = if ($i % 2) { $ri } else { $ro }; $a = [Math]::PI * (-0.5 + $i / 5)
            New-Object Drawing.PointF ([float]($cx + $r * [Math]::Cos($a))), ([float]($cy + $r * [Math]::Sin($a)))
        })
        $g.FillPolygon([Drawing.Brushes]::White, $star)
    } else {
        $g.DrawString("$($t.n)", $font, [Drawing.Brushes]::White, (Rect 172 12 48 56), $sf)
    }
    $font.Dispose(); $sf.Dispose()
    $g.Dispose()
    $bmp.Save("$outDir\LPS_ResearchNotes_$($t.id).png", [Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
}
"research notes icons: $($tiers.Count) -> $outDir"

if ($Sheet) {
    $cell = 150
    $sheetBmp = New-Object Drawing.Bitmap ($tiers.Count * $cell), ($cell + 22)
    $g = [Drawing.Graphics]::FromImage($sheetBmp)
    $g.Clear([Drawing.Color]::FromArgb(255, 20, 30, 40))
    $g.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $font = New-Object Drawing.Font 'Segoe UI', 9
    foreach ($t in $tiers) {
        $x = ($t.n - 1) * $cell
        $img = [Drawing.Image]::FromFile("$outDir\LPS_ResearchNotes_$($t.id).png")
        $g.DrawImage($img, $x + 8, 8, $cell - 16, $cell - 16); $img.Dispose()
        $g.DrawString($t.name, $font, [Drawing.Brushes]::White, $x + 6, $cell + 2)
    }
    $g.Dispose(); $sheetBmp.Save($Sheet, [Drawing.Imaging.ImageFormat]::Png); $sheetBmp.Dispose()
}
