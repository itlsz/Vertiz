# Dibuja el icono de Vertiz (una V en una ficha de tablero) para Windows, macOS y Android.
Add-Type -AssemblyName System.Drawing
$raiz = Split-Path $PSScriptRoot

function New-Icono([int]$lado) {
    $img = [Drawing.Bitmap]::new($lado, $lado)
    $g = [Drawing.Graphics]::FromImage($img)
    $g.SmoothingMode = 'AntiAlias'
    $g.ScaleTransform($lado / 72, $lado / 72)

    $ficha = [Drawing.Drawing2D.GraphicsPath]::new()
    foreach ($esquina in @((2, 2, 180), (46, 2, 270), (46, 46, 0), (2, 46, 90))) {
        $ficha.AddArc($esquina[0], $esquina[1], 24, 24, $esquina[2], 90)
    }
    $ficha.CloseFigure()
    $g.FillPath([Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(255, 34, 34, 34)), $ficha)

    $trazo = [Drawing.Pen]::new([Drawing.Color]::FromArgb(255, 255, 176, 0), 10)
    $trazo.LineJoin = 'Round'
    $puntos = [Drawing.PointF[]]@([Drawing.PointF]::new(18, 18), [Drawing.PointF]::new(36, 54), [Drawing.PointF]::new(54, 18))
    $g.DrawLines($trazo, $puntos)
    $g.FillRectangle([Drawing.Brushes]::Black, 2, 34.6, 68, 2.8)
    $g.Dispose()

    $memoria = [IO.MemoryStream]::new()
    $img.Save($memoria, [Drawing.Imaging.ImageFormat]::Png)
    $img.Dispose()
    , $memoria.ToArray()
}

# Android: un PNG por densidad de pantalla.
$densidades = [ordered]@{ mdpi = 48; hdpi = 72; xhdpi = 96; xxhdpi = 144; xxxhdpi = 192 }
foreach ($d in $densidades.Keys) {
    [IO.File]::WriteAllBytes("$raiz\android\app\src\main\res\mipmap-$d\ic_launcher.png", (New-Icono $densidades[$d]))
}

# macOS: un PNG por tamaño.
foreach ($lado in 16, 32, 64, 128, 256, 512, 1024) {
    [IO.File]::WriteAllBytes("$raiz\macos\Runner\Assets.xcassets\AppIcon.appiconset\app_icon_$lado.png", (New-Icono $lado))
}

# Windows: un .ico con varios PNG dentro.
$lados = 16, 24, 32, 48, 64, 128, 256
$imagenes = foreach ($lado in $lados) { , (New-Icono $lado) }
$salida = [IO.MemoryStream]::new()
$w = [IO.BinaryWriter]::new($salida)
$w.Write([uint16]0); $w.Write([uint16]1); $w.Write([uint16]$lados.Count)
$desde = 6 + 16 * $lados.Count
for ($i = 0; $i -lt $lados.Count; $i++) {
    $w.Write([byte]($lados[$i] % 256)); $w.Write([byte]($lados[$i] % 256))
    $w.Write([byte]0); $w.Write([byte]0); $w.Write([uint16]1); $w.Write([uint16]32)
    $w.Write([uint32]$imagenes[$i].Length); $w.Write([uint32]$desde)
    $desde += $imagenes[$i].Length
}
foreach ($png in $imagenes) { $w.Write($png) }
$w.Flush()
[IO.File]::WriteAllBytes("$raiz\windows\runner\resources\app_icon.ico", $salida.ToArray())
