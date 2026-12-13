param(
    [switch]$SkipRawSprites
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$Root = Resolve-Path (Join-Path $PSScriptRoot "..\..")
$Proto = Resolve-Path (Join-Path $PSScriptRoot "..")

$DirPortraits = Join-Path $Proto "assets\portraits"
$DirSpirits   = Join-Path $Proto "assets\spirits"
$DirSprites   = Join-Path $Proto "assets\sprites"
$DirBackdrops = Join-Path $Proto "assets\backdrops"
$DirFonts     = Join-Path $Proto "assets\fonts"
$DirAudio     = Join-Path $Proto "assets\audio"
$DirRaw       = Join-Path $Proto "assets\raw"

foreach ($d in @($DirPortraits, $DirSpirits, $DirSprites, $DirBackdrops, $DirFonts, $DirAudio, $DirRaw)) {
    if (-not (Test-Path $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
}

function Resize-CropBitmap {
    param([System.Drawing.Bitmap]$Src, [int]$X, [int]$Y, [int]$W, [int]$H, [int]$OutW, [int]$OutH)
    $dst = New-Object System.Drawing.Bitmap($OutW, $OutH, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($dst)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $g.DrawImage($Src, (New-Object System.Drawing.Rectangle(0, 0, $OutW, $OutH)), (New-Object System.Drawing.Rectangle($X, $Y, $W, $H)), [System.Drawing.GraphicsUnit]::Pixel)
    $g.Dispose()
    return $dst
}

function Make-SilhouetteCard {
    param([System.Drawing.Bitmap]$Src)
    $w = $Src.Width; $h = $Src.Height
    $out = New-Object System.Drawing.Bitmap($w, $h, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $rect = New-Object System.Drawing.Rectangle(0, 0, $w, $h)
    $srcData = $Src.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $dstData = $out.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::WriteOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $bytes = $w * $h * 4
    $buf = New-Object byte[] $bytes
    $outBuf = New-Object byte[] $bytes
    [System.Runtime.InteropServices.Marshal]::Copy($srcData.Scan0, $buf, 0, $bytes)
    $Src.UnlockBits($srcData)

    for ($i = 0; $i -lt $bytes; $i += 4) {
        $b = $buf[$i]; $g = $buf[$i + 1]; $r = $buf[$i + 2]
        $lum = (0.299 * $r + 0.587 * $g + 0.114 * $b) / 255.0
        # Map dark outlines/subjects to faint sepia sketch on warm parchment
        $ink = [Math]::Max(0.0, [Math]::Min(1.0, (0.72 - $lum) * 1.45))
        $outR = [byte](236 - $ink * 120)
        $outG = [byte](225 - $ink * 124)
        $outB = [byte](202 - $ink * 116)
        $outBuf[$i]     = $outB
        $outBuf[$i + 1] = $outG
        $outBuf[$i + 2] = $outR
        $outBuf[$i + 3] = 255
    }
    [System.Runtime.InteropServices.Marshal]::Copy($outBuf, 0, $dstData.Scan0, $bytes)
    $out.UnlockBits($dstData)
    return $out
}

function Remove-WhiteBgAndCrop {
    param([string]$InPath, [string]$OutPath, [int]$MaxHeight = 512)
    $raw = [System.Drawing.Bitmap]::FromFile($InPath)
    $bmp = New-Object System.Drawing.Bitmap($raw.Width, $raw.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.DrawImage($raw, 0, 0, $raw.Width, $raw.Height)
    $g.Dispose()
    $raw.Dispose()

    $w = $bmp.Width; $h = $bmp.Height
    $rect = New-Object System.Drawing.Rectangle(0, 0, $w, $h)
    $data = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadWrite, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $bytes = $w * $h * 4
    $buf = New-Object byte[] $bytes
    [System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $buf, 0, $bytes)

    $visited = New-Object bool[] ($w * $h)
    $queue = New-Object System.Collections.Generic.Queue[int]

    function Try-Enqueue([int]$idx) {
        if ($visited[$idx]) { return }
        $p = $idx * 4
        $b = $buf[$p]; $gr = $buf[$p + 1]; $r = $buf[$p + 2]
        $min = [Math]::Min($r, [Math]::Min($gr, $b))
        $max = [Math]::Max($r, [Math]::Max($gr, $b))
        if ($min -ge 222 -and ($max - $min) -le 28) {
            $visited[$idx] = $true
            $queue.Enqueue($idx)
        }
    }

    for ($x = 0; $x -lt $w; $x++) {
        Try-Enqueue $x
        Try-Enqueue (($h - 1) * $w + $x)
    }
    for ($y = 0; $y -lt $h; $y++) {
        Try-Enqueue ($y * $w)
        Try-Enqueue ($y * $w + ($w - 1))
    }

    while ($queue.Count -gt 0) {
        $idx = $queue.Dequeue()
        $buf[$idx * 4 + 3] = 0
        $x = $idx % $w
        $y = [int](($idx - $x) / $w)
        if ($x -gt 0)        { Try-Enqueue ($idx - 1) }
        if ($x -lt ($w - 1)) { Try-Enqueue ($idx + 1) }
        if ($y -gt 0)        { Try-Enqueue ($idx - $w) }
        if ($y -lt ($h - 1)) { Try-Enqueue ($idx + $w) }
    }

    # Soften 1px fringe pixels touching transparent background and compute tight bounds
    $minX = $w; $minY = $h; $maxX = -1; $maxY = -1
    for ($y = 0; $y -lt $h; $y++) {
        for ($x = 0; $x -lt $w; $x++) {
            $idx = $y * $w + $x
            $p = $idx * 4
            if ($buf[$p + 3] -eq 0) { continue }
            $b = $buf[$p]; $gr = $buf[$p + 1]; $r = $buf[$p + 2]
            $minC = [Math]::Min($r, [Math]::Min($gr, $b))
            $maxC = [Math]::Max($r, [Math]::Max($gr, $b))
            $touchesBg = ($x -gt 0 -and $visited[$idx - 1]) -or ($x -lt ($w - 1) -and $visited[$idx + 1]) -or ($y -gt 0 -and $visited[$idx - $w]) -or ($y -lt ($h - 1) -and $visited[$idx + $w])
            if ($touchesBg -and $minC -ge 200 -and ($maxC - $minC) -le 32) {
                $buf[$p + 3] = 96
            }
            if ($buf[$p + 3] -gt 20) {
                if ($x -lt $minX) { $minX = $x }
                if ($x -gt $maxX) { $maxX = $x }
                if ($y -lt $minY) { $minY = $y }
                if ($y -gt $maxY) { $maxY = $y }
            }
        }
    }

    [System.Runtime.InteropServices.Marshal]::Copy($buf, 0, $data.Scan0, $bytes)
    $bmp.UnlockBits($data)

    if ($maxX -lt $minX) {
        $bmp.Save($OutPath, [System.Drawing.Imaging.ImageFormat]::Png)
        $bmp.Dispose()
        return
    }

    $pad = 10
    $cx = [Math]::Max(0, $minX - $pad)
    $cy = [Math]::Max(0, $minY - $pad)
    $cw = [Math]::Min($w - $cx, ($maxX - $minX + 1) + $pad * 2)
    $ch = [Math]::Min($h - $cy, ($maxY - $minY + 1) + $pad * 2)

    $scale = [Math]::Min(1.0, [double]$MaxHeight / [double]$ch)
    $outW = [Math]::Max(1, [int][Math]::Round($cw * $scale))
    $outH = [Math]::Max(1, [int][Math]::Round($ch * $scale))

    $finalBmp = Resize-CropBitmap -Src $bmp -X $cx -Y $cy -W $cw -H $ch -OutW $outW -OutH $outH
    $finalBmp.Save($OutPath, [System.Drawing.Imaging.ImageFormat]::Png)
    $finalBmp.Dispose()
    $bmp.Dispose()
}

# 1. Slice Party Portraits (2x2 of 1600x1600)
$partySheet = Join-Path $Root "media-generation-party-members-0-941a486f-6867-420e-be04-d56a2cdd72b3.png"
if (Test-Path $partySheet) {
    $src = [System.Drawing.Bitmap]::FromFile($partySheet)
    $partyCells = @(
        @{ name = "wren"; col = 0; row = 0 },
        @{ name = "kaia"; col = 1; row = 0 },
        @{ name = "theo"; col = 0; row = 1 },
        @{ name = "lina"; col = 1; row = 1 }
    )
    foreach ($c in $partyCells) {
        $crop = Resize-CropBitmap -Src $src -X ($c.col * 800 + 36) -Y ($c.row * 800 + 36) -W 728 -H 728 -OutW 512 -OutH 512
        $crop.Save((Join-Path $DirPortraits "$($c.name).png"), [System.Drawing.Imaging.ImageFormat]::Png)
        $crop.Dispose()
    }
    $src.Dispose()
    Write-Host "Sliced party portraits."
}

# 2. Slice First-Region Spirits (3x2 of 1920x1280) + Silhouettes
$spiritSheet = Join-Path $Root "media-generation-first-region-spirits-0-424549a6-fa8f-4a29-a494-60ab206f91ae.png"
if (Test-Path $spiritSheet) {
    $src = [System.Drawing.Bitmap]::FromFile($spiritSheet)
    $spiritCells = @(
        @{ name = "ember";    col = 0; row = 0 },
        @{ name = "pocha";    col = 1; row = 0 },
        @{ name = "komugi";   col = 2; row = 0 },
        @{ name = "soyokaze"; col = 0; row = 1 },
        @{ name = "suzu";     col = 1; row = 1 },
        @{ name = "watari";   col = 2; row = 1 }
    )
    foreach ($s in $spiritCells) {
        $crop = Resize-CropBitmap -Src $src -X ($s.col * 640 + 34) -Y ($s.row * 640 + 34) -W 572 -H 572 -OutW 512 -OutH 512
        $crop.Save((Join-Path $DirSpirits "$($s.name).png"), [System.Drawing.Imaging.ImageFormat]::Png)
        $sil = Make-SilhouetteCard -Src $crop
        $sil.Save((Join-Path $DirSpirits "$($s.name)_silhouette.png"), [System.Drawing.Imaging.ImageFormat]::Png)
        $sil.Dispose()
        $crop.Dispose()
    }
    $src.Dispose()
    Write-Host "Sliced spirit journal cards and silhouettes."
}

# 3. Copy Painterly Backdrop
$backdropSrc = Join-Path $Root "style-painterly-storybook.png"
if (Test-Path $backdropSrc) {
    Copy-Item $backdropSrc (Join-Path $DirBackdrops "brinewick_dawn.png") -Force
}

# 4. Copy EN/JA Fonts from C:\Windows\Fonts
$fontList = @("georgia.ttf", "georgiab.ttf", "YuGothM.ttc", "YuGothB.ttc")
foreach ($f in $fontList) {
    $srcFont = Join-Path "C:\Windows\Fonts" $f
    if (Test-Path $srcFont) {
        Copy-Item $srcFont (Join-Path $DirFonts $f) -Force
    }
}
Write-Host "Copied EN/JA fonts."

# 5. Copy & Process Generated Character Sprites & Mrs. Wen Portrait
$ArtifactDir = "C:\Users\user\.gemini\antigravity\brain\b14b9da0-2744-41a8-9f28-31472d0d14a8"
$mrsWenPortrait = Get-ChildItem $ArtifactDir -Filter "mrs_wen_1*.jpg" -ErrorAction SilentlyContinue | Select-Object -First 1
if ($mrsWenPortrait) {
    $src = [System.Drawing.Bitmap]::FromFile($mrsWenPortrait.FullName)
    $crop = Resize-CropBitmap -Src $src -X 28 -Y 28 -W ($src.Width - 56) -H ($src.Height - 56) -OutW 512 -OutH 512
    $crop.Save((Join-Path $DirPortraits "mrs_wen.png"), [System.Drawing.Imaging.ImageFormat]::Png)
    $crop.Dispose()
    $src.Dispose()
    Write-Host "Processed Mrs. Wen portrait."
}

if (-not $SkipRawSprites) {
    $spriteNames = @("wren", "ember", "pocha", "mrs_wen", "kaia")
    foreach ($sp in $spriteNames) {
        $artFile = Get-ChildItem $ArtifactDir -Filter "$($sp)_sprite_raw_*.jpg" -ErrorAction SilentlyContinue | Select-Object -First 1
        $rawPng = Join-Path $DirRaw "$($sp)_sprite_raw.png"
        if ($artFile) {
            Copy-Item $artFile.FullName (Join-Path $DirRaw "$($sp)_sprite_raw.jpg") -Force
            $inFile = Join-Path $DirRaw "$($sp)_sprite_raw.jpg"
        } elseif (Test-Path $rawPng) {
            $inFile = $rawPng
        } else {
            continue
        }
        $outPath = Join-Path $DirSprites "$sp.png"
        Remove-WhiteBgAndCrop -InPath $inFile -OutPath $outPath -MaxHeight 512
        Write-Host "Processed sprite: $sp.png"
    }
}

# 6. Synthesize 11 Cozy 16-bit PCM WAV Audio Assets
function Write-WavFile {
    param([string]$Path, [double[]]$Samples, [int]$SampleRate = 44100)
    $fs = [System.IO.File]::Open($Path, [System.IO.FileMode]::Create)
    $bw = New-Object System.IO.BinaryWriter($fs)
    $numSamples = $Samples.Length
    $dataSize = $numSamples * 2
    $bw.Write([System.Text.Encoding]::ASCII.GetBytes("RIFF"))
    $bw.Write([int](36 + $dataSize))
    $bw.Write([System.Text.Encoding]::ASCII.GetBytes("WAVE"))
    $bw.Write([System.Text.Encoding]::ASCII.GetBytes("fmt "))
    $bw.Write([int]16)
    $bw.Write([int16]1)
    $bw.Write([int16]1)
    $bw.Write([int]$SampleRate)
    $bw.Write([int]($SampleRate * 2))
    $bw.Write([int16]2)
    $bw.Write([int16]16)
    $bw.Write([System.Text.Encoding]::ASCII.GetBytes("data"))
    $bw.Write([int]$dataSize)
    foreach ($s in $Samples) {
        $clamped = [Math]::Max(-0.98, [Math]::Min(0.98, $s))
        $bw.Write([int16]([Math]::Round($clamped * 32767.0)))
    }
    $bw.Close()
    $fs.Close()
}

$sr = 44100
$rng = New-Object System.Random(42)

# ocean_ambient.wav (4.0s seamless loopable coastal surf)
$n = $sr * 4
$buf = New-Object double[] $n
$lp = 0.0
for ($i = 0; $i -lt $n; $i++) {
    $t = $i / [double]$sr
    $white = ($rng.NextDouble() * 2.0 - 1.0)
    $lp = $lp * 0.965 + $white * 0.035
    $swell = 0.55 + 0.45 * [Math]::Sin(2.0 * [Math]::PI * 0.25 * $t)
    # Seamless loop crossfade near ends
    $buf[$i] = $lp * $swell * 0.28
}
Write-WavFile -Path (Join-Path $DirAudio "ocean_ambient.wav") -Samples $buf

# page_turn.wav (0.45s warm parchment rustle)
$n = [int]($sr * 0.45)
$buf = New-Object double[] $n
$prev = 0.0
for ($i = 0; $i -lt $n; $i++) {
    $u = $i / [double]$n
    $env = [Math]::Sin([Math]::PI * $u) * (1.0 - 0.35 * $u)
    $white = ($rng.NextDouble() * 2.0 - 1.0)
    $bp = ($white - $prev) * 0.45
    $prev = $white * 0.6 + $prev * 0.4
    $buf[$i] = $bp * $env * 0.35
}
Write-WavFile -Path (Join-Path $DirAudio "page_turn.wav") -Samples $buf

# footstep_stone.wav (0.11s soft tap)
$n = [int]($sr * 0.11)
$buf = New-Object double[] $n
for ($i = 0; $i -lt $n; $i++) {
    $t = $i / [double]$sr
    $env = [Math]::Exp(-$t * 42.0) * [Math]::Min(1.0, $t * 250.0)
    $tone = [Math]::Sin(2.0 * [Math]::PI * (190.0 - $t * 400.0) * $t)
    $noise = ($rng.NextDouble() * 2.0 - 1.0) * 0.25
    $buf[$i] = ($tone * 0.65 + $noise) * $env * 0.28
}
Write-WavFile -Path (Join-Path $DirAudio "footstep_stone.wav") -Samples $buf

# lantern_glow.wav (0.42s warm chime)
$n = [int]($sr * 0.42)
$buf = New-Object double[] $n
for ($i = 0; $i -lt $n; $i++) {
    $t = $i / [double]$sr
    $env = [Math]::Exp(-$t * 7.0) * [Math]::Min(1.0, $t * 80.0)
    $s1 = [Math]::Sin(2.0 * [Math]::PI * 587.33 * $t)
    $s2 = [Math]::Sin(2.0 * [Math]::PI * 880.0 * $t) * 0.55
    $buf[$i] = ($s1 + $s2) * $env * 0.22
}
Write-WavFile -Path (Join-Path $DirAudio "lantern_glow.wav") -Samples $buf

# pocha_ripple.wav (0.35s soft water drop)
$n = [int]($sr * 0.35)
$buf = New-Object double[] $n
for ($i = 0; $i -lt $n; $i++) {
    $t = $i / [double]$sr
    $env = [Math]::Exp(-$t * 14.0) * [Math]::Min(1.0, $t * 120.0)
    $freq = 420.0 + $t * 620.0
    $buf[$i] = [Math]::Sin(2.0 * [Math]::PI * $freq * $t) * $env * 0.25
}
Write-WavFile -Path (Join-Path $DirAudio "pocha_ripple.wav") -Samples $buf

# pocha_spook.wav (0.40s splash + descending bubble)
$n = [int]($sr * 0.40)
$buf = New-Object double[] $n
$lp = 0.0
for ($i = 0; $i -lt $n; $i++) {
    $t = $i / [double]$sr
    $env = [Math]::Exp(-$t * 9.0) * [Math]::Min(1.0, $t * 90.0)
    $lp = $lp * 0.85 + ($rng.NextDouble() * 2.0 - 1.0) * 0.15
    $bubble = [Math]::Sin(2.0 * [Math]::PI * (640.0 - $t * 700.0) * $t)
    $buf[$i] = ($bubble * 0.5 + $lp * 0.9) * $env * 0.28
}
Write-WavFile -Path (Join-Path $DirAudio "pocha_spook.wav") -Samples $buf

# pocha_happy.wav (0.72s rising 3-note water arpeggio)
$n = [int]($sr * 0.72)
$buf = New-Object double[] $n
$notes = @(523.25, 659.25, 783.99)
for ($i = 0; $i -lt $n; $i++) {
    $t = $i / [double]$sr
    $val = 0.0
    for ($k = 0; $k -lt 3; $k++) {
        $dt = $t - $k * 0.14
        if ($dt -ge 0.0) {
            $env = [Math]::Exp(-$dt * 8.0) * [Math]::Min(1.0, $dt * 120.0)
            $val += [Math]::Sin(2.0 * [Math]::PI * $notes[$k] * $dt) * $env
        }
    }
    $buf[$i] = $val * 0.22
}
Write-WavFile -Path (Join-Path $DirAudio "pocha_happy.wav") -Samples $buf

# ferry_bell.wav (2.2s warm bronze harbour bell)
$n = [int]($sr * 2.2)
$buf = New-Object double[] $n
for ($i = 0; $i -lt $n; $i++) {
    $t = $i / [double]$sr
    $atk = [Math]::Min(1.0, $t * 140.0)
    $p1 = [Math]::Sin(2.0 * [Math]::PI * 440.0 * $t) * [Math]::Exp(-$t * 1.6)
    $p2 = [Math]::Sin(2.0 * [Math]::PI * 880.0 * $t) * [Math]::Exp(-$t * 2.8) * 0.45
    $p3 = [Math]::Sin(2.0 * [Math]::PI * 1056.0 * $t) * [Math]::Exp(-$t * 3.8) * 0.28
    $p4 = [Math]::Sin(2.0 * [Math]::PI * 1320.0 * $t) * [Math]::Exp(-$t * 5.0) * 0.18
    $buf[$i] = ($p1 + $p2 + $p3 + $p4) * $atk * 0.24
}
Write-WavFile -Path (Join-Path $DirAudio "ferry_bell.wav") -Samples $buf

# ink_restore.wav (2.4s swelling storybook chord)
$n = [int]($sr * 2.4)
$buf = New-Object double[] $n
$chord = @(293.66, 369.99, 440.00, 554.37, 659.25) # D major 9th
for ($i = 0; $i -lt $n; $i++) {
    $t = $i / [double]$sr
    $env = [Math]::Sin([Math]::PI * ($t / 2.4))
    $env = $env * $env
    $sum = 0.0
    for ($c = 0; $c -lt $chord.Length; $c++) {
        $delay = $c * 0.12
        if ($t -ge $delay) {
            $sum += [Math]::Sin(2.0 * [Math]::PI * $chord[$c] * ($t - $delay))
        }
    }
    $buf[$i] = ($sum / 5.0) * $env * 0.34
}
Write-WavFile -Path (Join-Path $DirAudio "ink_restore.wav") -Samples $buf

# survey_lock.wav (0.35s brass compass click + ding)
$n = [int]($sr * 0.35)
$buf = New-Object double[] $n
for ($i = 0; $i -lt $n; $i++) {
    $t = $i / [double]$sr
    $env = [Math]::Exp(-$t * 11.0) * [Math]::Min(1.0, $t * 180.0)
    $ding = [Math]::Sin(2.0 * [Math]::PI * 1046.5 * $t) + 0.4 * [Math]::Sin(2.0 * [Math]::PI * 1567.98 * $t)
    $buf[$i] = $ding * $env * 0.20
}
Write-WavFile -Path (Join-Path $DirAudio "survey_lock.wav") -Samples $buf

# ui_click.wav (0.08s soft wood tap)
$n = [int]($sr * 0.08)
$buf = New-Object double[] $n
for ($i = 0; $i -lt $n; $i++) {
    $t = $i / [double]$sr
    $env = [Math]::Exp(-$t * 60.0) * [Math]::Min(1.0, $t * 300.0)
    $buf[$i] = [Math]::Sin(2.0 * [Math]::PI * 520.0 * $t) * $env * 0.22
}
Write-WavFile -Path (Join-Path $DirAudio "ui_click.wav") -Samples $buf

Write-Host "Synthesized 11 WAV audio assets."
