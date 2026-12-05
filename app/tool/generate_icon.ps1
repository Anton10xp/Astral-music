# Rasteriza a mesma geometria vetorial de AstralMark para launchers anteriores ao Android 8.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$resourceRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../android/app/src/main/res'))
$densities = @{ 'mdpi' = 48; 'hdpi' = 72; 'xhdpi' = 96; 'xxhdpi' = 144; 'xxxhdpi' = 192 }
foreach ($density in $densities.Keys) {
    $pixels = $densities[$density]
    $bitmap = [System.Drawing.Bitmap]::new($pixels, $pixels)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $graphics.ScaleTransform($pixels / 100.0, $pixels / 100.0)
    $gradient = [System.Drawing.Drawing2D.LinearGradientBrush]::new(
        [System.Drawing.Rectangle]::new(0, 0, 100, 100),
        [System.Drawing.ColorTranslator]::FromHtml('#642BBB'),
        [System.Drawing.ColorTranslator]::FromHtml('#0B153C'), 45.0)
    $graphics.FillRectangle($gradient, 0, 0, 100, 100)
    $orbit = [System.Drawing.Drawing2D.GraphicsPath]::new()
    $orbit.AddBezier(19, 66, 9, 49, 80, 27, 84, 41)
    $orbit.AddBezier(84, 41, 91, 56, 26, 82, 19, 66)
    $orbitPen = [System.Drawing.Pen]::new([System.Drawing.ColorTranslator]::FromHtml('#B9A2FF'), 3.8)
    $graphics.DrawPath($orbitPen, $orbit)
    $letter = [System.Drawing.Drawing2D.GraphicsPath]::new()
    $letter.AddLine(32, 70, 49, 29)
    # Bézier cúbica equivalente à curva quadrática Q50,27 52,30.
    $letter.AddBezier(49, 29, 49.6667, 27.6667, 50.6667, 28, 52, 30)
    $letter.AddLine(52, 30, 70, 70)
    $letter.StartFigure()
    $letter.AddLine(40, 54, 60, 54)
    $letterPen = [System.Drawing.Pen]::new([System.Drawing.Color]::White, 6)
    $letterPen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
    $letterPen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
    $letterPen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
    $graphics.DrawPath($letterPen, $letter)
    $star = [System.Drawing.SolidBrush]::new([System.Drawing.ColorTranslator]::FromHtml('#A6D8FF'))
    $graphics.FillEllipse($star, 77, 45, 6, 6)
    $destination = Join-Path $resourceRoot "mipmap-$density/ic_launcher.png"
    $bitmap.Save($destination, [System.Drawing.Imaging.ImageFormat]::Png)
    $star.Dispose(); $letterPen.Dispose(); $letter.Dispose(); $orbitPen.Dispose(); $orbit.Dispose()
    $gradient.Dispose(); $graphics.Dispose(); $bitmap.Dispose()
}
