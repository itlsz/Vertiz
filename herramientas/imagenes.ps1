# Dibuja las imágenes del README en docs/. Ejecutar desde cualquier carpeta.
$docs = Join-Path (Split-Path $PSScriptRoot) 'docs'
New-Item -ItemType Directory -Force $docs | Out-Null
$inv = [Globalization.CultureInfo]::InvariantCulture

# Fichas de estación: cada letra gira una vez y se asienta.
function New-Flaps($text, $x, $y, $w, $color, $delay) {
  $h = [int]($w * 1.45); $i = 0
  foreach ($c in $text.ToCharArray()) {
    $px = $x + $i * ($w + 4)
    $d = ($delay + $i * 0.07).ToString('0.00', $inv)
    "<g><rect x='$px' y='$y' width='$w' height='$h' rx='4' fill='#242424'/>"
    if ($c -ne ' ') {
      "<text class='f' style='animation-delay:${d}s' x='$($px + $w / 2)' y='$($y + [int]($h * 0.7))' font-size='$([int]($w * 1.0))' fill='$color'>$c</text>"
    }
    "<rect x='$px' y='$($y + [int]($h / 2))' width='$w' height='2' fill='#111'/></g>"
    $i++
  }
}

$style = @"
<style>
text{font-family:Consolas,Menlo,monospace;font-weight:700}
.f{text-anchor:middle;transform-box:fill-box;transform-origin:center;animation:giro .5s ease-out backwards}
@keyframes giro{0%{transform:scaleY(0)}60%{transform:scaleY(1.15)}}
@media (prefers-reduced-motion:reduce){.f{animation:none}}
</style>
"@

$rows = @(
  @('VIDEO', 'HASTA 4K', '#6FD6FF'),
  @('AUDIO', 'MP3  FLAC', '#6FD6FF'),
  @('RECORTE', 'A TU MEDIDA', '#F5F5F0')
)
$board = @()
$r = 0
foreach ($row in $rows) {
  $y = 232 + $r * 44
  $board += New-Flaps $row[0] 60 $y 22 '#F5F5F0' (0.5 + $r * 0.25)
  $board += New-Flaps $row[1] 300 $y 22 $row[2] (0.6 + $r * 0.25)
  $board += "<text x='860' y='$($y + 23)' font-size='18' fill='#FFB000' text-anchor='end'>A BORDO</text>"
  $r++
}

@"
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 920 384" role="img" aria-label="Vertiz. Video y audio, en tu equipo.">
$style
<rect width="920" height="384" rx="18" fill="#111"/>
$(New-Flaps 'VERTIZ' 60 40 62 '#FFB000' 0)
<text x="62" y="186" font-size="24" fill="#F5F5F0">Video y audio, en tu equipo.</text>
<line x1="60" y1="212" x2="860" y2="212" stroke="#444" stroke-width="2" stroke-dasharray="8 8"/>
$($board -join "`n")
</svg>
"@ | Set-Content (Join-Path $docs 'portada.svg') -Encoding utf8

# Tres boletos: los tres pasos.
$steps = @(
  @('1', 'PEGA', 'el enlace en el boleto'),
  @('2', 'ELIGE', 'calidad y extras'),
  @('3', 'DESCARGA', 'queda en tu equipo')
)
$tickets = @()
$i = 0
foreach ($s in $steps) {
  $x = 4 + $i * 308
  $tickets += "<rect x='$x' y='4' width='296' height='112' rx='12' fill='#F1E8D2'/>"
  $tickets += "<rect x='$x' y='4' width='70' height='112' rx='12' fill='#FFB000'/>"
  $tickets += "<line x1='$($x + 70)' y1='14' x2='$($x + 70)' y2='106' stroke='#1C1710' stroke-width='2' stroke-dasharray='5 6'/>"
  $tickets += "<circle cx='$($x + 70)' cy='4' r='9' fill='#111'/><circle cx='$($x + 70)' cy='116' r='9' fill='#111'/>"
  $tickets += "<text x='$($x + 35)' y='74' font-size='40' fill='#1C1710' text-anchor='middle'>$($s[0])</text>"
  $tickets += "<text x='$($x + 86)' y='56' font-size='24' fill='#1C1710'>$($s[1])</text>"
  $tickets += "<text x='$($x + 86)' y='84' font-size='13' fill='#1C1710' style='font-weight:400'>$($s[2])</text>"
  $i++
}
@"
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 920 120" role="img" aria-label="Pega el enlace, elige la calidad y descarga.">
$style
<rect width="920" height="120" rx="14" fill="#111"/>
$($tickets -join "`n")
</svg>
"@ | Set-Content (Join-Path $docs 'pasos.svg') -Encoding utf8
