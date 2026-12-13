$ErrorActionPreference = "Stop"

$Proto = Resolve-Path (Join-Path $PSScriptRoot "..")
$DirAudio = Join-Path $Proto "assets\audio"
if (-not (Test-Path $DirAudio)) { New-Item -ItemType Directory -Path $DirAudio -Force | Out-Null }

$SR = 22050

function MidiToFreq([double]$midi) {
    return 440.0 * [Math]::Pow(2.0, ($midi - 69.0) / 12.0)
}

function Write-Wav([string]$Path, [double[]]$Samples, [int]$SampleRate) {
    $fs = [System.IO.File]::Open($Path, [System.IO.FileMode]::Create)
    $bw = New-Object System.IO.BinaryWriter($fs)
    $n = $Samples.Length
    $dataSize = $n * 2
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
    for ($i = 0; $i -lt $n; $i++) {
        $s = $Samples[$i]
        if ($s -gt 0.96) { $s = 0.96 }
        elseif ($s -lt -0.96) { $s = -0.96 }
        $bw.Write([int16]([Math]::Round($s * 32767.0)))
    }
    $bw.Close()
    $fs.Close()
}

function Add-HarpNote([double[]]$Buf, [double]$StartSec, [double]$DurSec, [double]$Midi, [double]$Amp) {
    $f = MidiToFreq $Midi
    $s0 = [int]([Math]::Round($StartSec * $SR))
    $len = [int]([Math]::Round($DurSec * $SR))
    $n = $Buf.Length
    $twoPi = 2.0 * [Math]::PI
    for ($k = 0; $k -lt $len; $k++) {
        $idx = ($s0 + $k) % $n
        $t = $k / [double]$SR
        $atk = if ($t -lt 0.008) { $t / 0.008 } else { 1.0 }
        $env = $atk * [Math]::Exp(-$t * 4.2) * (1.0 - ($k / [double]$len) * 0.25)
        $sig = [Math]::Sin($twoPi * $f * $t) * 0.72 + [Math]::Sin($twoPi * $f * 2.0 * $t) * 0.22 + [Math]::Sin($twoPi * $f * 3.0 * $t) * 0.06
        $Buf[$idx] += $sig * $env * $Amp
    }
}

function Add-FluteNote([double[]]$Buf, [double]$StartSec, [double]$DurSec, [double]$Midi, [double]$Amp) {
    $f = MidiToFreq $Midi
    $s0 = [int]([Math]::Round($StartSec * $SR))
    $len = [int]([Math]::Round($DurSec * $SR))
    $n = $Buf.Length
    $twoPi = 2.0 * [Math]::PI
    for ($k = 0; $k -lt $len; $k++) {
        $idx = ($s0 + $k) % $n
        $t = $k / [double]$SR
        $u = $k / [double]$len
        $atk = if ($t -lt 0.07) { $t / 0.07 } else { 1.0 }
        $rel = if ($u -gt 0.80) { (1.0 - $u) / 0.20 } else { 1.0 }
        $vib = 1.0 + 0.004 * [Math]::Sin($twoPi * 5.2 * $t) * [Math]::Min(1.0, $t * 2.0)
        $sig = [Math]::Sin($twoPi * $f * $vib * $t) * 0.85 + [Math]::Sin($twoPi * $f * 2.0 * $vib * $t) * 0.12
        $Buf[$idx] += $sig * $atk * $rel * $Amp
    }
}

function Add-PadChord([double[]]$Buf, [double]$StartSec, [double]$DurSec, [double[]]$Midis, [double]$Amp) {
    $s0 = [int]([Math]::Round($StartSec * $SR))
    $len = [int]([Math]::Round($DurSec * $SR))
    $n = $Buf.Length
    $twoPi = 2.0 * [Math]::PI
    $freqs = @()
    foreach ($m in $Midis) { $freqs += (MidiToFreq $m) }
    for ($k = 0; $k -lt $len; $k++) {
        $idx = ($s0 + $k) % $n
        $t = $k / [double]$SR
        $u = $k / [double]$len
        $env = [Math]::Sin([Math]::PI * $u)
        $env = [Math]::Pow($env, 0.55)
        $sum = 0.0
        foreach ($f in $freqs) {
            $sum += [Math]::Sin($twoPi * $f * $t)
        }
        $Buf[$idx] += ($sum / $freqs.Length) * $env * $Amp
    }
}

