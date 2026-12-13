$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$Proto = Resolve-Path (Join-Path $PSScriptRoot "..")
$DirMaps = Join-Path $Proto "assets\maps"
$DirTex  = Join-Path $Proto "assets\textures"
$DirSprites = Join-Path $Proto "assets\sprites"
$ArtifactDir = "C:\Users\user\.gemini\antigravity\brain\b14b9da0-2744-41a8-9f28-31472d0d14a8"

foreach ($d in @($DirMaps, $DirTex)) {
    if (-not (Test-Path $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
}

# 1. Convert & Resize Atlas Maps (960x640)
function Save-ResizedJpg($FilterPattern, $OutPath, [int]$OutW = 960, [int]$OutH = 640) {
    $f = Get-ChildItem $ArtifactDir -Filter $FilterPattern -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $f) { Write-Warning "Missing map file: $FilterPattern"; return }
    $src = [System.Drawing.Bitmap]::FromFile($f.FullName)
    $dst = New-Object System.Drawing.Bitmap($OutW, $OutH, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($dst)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.DrawImage($src, 0, 0, $OutW, $OutH)
    $g.Dispose()
    $src.Dispose()
    $dst.Save($OutPath, [System.Drawing.Imaging.ImageFormat]::Png)
    $dst.Dispose()
}

Save-ResizedJpg "brinewick_coast_map_*.jpg" (Join-Path $DirMaps "brinewick_restored.png")
Save-ResizedJpg "blank_parchment_bay_map_*.jpg" (Join-Path $DirMaps "brinewick_blank.png")
Write-Host "Prepared Atlas map PNGs."

# 2. Remove Enclosed Pure-White Pocket(s) in kaia.png (area >= 120px)
$kaiaPath = Join-Path $DirSprites "kaia.png"
if (Test-Path $kaiaPath) {
    $raw = [System.Drawing.Bitmap]::FromFile($kaiaPath)
    $bmp = New-Object System.Drawing.Bitmap($raw.Width, $raw.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.DrawImage($raw, 0, 0, $raw.Width, $raw.Height)
    $g.Dispose(); $raw.Dispose()

    $w = $bmp.Width; $h = $bmp.Height
    $rect = New-Object System.Drawing.Rectangle(0, 0, $w, $h)
    $data = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadWrite, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $bytes = $w * $h * 4
    $buf = New-Object byte[] $bytes
    [System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $buf, 0, $bytes)

    $visited = New-Object bool[] ($w * $h)
    $q = New-Object System.Collections.Generic.Queue[int]
    $removed = 0

    for ($start = 0; $start -lt ($w * $h); $start++) {
        if ($visited[$start]) { continue }
        $sp = $start * 4
        if ($buf[$sp + 3] -lt 200) { $visited[$start] = $true; continue }
        $sb = $buf[$sp]; $sg = $buf[$sp + 1]; $sr = $buf[$sp + 2]
        $smin = [Math]::Min($sr, [Math]::Min($sg, $sb))
        $smax = [Math]::Max($sr, [Math]::Max($sg, $sb))
        if ($smin -lt 235 -or ($smax - $smin) -gt 16) { $visited[$start] = $true; continue }

        $comp = New-Object System.Collections.Generic.List[int]
        $visited[$start] = $true
        $q.Enqueue($start)
        while ($q.Count -gt 0) {
            $idx = $q.Dequeue()
            $comp.Add($idx)
            $x = $idx % $w
            $y = [int](($idx - $x) / $w)
            foreach ($nb in @(($idx - 1), ($idx + 1), ($idx - $w), ($idx + $w))) {
                if ($nb -lt 0 -or $nb -ge ($w * $h) -or $visited[$nb]) { continue }
                $nx = $nb % $w
                if ([Math]::Abs($nx - $x) -gt 1) { continue }
                $p = $nb * 4
                if ($buf[$p + 3] -lt 200) { continue }
                $b = $buf[$p]; $gr = $buf[$p + 1]; $r = $buf[$p + 2]
                $mn = [Math]::Min($r, [Math]::Min($gr, $b))
                $mx = [Math]::Max($r, [Math]::Max($gr, $b))
                if ($mn -ge 235 -and ($mx - $mn) -le 16) {
                    $visited[$nb] = $true
                    $q.Enqueue($nb)
                }
            }
        }
        if ($comp.Count -ge 120) {
            foreach ($ci in $comp) { $buf[$ci * 4 + 3] = 0 }
            $removed += $comp.Count
        }
    }
    [System.Runtime.InteropServices.Marshal]::Copy($buf, 0, $data.Scan0, $bytes)
    $bmp.UnlockBits($data)
    $bmp.Save($kaiaPath, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    Write-Host "Cleaned enclosed white pockets in kaia.png ($removed pixels)."
}

# 3. Seamless 512x512 Painterly Storybook Tile Textures
function Fill-TiledEllipse($g, $brush, [float]$x, [float]$y, [float]$rw, [float]$rh, [int]$sz = 512) {
    foreach ($ox in @(-$sz, 0, $sz)) {
        foreach ($oy in @(-$sz, 0, $sz)) {
            $g.FillEllipse($brush, $x + $ox, $y + $oy, $rw, $rh)
        }
    }
}

function Draw-TiledLine($g, $pen, [float]$x1, [float]$y1, [float]$x2, [float]$y2, [int]$sz = 512) {
    foreach ($ox in @(-$sz, 0, $sz)) {
        foreach ($oy in @(-$sz, 0, $sz)) {
            $g.DrawLine($pen, $x1 + $ox, $y1 + $oy, $x2 + $ox, $y2 + $oy)
        }
    }
}

function New-TileBitmap([System.Drawing.Color]$bg) {
    $b = New-Object System.Drawing.Bitmap(512, 512, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($b)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.Clear($bg)
    return @{ bmp = $b; g = $g }
}

$rng = New-Object System.Random(101)

# tex_grass.png (neutral-bright painterly watercolor dabs & grass blades so shader albedo tint shines)
$t = New-TileBitmap ([System.Drawing.Color]::FromArgb(255, 224, 232, 212))
for ($i = 0; $i -lt 160; $i++) {
    $x = [float]($rng.NextDouble() * 512)
    $y = [float]($rng.NextDouble() * 512)
    $rw = [float](36 + $rng.NextDouble() * 74)
    $rh = [float](24 + $rng.NextDouble() * 52)
    $v = 200 + $rng.Next(45)
    $br = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(48, $v - 14, $v, $v - 22))
    Fill-TiledEllipse $t.g $br $x $y $rw $rh
    $br.Dispose()
}
$penBlade = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(72, 130, 155, 110), 2.0)
for ($i = 0; $i -lt 110; $i++) {
    $x = [float]($rng.NextDouble() * 512)
    $y = [float]($rng.NextDouble() * 512)
    Draw-TiledLine $t.g $penBlade $x $y ($x + [float]($rng.Next(-6, 7))) ($y - [float](8 + $rng.Next(10)))
}
$penBlade.Dispose(); $t.g.Dispose()
$t.bmp.Save((Join-Path $DirTex "tex_grass.png"), [System.Drawing.Imaging.ImageFormat]::Png); $t.bmp.Dispose()

# tex_cobble.png (rounded hand-inked cobblestones on soft mortar)
$t = New-TileBitmap ([System.Drawing.Color]::FromArgb(255, 188, 178, 160))
$penSepia = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(115, 108, 92, 74), 2.4)
$rows = 8; $cols = 8; $cw = 512.0 / $cols; $ch = 512.0 / $rows
for ($r = 0; $r -lt $rows; $r++) {
    $shift = if ($r % 2 -eq 1) { $cw * 0.5 } else { 0.0 }
    for ($c = 0; $c -lt $cols; $c++) {
        $x = [float](($c * $cw + $shift + $rng.Next(-4, 5)) % 512)
        $y = [float]($r * $ch + $rng.Next(-3, 4))
        $sw = [float]($cw - 9 + $rng.Next(-3, 4))
        $sh = [float]($ch - 9 + $rng.Next(-3, 4))
        $shade = 212 + $rng.Next(-16, 20)
        $br = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(220, $shade, $shade - 6, $shade - 15))
        Fill-TiledEllipse $t.g $br $x $y $sw $sh
        foreach ($ox in @(-512, 0, 512)) {
            foreach ($oy in @(-512, 0, 512)) {
                $t.g.DrawEllipse($penSepia, $x + $ox, $y + $oy, $sw, $sh)
            }
        }
        $br.Dispose()
    }
}
$penSepia.Dispose(); $t.g.Dispose()
$t.bmp.Save((Join-Path $DirTex "tex_cobble.png"), [System.Drawing.Imaging.ImageFormat]::Png); $t.bmp.Dispose()

# tex_stone.png (layered painterly coastal rock & subtle fissures)
$t = New-TileBitmap ([System.Drawing.Color]::FromArgb(255, 212, 206, 196))
for ($i = 0; $i -lt 140; $i++) {
    $x = [float]($rng.NextDouble() * 512); $y = [float]($rng.NextDouble() * 512)
    $rw = [float](45 + $rng.NextDouble() * 90); $rh = [float](20 + $rng.NextDouble() * 44)
    $v = 182 + $rng.Next(48)
    $br = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(62, $v, $v - 4, $v - 10))
    Fill-TiledEllipse $t.g $br $x $y $rw $rh
    $br.Dispose()
}
$penCrack = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(65, 110, 96, 82), 2.0)
for ($i = 0; $i -lt 45; $i++) {
    $x = [float]($rng.NextDouble() * 512); $y = [float]($rng.NextDouble() * 512)
    Draw-TiledLine $t.g $penCrack $x $y ($x + [float]$rng.Next(24, 68)) ($y + [float]$rng.Next(-8, 9))
}
$penCrack.Dispose(); $t.g.Dispose()
$t.bmp.Save((Join-Path $DirTex "tex_stone.png"), [System.Drawing.Imaging.ImageFormat]::Png); $t.bmp.Dispose()

