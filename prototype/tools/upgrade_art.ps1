$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$Proto = Resolve-Path (Join-Path $PSScriptRoot "..")
$DirTex       = Join-Path $Proto "assets\textures"
$DirSprites   = Join-Path $Proto "assets\sprites"
$DirBackdrops = Join-Path $Proto "assets\backdrops"
$ArtifactDir  = "C:\Users\user\.gemini\antigravity\brain\b14b9da0-2744-41a8-9f28-31472d0d14a8"

foreach ($d in @($DirTex, $DirSprites, $DirBackdrops)) {
    if (-not (Test-Path $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
}

# ==========================================================
# 1. Seamless 512x512 Tile Textures from AI-Painted Raw Art
# ==========================================================
function Make-SeamlessTile([string]$FilterPattern, [string]$OutPath, [int]$MarginCrop = 28) {
    $f = Get-ChildItem $ArtifactDir -Filter $FilterPattern -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $f) { Write-Warning "Missing raw texture: $FilterPattern"; return }

    $raw = [System.Drawing.Bitmap]::FromFile($f.FullName)
    $sz = 512
    $cropBmp = New-Object System.Drawing.Bitmap($sz, $sz, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($cropBmp)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $cw = [Math]::Max(64, $raw.Width - $MarginCrop * 2)
    $ch = [Math]::Max(64, $raw.Height - $MarginCrop * 2)
    $g.DrawImage($raw, (New-Object System.Drawing.Rectangle(0, 0, $sz, $sz)), (New-Object System.Drawing.Rectangle($MarginCrop, $MarginCrop, $cw, $ch)), [System.Drawing.GraphicsUnit]::Pixel)
    $g.Dispose()
    $raw.Dispose()

    $rect = New-Object System.Drawing.Rectangle(0, 0, $sz, $sz)
    $srcData = $cropBmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $bytes = $sz * $sz * 4
    $srcBuf = New-Object byte[] $bytes
    $outBuf = New-Object byte[] $bytes
    [System.Runtime.InteropServices.Marshal]::Copy($srcData.Scan0, $srcBuf, 0, $bytes)
    $cropBmp.UnlockBits($srcData)
    $cropBmp.Dispose()

    # Smooth diamond-feather blend between center and half-offset (+256,+256) copy for 100% seamless tiling
    $half = 256
    for ($y = 0; $y -lt $sz; $y++) {
        $dy = [Math]::Abs($y - $half) / [double]$half
        for ($x = 0; $x -lt $sz; $x++) {
            $dx = [Math]::Abs($x - $half) / [double]$half
            $dEdge = [Math]::Max($dx, $dy)
            # Blend weight for offset copy rises smoothly near outer edges [0.55 .. 1.0]
            $u = [Math]::Max(0.0, [Math]::Min(1.0, ($dEdge - 0.55) / 0.45))
            $w = $u * $u * (3.0 - 2.0 * $u)

            $i1 = ($y * $sz + $x) * 4
            $ox = ($x + $half) % $sz
            $oy = ($y + $half) % $sz
            $i2 = ($oy * $sz + $ox) * 4

            $outBuf[$i1]     = [byte]([Math]::Round($srcBuf[$i1]     * (1.0 - $w) + $srcBuf[$i2]     * $w))
            $outBuf[$i1 + 1] = [byte]([Math]::Round($srcBuf[$i1 + 1] * (1.0 - $w) + $srcBuf[$i2 + 1] * $w))
            $outBuf[$i1 + 2] = [byte]([Math]::Round($srcBuf[$i1 + 2] * (1.0 - $w) + $srcBuf[$i2 + 2] * $w))
            $outBuf[$i1 + 3] = 255
        }
    }

    $outBmp = New-Object System.Drawing.Bitmap($sz, $sz, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $dstData = $outBmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::WriteOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    [System.Runtime.InteropServices.Marshal]::Copy($outBuf, 0, $dstData.Scan0, $bytes)
    $outBmp.UnlockBits($dstData)
    $outBmp.Save($OutPath, [System.Drawing.Imaging.ImageFormat]::Png)
    $outBmp.Dispose()
    Write-Host "Baked seamless texture: $(Split-Path $OutPath -Leaf)"
}

Make-SeamlessTile "tex_grass_raw_*.jpg"    (Join-Path $DirTex "tex_grass.png")    24
Make-SeamlessTile "tex_cobble_raw_jpg_*.jpg" (Join-Path $DirTex "tex_cobble.png") 24
Make-SeamlessTile "tex_cliff_raw_jpg_*.jpg"  (Join-Path $DirTex "tex_stone.png")  24
Make-SeamlessTile "tex_timber_raw_jpg_*.jpg" (Join-Path $DirTex "tex_timber.png") 34
Make-SeamlessTile "tex_roof_raw_jpg_*.jpg"   (Join-Path $DirTex "tex_shingles.png") 24
Make-SeamlessTile "tex_plaster_raw_jpg_*.jpg" (Join-Path $DirTex "tex_plaster.png") 24

# ==========================================================
# 2. Helper: Clean Transparent Extraction + Tight BBox
# ==========================================================
function Clean-WhiteBackground([System.Drawing.Bitmap]$bmp) {
    $w = $bmp.Width; $h = $bmp.Height
    $rect = New-Object System.Drawing.Rectangle(0, 0, $w, $h)
    $data = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadWrite, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $bytes = $w * $h * 4
    $buf = New-Object byte[] $bytes
    [System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $buf, 0, $bytes)

    $visited = New-Object bool[] ($w * $h)
    $q = New-Object System.Collections.Generic.Queue[int]

    function Try-Enq([int]$idx) {
        if ($visited[$idx]) { return }
        $p = $idx * 4
        $b = $buf[$p]; $gr = $buf[$p + 1]; $r = $buf[$p + 2]
        $mn = [Math]::Min($r, [Math]::Min($gr, $b))
        $mx = [Math]::Max($r, [Math]::Max($gr, $b))
        if ($mn -ge 224 -and ($mx - $mn) -le 26) {
            $visited[$idx] = $true
            $q.Enqueue($idx)
        }
    }

    for ($x = 0; $x -lt $w; $x++) { Try-Enq $x; Try-Enq (($h - 1) * $w + $x) }
    for ($y = 0; $y -lt $h; $y++) { Try-Enq ($y * $w); Try-Enq ($y * $w + $w - 1) }

    while ($q.Count -gt 0) {
        $idx = $q.Dequeue()
        $buf[$idx * 4 + 3] = 0
        $x = $idx % $w
        $y = [int](($idx - $x) / $w)
        if ($x -gt 0)        { Try-Enq ($idx - 1) }
        if ($x -lt ($w - 1)) { Try-Enq ($idx + 1) }
        if ($y -gt 0)        { Try-Enq ($idx - $w) }
        if ($y -lt ($h - 1)) { Try-Enq ($idx + $w) }
    }

    # Also remove enclosed pure-white gaps >= 90px (between arms/legs/cloaks)
    $vis2 = New-Object bool[] ($w * $h)
    for ($start = 0; $start -lt ($w * $h); $start++) {
        if ($vis2[$start] -or $buf[$start * 4 + 3] -lt 180) { $vis2[$start] = $true; continue }
        $sp = $start * 4
        $sb = $buf[$sp]; $sg = $buf[$sp + 1]; $sr = $buf[$sp + 2]
        if ([Math]::Min($sr, [Math]::Min($sg, $sb)) -lt 236 -or ([Math]::Max($sr, [Math]::Max($sg, $sb)) - [Math]::Min($sr, [Math]::Min($sg, $sb))) -gt 15) {
            $vis2[$start] = $true; continue
        }
        $comp = New-Object System.Collections.Generic.List[int]
        $vis2[$start] = $true
        $q.Enqueue($start)
        while ($q.Count -gt 0) {
            $idx = $q.Dequeue(); $comp.Add($idx)
            $x = $idx % $w
            foreach ($nb in @(($idx - 1), ($idx + 1), ($idx - $w), ($idx + $w))) {
                if ($nb -lt 0 -or $nb -ge ($w * $h) -or $vis2[$nb]) { continue }
                if ([Math]::Abs(($nb % $w) - $x) -gt 1) { continue }
                $p = $nb * 4
                if ($buf[$p + 3] -lt 180) { continue }
                $b = $buf[$p]; $gr = $buf[$p + 1]; $r = $buf[$p + 2]
                $mn = [Math]::Min($r, [Math]::Min($gr, $b)); $mx = [Math]::Max($r, [Math]::Max($gr, $b))
                if ($mn -ge 236 -and ($mx - $mn) -le 15) { $vis2[$nb] = $true; $q.Enqueue($nb) }
            }
        }
        if ($comp.Count -ge 90) {
            foreach ($ci in $comp) { $buf[$ci * 4 + 3] = 0 }
        }
    }

    [System.Runtime.InteropServices.Marshal]::Copy($buf, 0, $data.Scan0, $bytes)
    $bmp.UnlockBits($data)
}

function Get-ColumnSplits([System.Drawing.Bitmap]$bmp) {
    $w = $bmp.Width; $h = $bmp.Height
    $rect = New-Object System.Drawing.Rectangle(0, 0, $w, $h)
    $data = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $bytes = $w * $h * 4
    $buf = New-Object byte[] $bytes
    [System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $buf, 0, $bytes)
    $bmp.UnlockBits($data)

    $colEmpty = New-Object bool[] $w
    for ($x = 0; $x -lt $w; $x++) {
        $empty = $true
        for ($y = 0; $y -lt $h; $y++) {
            if ($buf[($y * $w + $x) * 4 + 3] -gt 24) { $empty = $false; break }
        }
        $colEmpty[$x] = $empty
    }

    $splits = @(0)
    foreach ($frac in @(0.25, 0.50, 0.75)) {
        $center = [int]($w * $frac)
        $lo = [Math]::Max(1, $center - [int]($w * 0.08))
        $hi = [Math]::Min($w - 2, $center + [int]($w * 0.08))
        $bestX = $center
        $bestDist = 999999
        # Prefer middle of an empty white gap closest to quarter mark
        for ($x = $lo; $x -le $hi; $x++) {
            if ($colEmpty[$x]) {
                $d = [Math]::Abs($x - $center)
                if ($d -lt $bestDist) { $bestDist = $d; $bestX = $x }
            }
        }
        $splits += $bestX
    }
    $splits += $w
    return $splits
}

function Get-OpaqueBounds([System.Drawing.Bitmap]$bmp, [int]$x0, [int]$x1) {
    $w = $bmp.Width; $h = $bmp.Height
    $rect = New-Object System.Drawing.Rectangle(0, 0, $w, $h)
    $data = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $bytes = $w * $h * 4
    $buf = New-Object byte[] $bytes
    [System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $buf, 0, $bytes)
    $bmp.UnlockBits($data)

    $minX = $x1; $minY = $h; $maxX = $x0; $maxY = -1
    for ($y = 0; $y -lt $h; $y++) {
        for ($x = $x0; $x -lt $x1; $x++) {
            if ($buf[($y * $w + $x) * 4 + 3] -gt 24) {
                if ($x -lt $minX) { $minX = $x }
                if ($x -gt $maxX) { $maxX = $x }
                if ($y -lt $minY) { $minY = $y }
                if ($y -gt $maxY) { $maxY = $y }
            }
        }
    }
    return @{ x = $minX; y = $minY; w = ($maxX - $minX + 1); h = ($maxY - $minY + 1); valid = ($maxX -ge $minX) }
}

Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class SpriteWarper {
    private static float Clamp(float v, float lo, float hi) {
        return v < lo ? lo : (v > hi ? hi : v);
    }

    private static float SmoothStep(float e0, float e1, float v) {
        float t = Clamp((v - e0) / (e1 - e0), 0f, 1f);
        return t * t * (3f - 2f * t);
    }

    private static void SampleBilinear(byte[] buf, int w, int h, float sx, float sy, out byte b, out byte g, out byte r, out byte a) {
        if (sx < -0.5f || sy < -0.5f || sx > w - 0.5f || sy > h - 0.5f) {
            b = g = r = a = 0;
            return;
        }
        int x0 = (int)Math.Floor(sx);
        int y0 = (int)Math.Floor(sy);
        float fx = sx - x0;
        float fy = sy - y0;
        int x1 = x0 + 1;
        int y1 = y0 + 1;

        float w00 = (1f - fx) * (1f - fy);
        float w10 = fx * (1f - fy);
        float w01 = (1f - fx) * fy;
        float w11 = fx * fy;

        float sb = 0, sg = 0, sr = 0, sa = 0;
        int[] xs = { x0, x1, x0, x1 };
        int[] ys = { y0, y0, y1, y1 };
        float[] ws = { w00, w10, w01, w11 };

        for (int i = 0; i < 4; i++) {
            int cx = xs[i];
            int cy = ys[i];
            if (cx >= 0 && cx < w && cy >= 0 && cy < h) {
                int p = (cy * w + cx) * 4;
                float pa = buf[p + 3] / 255f;
                float wt = ws[i] * pa;
                sb += buf[p] * wt;
                sg += buf[p + 1] * wt;
                sr += buf[p + 2] * wt;
                sa += buf[p + 3] * ws[i];
            }
        }
        float sumA = sa / 255f;
        if (sumA > 0.002f) {
            b = (byte)Clamp(sb / sumA + 0.5f, 0f, 255f);
            g = (byte)Clamp(sg / sumA + 0.5f, 0f, 255f);
            r = (byte)Clamp(sr / sumA + 0.5f, 0f, 255f);
            a = (byte)Clamp(sa + 0.5f, 0f, 255f);
        } else {
            b = g = r = a = 0;
        }
    }

    public static Bitmap WarpFrame(Bitmap src, string mode, int frame) {
        int w = src.Width;
        int h = src.Height;
        BitmapData sData = src.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
        byte[] sBuf = new byte[w * h * 4];
        Marshal.Copy(sData.Scan0, sBuf, 0, sBuf.Length);
        src.UnlockBits(sData);

        byte[] dBuf = new byte[w * h * 4];
        float pivotX = w * 0.5f;
        float footY = 244f;

        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                float dx = 0f, dy = 0f;
                float sx = x, sy = y;

                if (mode == "wren_walk") {
                    float[] bodyY = { -3.2f, 0.8f, -3.2f, 0.8f };
                    float[] angDeg = { -2.4f, 0.0f, 2.4f, 0.0f };
                    float[] cloakDx = { 4.5f, 0.0f, -4.5f, 0.0f };
                    float[] lDx = { 5.5f, 1.2f, -4.5f, -1.2f };
                    float[] lDy = { -5.5f, -1.0f, 2.0f, -2.5f };
                    float[] rDx = { -4.5f, -1.2f, 5.5f, 1.2f };
                    float[] rDy = { 2.0f, -2.5f, -5.5f, -1.0f };

                    float wUpper = 1f - SmoothStep(175f, 215f, y);
                    float wCloak = SmoothStep(130f, 172f, y) * (1f - SmoothStep(196f, 224f, y));
                    float wFoot = SmoothStep(176f, 208f, y);
                    float wLeft = 1f - SmoothStep(106f, 150f, x);
                    float wRight = SmoothStep(106f, 150f, x);

                    dy += bodyY[frame] * wUpper;
                    dx += cloakDx[frame] * wCloak;
                    dx += (lDx[frame] * wLeft + rDx[frame] * wRight) * wFoot;
                    dy += (lDy[frame] * wLeft + rDy[frame] * wRight) * wFoot;

                    float rad = angDeg[frame] * (float)Math.PI / 180f * (1f - SmoothStep(160f, 226f, y));
                    float cx = x - dx - pivotX;
                    float cy = y - dy - 180f;
                    sx = pivotX + cx * (float)Math.Cos(rad) + cy * (float)Math.Sin(rad);
                    sy = 180f - cx * (float)Math.Sin(rad) + cy * (float)Math.Cos(rad);
                } else if (mode == "wren_back_stride0") {
                    // Applied on padded 256x256 cell canvas so crown/boots never clip
                    float wFoot = SmoothStep(178f, 212f, y);
                    float wLeft = 1f - SmoothStep(108f, 148f, x);
                    float wRight = SmoothStep(108f, 148f, x);
                    float wUpper = 1f - SmoothStep(175f, 218f, y);

                    dy += -2.8f * wUpper;
                    dx += (-4.5f * wLeft + 4.0f * wRight) * wFoot;
                    dy += (-6.0f * wLeft + 2.5f * wRight) * wFoot;

                    float rad = -2.2f * (float)Math.PI / 180f * wUpper;
                    float cx = x - dx - 128f;
                    float cy = y - dy - 182f;
                    sx = 128f + cx * (float)Math.Cos(rad) + cy * (float)Math.Sin(rad);
                    sy = 182f - cx * (float)Math.Sin(rad) + cy * (float)Math.Cos(rad);
                } else if (mode == "ember_trot") {
                    float[] hop = { -5.0f, 1.2f, -5.0f, 1.2f };
                    float[] tailDy = { -8.5f, 1.5f, 7.5f, 1.5f };
                    float[] tailDx = { -3.5f, 0.0f, 3.5f, 0.0f };
                    float[] lanDx = { -4.2f, 0.0f, 4.2f, 0.0f };
                    float[] lanDy = { -4.5f, 2.0f, -4.5f, 2.0f };
                    float[] lDx = { -5.5f, 0.0f, 5.5f, 0.0f };
                    float[] lDy = { -4.5f, 0.5f, 1.5f, 0.5f };
                    float[] rDx = { 5.5f, 0.0f, -5.5f, 0.0f };
                    float[] rDy = { 1.5f, 0.5f, -4.5f, 0.5f };
                    float[] leanDeg = { -2.4f, 0.4f, 2.4f, -0.4f };
                    float[] scY = { 1.02f, 0.982f, 1.02f, 0.982f };
                    float[] scX = { 0.985f, 1.018f, 0.985f, 1.018f };

                    float wBody = 1f - SmoothStep(205f, 236f, y);
                    float wTail = (1f - SmoothStep(64f, 96f, x)) * SmoothStep(64f, 122f, y);
                    float wLan = SmoothStep(186f, 212f, x) * SmoothStep(100f, 138f, y);
                    float wPaw = SmoothStep(194f, 218f, y) * SmoothStep(72f, 96f, x) * (1f - SmoothStep(184f, 206f, x));
                    float wLeft = 1f - SmoothStep(124f, 152f, x);
                    float wRight = SmoothStep(124f, 152f, x);

                    dy += hop[frame] * wBody;
                    dx += tailDx[frame] * wTail + lanDx[frame] * wLan + (lDx[frame] * wLeft + rDx[frame] * wRight) * wPaw;
                    dy += tailDy[frame] * wTail + lanDy[frame] * wLan + (lDy[frame] * wLeft + rDy[frame] * wRight) * wPaw;

                    float rad = leanDeg[frame] * (float)Math.PI / 180f * wBody;
                    float tx = (x - dx - pivotX) / scX[frame];
                    float ty = (y - dy - footY) / scY[frame];
                    sx = pivotX + tx * (float)Math.Cos(rad) + ty * (float)Math.Sin(rad);
                    sy = footY - tx * (float)Math.Sin(rad) + ty * (float)Math.Cos(rad);
                } else if (mode == "mrs_wen_idle") {
                    float[] syArr = { 1.00f, 1.028f, 1.015f, 0.988f };
                    float[] sxArr = { 1.00f, 0.988f, 0.994f, 1.012f };
                    float[] sway = { 0.0f, -2.4f, 0.0f, 2.4f };
                    float[] bowlDy = { 0.0f, -3.5f, -1.8f, 1.0f };

                    float wUpper = 1f - SmoothStep(96f, 214f, y);
                    float wBowl = (1f - SmoothStep(102f, 142f, x)) * SmoothStep(106f, 134f, y) * (1f - SmoothStep(174f, 200f, y));
                    dx += sway[frame] * wUpper;
                    dy += bowlDy[frame] * wBowl;

                    float wBreath = 1f - SmoothStep(176f, 234f, y);
                    float curSx = 1f + (sxArr[frame] - 1f) * wBreath;
                    float curSy = 1f + (syArr[frame] - 1f) * wBreath;
                    sx = pivotX + (x - dx - pivotX) / curSx;
                    sy = footY + (y - dy - footY) / curSy;
                } else if (mode == "kaia_idle") {
                    float[] syArr = { 1.00f, 1.024f, 1.012f, 0.990f };
                    float[] sway = { 0.0f, 3.0f, 1.6f, -1.6f };
                    float[] hairDx = { 0.0f, 4.2f, 1.8f, -1.8f };
                    float[] spearDy = { 0.0f, -3.2f, -1.5f, 1.4f };

                    float wUpper = 1f - SmoothStep(80f, 214f, y);
                    float wHair = SmoothStep(140f, 186f, x) * (1f - SmoothStep(130f, 182f, y));
                    float wSpear = (1f - SmoothStep(72f, 102f, x)) * (1f - SmoothStep(184f, 232f, y));

                    dx += sway[frame] * wUpper + hairDx[frame] * wHair;
                    dy += spearDy[frame] * wSpear;

                    float wBreath = 1f - SmoothStep(180f, 236f, y);
                    float curSy = 1f + (syArr[frame] - 1f) * wBreath;
                    sx = pivotX + (x - dx - pivotX);
                    sy = footY + (y - dy - footY) / curSy;
                } else if (mode == "wren_idle") {
                    float[] syArr = { 1.00f, 1.022f, 1.012f, 0.992f };
                    float[] sxArr = { 1.00f, 0.992f, 0.996f, 1.006f };
                    float[] bookDy = { 0.0f, -2.0f, -1.0f, 1.5f };

                    float wBook = SmoothStep(110f, 145f, y) * (1f - SmoothStep(175f, 200f, y));
                    dy += bookDy[frame] * wBook;

                    float wBreath = 1f - SmoothStep(176f, 234f, y);
                    float curSx = 1f + (sxArr[frame] - 1f) * wBreath;
                    float curSy = 1f + (syArr[frame] - 1f) * wBreath;
                    sx = pivotX + (x - dx - pivotX) / curSx;
                    sy = footY + (y - dy - footY) / curSy;
                }

                byte b, g, r, a;
                SampleBilinear(sBuf, w, h, sx, sy, out b, out g, out r, out a);
                int dp = (y * w + x) * 4;
                dBuf[dp] = b;
                dBuf[dp + 1] = g;
                dBuf[dp + 2] = r;
                dBuf[dp + 3] = a;
            }
        }

        Bitmap dst = new Bitmap(w, h, PixelFormat.Format32bppArgb);
        BitmapData dData = dst.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
        Marshal.Copy(dBuf, 0, dData.Scan0, dBuf.Length);
        dst.UnlockBits(dData);
        return dst;
    }
}
"@

function Process-AISpriteSheet([string]$FilterPattern, [string]$OutPath, [switch]$AlternateBackBoot, [switch]$FlipHorizontal) {
    $f = Get-ChildItem $ArtifactDir -Filter $FilterPattern -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $f) { Write-Warning "Missing AI sheet: $FilterPattern"; return }
    $raw = [System.Drawing.Bitmap]::FromFile($f.FullName)
    $bmp = New-Object System.Drawing.Bitmap($raw.Width, $raw.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.DrawImage($raw, 0, 0, $raw.Width, $raw.Height)
    $g.Dispose(); $raw.Dispose()

    Clean-WhiteBackground $bmp

    $splits = Get-ColumnSplits $bmp
    $boxes = @()
    $heights = @()
    for ($c = 0; $c -lt 4; $c++) {
        $bx = Get-OpaqueBounds $bmp $splits[$c] $splits[$c + 1]
        $boxes += $bx
        if ($bx.valid) { $heights += $bx.h }
    }
    $sortedH = $heights | Sort-Object
    $refH = [double]$sortedH[[int]($sortedH.Count / 2)]

    $cell = 256
    $strip = New-Object System.Drawing.Bitmap(($cell * 4), $cell, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $gs = [System.Drawing.Graphics]::FromImage($strip)
    $gs.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $gs.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $gs.Clear([System.Drawing.Color]::Transparent)

    $targetRefH = 214.0
    $footY = 244.0
    for ($c = 0; $c -lt 4; $c++) {
        $bx = $boxes[$c]
        if (-not $bx.valid) { continue }
        $sc = $targetRefH / $refH
        $dw = [float]($bx.w * $sc)
        $dh = [float]($bx.h * $sc)
        if ($dw -gt ($cell - 16)) {
            $fit = ($cell - 16) / $dw
            $dw *= $fit; $dh *= $fit
        }
        $dx = [float]($c * $cell + ($cell - $dw) * 0.5)
        $dy = [float]($footY - $dh)

        if ($AlternateBackBoot -and $c -eq 0) {
            # Warp inside padded 256x256 cell canvas so hood crown and boots stay seam-free and unclipped
            $cellCanvas = New-Object System.Drawing.Bitmap($cell, $cell, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
            $cg = [System.Drawing.Graphics]::FromImage($cellCanvas)
            $cg.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $cg.Clear([System.Drawing.Color]::Transparent)
            $localX = [float](($cell - $dw) * 0.5)
            $cg.DrawImage($bmp, (New-Object System.Drawing.RectangleF($localX, $dy, $dw, $dh)), (New-Object System.Drawing.RectangleF($bx.x, $bx.y, $bx.w, $bx.h)), [System.Drawing.GraphicsUnit]::Pixel)
            $cg.Dispose()
            $warped0 = [SpriteWarper]::WarpFrame($cellCanvas, "wren_back_stride0", 0)
            $gs.DrawImage($warped0, ($c * $cell), 0, $cell, $cell)
            $warped0.Dispose()
            $cellCanvas.Dispose()
        } elseif ($FlipHorizontal) {
            $gs.DrawImage($bmp, (New-Object System.Drawing.RectangleF(($dx + $dw), $dy, -$dw, $dh)), (New-Object System.Drawing.RectangleF($bx.x, $bx.y, $bx.w, $bx.h)), [System.Drawing.GraphicsUnit]::Pixel)
        } else {
            $gs.DrawImage($bmp, (New-Object System.Drawing.RectangleF($dx, $dy, $dw, $dh)), (New-Object System.Drawing.RectangleF($bx.x, $bx.y, $bx.w, $bx.h)), [System.Drawing.GraphicsUnit]::Pixel)
        }
    }
    $gs.Dispose()
    $bmp.Dispose()
    $strip.Save($OutPath, [System.Drawing.Imaging.ImageFormat]::Png)
    $strip.Dispose()
    Write-Host "Processed AI sprite sheet: $(Split-Path $OutPath -Leaf)"
}

Process-AISpriteSheet "pocha_idle_raw_*.*"       (Join-Path $DirSprites "pocha_idle.png")
Process-AISpriteSheet "wren_walk_back_raw_*.*"   (Join-Path $DirSprites "wren_walk_back.png") -AlternateBackBoot
Process-AISpriteSheet "wren_walk_closed_raw_*.*" (Join-Path $DirSprites "wren_walk.png")

# ==========================================================
# 3. Articulated 4-Frame Strip Synthesis from Existing Heroes
# ==========================================================
function Load-Sprite256([string]$InPath) {
    $src = [System.Drawing.Bitmap]::FromFile($InPath)
    $cell = 256
    $out = New-Object System.Drawing.Bitmap($cell, $cell, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($out)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.Clear([System.Drawing.Color]::Transparent)
    $sc = [Math]::Min(($cell - 28.0) / $src.Width, 214.0 / $src.Height)
    $dw = [float]($src.Width * $sc)
    $dh = [float]($src.Height * $sc)
    $dx = [float](($cell - $dw) * 0.5)
    $dy = [float](244.0 - $dh)
    $g.DrawImage($src, $dx, $dy, $dw, $dh)
    $g.Dispose(); $src.Dispose()
    return $out
}

function Synthesize-WarpSheet([string]$SrcName, [string]$Mode, [string]$OutName) {
    $base = Load-Sprite256 (Join-Path $DirSprites $SrcName)
    $strip = New-Object System.Drawing.Bitmap(1024, 256, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($strip)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.Clear([System.Drawing.Color]::Transparent)
    for ($f = 0; $f -lt 4; $f++) {
        $warped = [SpriteWarper]::WarpFrame($base, $Mode, $f)
        $g.DrawImage($warped, ($f * 256), 0, 256, 256)
        $warped.Dispose()
    }
    $g.Dispose(); $base.Dispose()
    $strip.Save((Join-Path $DirSprites $OutName), [System.Drawing.Imaging.ImageFormat]::Png)
    $strip.Dispose()
}

Synthesize-WarpSheet "wren.png"    "wren_idle"    "wren_idle.png"
Synthesize-WarpSheet "ember.png"   "ember_trot"   "ember_trot.png"
Synthesize-WarpSheet "mrs_wen.png" "mrs_wen_idle" "mrs_wen_idle.png"
Synthesize-WarpSheet "kaia.png"    "kaia_idle"    "kaia_idle.png"

Write-Host "Synthesized seamless C1 mesh-warped 4-frame sprite sheets (wren_idle, ember_trot, mrs_wen_idle, kaia_idle)."

# ==========================================================
# 4. Bake 1280x720 Cut-In Backdrop CGs
# ==========================================================
function Bake-BackdropCG([string]$FilterPattern, [string]$OutPath) {
    $f = Get-ChildItem $ArtifactDir -Filter $FilterPattern -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $f) { Write-Warning "Missing CG backdrop: $FilterPattern"; return }
    $src = [System.Drawing.Bitmap]::FromFile($f.FullName)
    $tw = 1280; $th = 720
    $targetRatio = [double]$tw / $th
    $srcRatio = [double]$src.Width / $src.Height
    if ($srcRatio -gt $targetRatio) {
        $cropH = [double]$src.Height
        $cropW = $cropH * $targetRatio
        $cx = ($src.Width - $cropW) * 0.5
        $cy = 0.0
    } else {
        $cropW = [double]$src.Width
        $cropH = $cropW / $targetRatio
        $cx = 0.0
        $cy = ($src.Height - $cropH) * 0.5
    }
    $dst = New-Object System.Drawing.Bitmap($tw, $th, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($dst)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $g.DrawImage($src, (New-Object System.Drawing.RectangleF(0, 0, $tw, $th)), (New-Object System.Drawing.RectangleF([float]$cx, [float]$cy, [float]$cropW, [float]$cropH)), [System.Drawing.GraphicsUnit]::Pixel)
    $g.Dispose(); $src.Dispose()
    $dst.Save($OutPath, [System.Drawing.Imaging.ImageFormat]::Png)
    $dst.Dispose()
    Write-Host "Baked 1280x720 backdrop CG: $(Split-Path $OutPath -Leaf)"
}

Bake-BackdropCG "keeper_echo_cg_raw_*.*" (Join-Path $DirBackdrops "keeper_echo_cg.png")