function Add-CelestaNote([double[]]$Buf, [double]$StartSec, [double]$DurSec, [double]$Midi, [double]$Amp) {
    $f = MidiToFreq $Midi
    $s0 = [int]([Math]::Round($StartSec * $SR))
    $len = [int]([Math]::Round($DurSec * $SR))
    $n = $Buf.Length
    $twoPi = 2.0 * [Math]::PI
    for ($k = 0; $k -lt $len; $k++) {
        $idx = ($s0 + $k) % $n
        $t = $k / [double]$SR
        $atk = if ($t -lt 0.004) { $t / 0.004 } else { 1.0 }
        $env = $atk * [Math]::Exp(-$t * 3.0)
        $sig = [Math]::Sin($twoPi * $f * $t) * 0.78 + [Math]::Sin($twoPi * $f * 4.0 * $t) * 0.14
        $Buf[$idx] += $sig * $env * $Amp
    }
}

function SoftLimit([double[]]$Buf, [double]$Scale = 0.85) {
    for ($i = 0; $i -lt $Buf.Length; $i++) {
        $Buf[$i] = [Math]::Tanh($Buf[$i] * $Scale) * 0.72
    }
}

# ==========================================================
# 1. bgm_title.wav — 24s Cosy Coastal Waltz (12 bars x 2.0s)
# ==========================================================
$totalSec = 24.0
$buf1 = New-Object double[] ($SR * [int]$totalSec)
$chords1 = @(
    @(50, 57, 61, 66), # Dmaj7
    @(49, 57, 61, 64), # A/C#
    @(47, 54, 57, 62), # Bm7
    @(43, 50, 54, 59), # Gmaj7
    @(50, 57, 62, 66), # D
    @(43, 50, 55, 59), # G
    @(40, 52, 55, 62), # Em7
    @(45, 52, 57, 62), # A7sus4
    @(50, 57, 62, 66), # D
    @(42, 49, 57, 61), # F#m7
    @(43, 50, 54, 59), # Gmaj7
    @(45, 52, 57, 61)  # A7
)
$mel1 = @(
    @(74, 0.0, 1.3), @(73, 1.33, 0.65),
    @(69, 2.0, 1.8),
    @(71, 4.0, 1.3), @(74, 5.33, 0.65),
    @(78, 6.0, 1.8),
    @(81, 8.0, 1.0), @(78, 9.0, 0.9),
    @(79, 10.0, 1.3), @(78, 11.33, 0.65),
    @(76, 12.0, 1.8),
    @(76, 14.0, 1.2), @(74, 15.33, 0.65),
    @(74, 16.0, 1.3), @(78, 17.33, 0.65),
    @(73, 18.0, 1.8),
    @(71, 20.0, 1.0), @(74, 21.0, 0.9),
    @(76, 22.0, 1.8)
)
for ($b = 0; $b -lt 12; $b++) {
    $t0 = $b * 2.0
    $ch = $chords1[$b]
    Add-PadChord $buf1 $t0 2.1 @($ch[0], $ch[1], $ch[2]) 0.15
    $arp = @($ch[0], $ch[1], $ch[2], $ch[3], $ch[2], $ch[1])
    for ($step = 0; $step -lt 6; $step++) {
        Add-HarpNote $buf1 ($t0 + $step * 0.3333) 0.95 $arp[$step] 0.16
    }
}
foreach ($n in $mel1) { Add-FluteNote $buf1 $n[1] $n[2] $n[0] 0.17 }
SoftLimit $buf1
Write-Wav (Join-Path $DirAudio "bgm_title.wav") $buf1 $SR
Write-Host "Composed bgm_title.wav"