# tex_timber.png (weathered coastal planks with grain & plank seams)
$t = New-TileBitmap ([System.Drawing.Color]::FromArgb(255, 214, 196, 172))
$plankH = 64
$penSeam = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(145, 96, 70, 46), 3.0)
$penGrain = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(50, 120, 88, 58), 1.6)
for ($p = 0; $p -lt 8; $p++) {
    $v = 198 + $rng.Next(-14, 18)
    $br = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, $v, $v - 16, $v - 34))
    $t.g.FillRectangle($br, 0, $p * $plankH, 512, $plankH)
    $br.Dispose()
    $t.g.DrawLine($penSeam, 0, $p * $plankH, 512, $p * $plankH)
    $jointX = ($p * 173 + 90) % 512
    $t.g.DrawLine($penSeam, $jointX, $p * $plankH, $jointX, ($p + 1) * $plankH)
    for ($gr = 0; $gr -lt 6; $gr++) {
        $gy = [float]($p * $plankH + 8 + $gr * 9)
        Draw-TiledLine $t.g $penGrain ([float]$rng.Next(0, 512)) $gy ([float]($rng.Next(0, 512) + 80)) ($gy + [float]$rng.Next(-2, 3))
    }
}
$penSeam.Dispose(); $penGrain.Dispose(); $t.g.Dispose()
$t.bmp.Save((Join-Path $DirTex "tex_timber.png"), [System.Drawing.Imaging.ImageFormat]::Png); $t.bmp.Dispose()

# tex_shingles.png (scalloped cottage roof tiles)
$t = New-TileBitmap ([System.Drawing.Color]::FromArgb(255, 226, 210, 196))
$penTile = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(110, 118, 72, 54), 2.5)
for ($r = 0; $r -lt 8; $r++) {
    $shift = if ($r % 2 -eq 1) { 32 } else { 0 }
    for ($c = 0; $c -lt 8; $c++) {
        $x = [float](($c * 64 + $shift) % 512)
        $y = [float]($r * 64)
        $v = 210 + $rng.Next(-16, 18)
        $br = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(160, $v, $v - 18, $v - 28))
        Fill-TiledEllipse $t.g $br $x $y 62 60
        foreach ($ox in @(-512, 0, 512)) {
            foreach ($oy in @(-512, 0, 512)) {
                $t.g.DrawArc($penTile, $x + $ox, $y + $oy, 62, 60, 0, 180)
            }
        }
        $br.Dispose()
    }
}
$penTile.Dispose(); $t.g.Dispose()
$t.bmp.Save((Join-Path $DirTex "tex_shingles.png"), [System.Drawing.Imaging.ImageFormat]::Png); $t.bmp.Dispose()

Write-Host "Generated 5 seamless painterly 512x512 textures."
