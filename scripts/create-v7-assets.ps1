$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot

# Draw the original Nova Maps mark with paths and system-independent colors.
Add-Type -AssemblyName System.Drawing
$image = [Drawing.Bitmap]::new(1024, 1024, [Drawing.Imaging.PixelFormat]::Format24bppRgb)
$graphics = [Drawing.Graphics]::FromImage($image)
$graphics.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::AntiAlias
$field = [Drawing.Rectangle]::new(0, 0, 1024, 1024)
$background = [Drawing.Drawing2D.LinearGradientBrush]::new(
    $field, [Drawing.ColorTranslator]::FromHtml('#062F33'),
    [Drawing.ColorTranslator]::FromHtml('#08766C'), [single] 35
)
$graphics.FillRectangle($background, $field)
$background.Dispose()

$contour = [Drawing.Pen]::new([Drawing.Color]::FromArgb(34, 178, 243, 224), 3)
foreach ($radius in 285, 340, 400) {
    $graphics.DrawEllipse($contour, 512 - $radius, 519 - $radius, 2 * $radius, 2 * $radius)
}
$contour.Dispose()

$route = [Drawing.Drawing2D.GraphicsPath]::new()
$route.AddBezier(275, 742, 351, 638, 412, 686, 467, 571)
$route.AddBezier(467, 571, 522, 456, 571, 451, 663, 350)

$shadow = [Drawing.Pen]::new([Drawing.Color]::FromArgb(80, 2, 31, 35), 84)
$shadow.StartCap = $shadow.EndCap = [Drawing.Drawing2D.LineCap]::Round
$graphics.DrawPath($shadow, $route)
$shadow.Dispose()

$pathPen = [Drawing.Pen]::new([Drawing.ColorTranslator]::FromHtml('#63E1C5'), 54)
$pathPen.StartCap = $pathPen.EndCap = [Drawing.Drawing2D.LineCap]::Round
$graphics.DrawPath($pathPen, $route)
$pathPen.Dispose()
$route.Dispose()

$arrow = [Drawing.Drawing2D.GraphicsPath]::new()
$arrow.AddPolygon([Drawing.Point[]] @(
    [Drawing.Point]::new(752, 237),
    [Drawing.Point]::new(700, 462),
    [Drawing.Point]::new(650, 388),
    [Drawing.Point]::new(562, 361)
))
$white = [Drawing.SolidBrush]::new([Drawing.ColorTranslator]::FromHtml('#F1FFF9'))
$graphics.FillPath($white, $arrow)
$graphics.FillEllipse($white, 246, 713, 58, 58)
$white.Dispose()
$arrow.Dispose()

$icon = Join-Path $repo 'Resources/Assets.xcassets/AppIcon.appiconset/NovaIcon.png'
$image.Save($icon, [Drawing.Imaging.ImageFormat]::Png)
$graphics.Dispose()
$image.Dispose()

# Synthesize a short two-note cue using only oscillators and amplitude envelopes.
$sound = Join-Path $repo 'Resources/RoadSpeedWarning.wav'
$rate = 32000
$length = 0.27
$samples = [int] ($rate * $length)
$writer = [IO.BinaryWriter]::new([IO.File]::Open($sound, [IO.FileMode]::Create))
try {
    $ascii = [Text.Encoding]::ASCII
    $writer.Write($ascii.GetBytes('RIFF'))
    $writer.Write([int] (36 + 2 * $samples))
    $writer.Write($ascii.GetBytes('WAVEfmt '))
    $writer.Write([int] 16)
    $writer.Write([int16] 1)
    $writer.Write([int16] 1)
    $writer.Write([int] $rate)
    $writer.Write([int] ($rate * 2))
    $writer.Write([int16] 2)
    $writer.Write([int16] 16)
    $writer.Write($ascii.GetBytes('data'))
    $writer.Write([int] (2 * $samples))

    for ($index = 0; $index -lt $samples; $index++) {
        $time = $index / $rate
        $start = if ($time -lt 0.135) { 0 } else { 0.135 }
        $frequency = if ($start -eq 0) { 854 } else { 1186 }
        $elapsed = $time - $start
        $envelope = [Math]::Max(0, [Math]::Min(1, [Math]::Min($elapsed / 0.012, (0.126 - $elapsed) / 0.026)))
        $phase = 2 * [Math]::PI * $frequency * $elapsed
        $amplitude = 0.32 * $envelope * ([Math]::Sin($phase) + 0.12 * [Math]::Sin(2 * $phase))
        $writer.Write([int16] [Math]::Round($amplitude * 32767))
    }
} finally {
    $writer.Dispose()
}