# ==========================================================
# 2. bgm_brinewick_unrestored.wav — 24s Quiet Mist Lullaby (8 bars x 3.0s)
# ==========================================================
$buf2 = New-Object double[] ($SR * [int]$totalSec)
$chords2 = @(
    @(47, 54, 57, 62), # Bm7
    @(43, 50, 54, 59), # Gmaj7
    @(50, 57, 61, 66), # Dmaj7
    @(45, 52, 57, 61), # A7
    @(47, 54, 57, 62), # Bm7
    @(40, 47, 55, 62), # Em7
    @(43, 50, 54, 59), # Gmaj7
    @(45, 50, 57, 64)  # Asus4
)
$cel2 = @(
    @(74, 0.375, 1.4), @(78, 1.50, 1.4),
    @(79, 3.375, 1.4), @(78, 4.50, 1.4),
    @(73, 6.75, 1.6),  @(74, 9.75, 1.5),
    @(78, 12.375, 1.4), @(81, 13.50, 1.4),
    @(79, 15.75, 1.6), @(76, 18.75, 1.5),
    @(74, 21.375, 1.2), @(73, 22.50, 1.3)
)
for ($b = 0; $b -lt 8; $b++) {
    $t0 = $b * 3.0
    $ch = $chords2[$b]
    Add-PadChord $buf2 $t0 3.1 @($ch[0], $ch[1], $ch[2]) 0.14
    Add-HarpNote $buf2 ($t0 + 0.0)   1.6 $ch[0] 0.15
    Add-HarpNote $buf2 ($t0 + 0.75)  1.4 $ch[1] 0.12
    Add-HarpNote $buf2 ($t0 + 1.50)  1.4 $ch[2] 0.12
    Add-HarpNote $buf2 ($t0 + 2.25)  1.2 $ch[3] 0.11
}
foreach ($n in $cel2) { Add-CelestaNote $buf2 $n[1] $n[2] $n[0] 0.14 }
SoftLimit $buf2
Write-Wav (Join-Path $DirAudio "bgm_brinewick_unrestored.wav") $buf2 $SR
Write-Host "Composed bgm_brinewick_unrestored.wav"

# ==========================================================
# 3. bgm_brinewick_restored.wav — 24s Sunlit Harbour Morning (10 bars x 2.4s)
# ==========================================================
$buf3 = New-Object double[] ($SR * [int]$totalSec)
$chords3 = @(
    @(50, 57, 62, 66), # D
    @(45, 52, 57, 61), # A
    @(47, 54, 59, 62), # Bm
    @(43, 50, 55, 59), # G
    @(50, 57, 62, 66), # D
    @(43, 50, 55, 59), # G
    @(45, 52, 57, 64), # A
    @(50, 57, 62, 66), # D
    @(47, 55, 59, 62), # G/B
    @(45, 52, 57, 61)  # A7
)
$mel3 = @(
    @(74, 0.0, 0.55), @(76, 0.6, 0.55), @(78, 1.2, 1.1),
    @(81, 2.4, 0.85), @(78, 3.3, 0.85), @(76, 4.2, 0.55),
    @(74, 4.8, 1.1),  @(71, 6.0, 1.1),
    @(79, 7.2, 0.85), @(78, 8.1, 0.85), @(74, 9.0, 0.55),
    @(78, 9.6, 1.7),
    @(79, 12.0, 0.55), @(81, 12.6, 0.55), @(83, 13.2, 1.1),
    @(81, 14.4, 1.1),  @(76, 15.6, 1.1),
    @(78, 16.8, 0.85), @(81, 17.7, 0.85), @(78, 18.6, 0.55),
    @(79, 19.2, 1.1),  @(74, 20.4, 1.1),
    @(76, 21.6, 1.1),  @(73, 22.8, 1.1)
)
for ($b = 0; $b -lt 10; $b++) {
    $t0 = $b * 2.4
    $ch = $chords3[$b]
    Add-PadChord $buf3 $t0 2.5 @($ch[0], $ch[1], $ch[2]) 0.14
    $pat = @($ch[0], $ch[2], $ch[1], $ch[3], $ch[0], $ch[2], $ch[1], $ch[3])
    for ($st = 0; $st -lt 8; $st++) {
        Add-HarpNote $buf3 ($t0 + $st * 0.3) 0.75 $pat[$st] 0.16
    }
    if ($b % 2 -eq 0) {
        Add-CelestaNote $buf3 ($t0 + 1.8) 0.9 ($ch[3] + 12) 0.09
    }
}
foreach ($n in $mel3) { Add-FluteNote $buf3 $n[1] $n[2] $n[0] 0.18 }
SoftLimit $buf3
Write-Wav (Join-Path $DirAudio "bgm_brinewick_restored.wav") $buf3 $SR
Write-Host "Composed bgm_brinewick_restored.wav"
