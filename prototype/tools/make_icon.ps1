$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$Proto = Resolve-Path (Join-Path $PSScriptRoot "..")
$BgPath = Join-Path $Proto "assets\backdrops\brinewick_dawn.png"
$OutPath = Join-Path $Proto "assets\icon.png"

$sz = 512
$bmp = New-Object System.Drawing.Bitmap($sz, $sz, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality

$bg = [System.Drawing.Bitmap]::FromFile($BgPath)
# Focus slightly lower-right of center to frame Wren, Ember, and Brinewick Lighthouse cleanly
$crop = [int]([Math]::Min($bg.Width, $bg.Height) * 0.88)
$cx = [int](($bg.Width - $crop) * 0.54)
$cy = [int](($bg.Height - $crop) * 0.72)
$g.DrawImage($bg, (New-Object System.Drawing.Rectangle(0, 0, $sz, $sz)), (New-Object System.Drawing.Rectangle($cx, $cy, $crop, $crop)), [System.Drawing.GraphicsUnit]::Pixel)
$bg.Dispose()

# Warm storybook parchment border frame
$penOuter = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(245, 240, 228, 198), 24)
$g.DrawRectangle($penOuter, 12, 12, ($sz - 24), ($sz - 24))
$penInner = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(230, 124, 84, 46), 6)
$g.DrawRectangle($penInner, 26, 26, ($sz - 52), ($sz - 52))
$penOuter.Dispose()
$penInner.Dispose()

$g.Dispose()
$bmp.Save($OutPath, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host "Generated 512x512 icon: $OutPath"
