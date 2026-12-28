# Dibuja la demostración animada del README (docs/demo.svg). Ejecutar desde cualquier carpeta.
$docs = Join-Path (Split-Path $PSScriptRoot) 'docs'
New-Item -ItemType Directory -Force $docs | Out-Null
$inv = [Globalization.CultureInfo]::InvariantCulture

# Demostración animada: el enlace se pega, el láser lo lee y salen las calidades. Ciclo de 9 s.
function New-Fade($from, $inner) {
  $a = ($from / 9).ToString('0.000', $inv); $b = ($from / 9 + 0.04).ToString('0.000', $inv)
  "<g opacity='0'><animate attributeName='opacity' values='0;0;1;1;0' keyTimes='0;$a;$b;0.96;1' dur='9s' repeatCount='indefinite'/>$inner</g>"
}
$q = @(@('1080p', 'Full HD', '84 MB', 1.0), @('720p', 'HD', '45 MB', 0.54), @('480p', 'Normal', '27 MB', 0.32), @('MP3', 'Solo audio', '5 MB', 0.07))
$list = @(); $i = 0
foreach ($row in $q) {
  $y = 118 + $i * 62
  $fill = if ($i -eq 0) { '#FFB000' } else { '#F1E8D2' }
  $bar = [int](215 * $row[3])
  $inner = "<rect x='470' y='$y' width='426' height='52' rx='10' fill='$fill'/>" +
    "<line x1='800' y1='$($y + 6)' x2='800' y2='$($y + 46)' stroke='#1C1710' stroke-width='2' stroke-dasharray='4 5'/>" +
    "<circle cx='800' cy='$y' r='7' fill='#111'/><circle cx='800' cy='$($y + 52)' r='7' fill='#111'/>" +
    "<text x='488' y='$($y + 34)' font-size='22' fill='#1C1710'>$($row[0])</text>" +
    "<text x='566' y='$($y + 23)' font-size='13' fill='#1C1710'>$($row[1])</text>" +
    "<rect x='566' y='$($y + 33)' width='215' height='6' rx='3' fill='#1C1710' opacity='.15'/>" +
    "<rect x='566' y='$($y + 33)' width='$bar' height='6' rx='3' fill='#1C1710'/>" +
    "<text x='848' y='$($y + 32)' font-size='15' fill='#1C1710' text-anchor='middle'>$($row[2])</text>"
  $list += New-Fade (3.4 + $i * 0.25) $inner
  $i++
}
@"
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 920 390" role="img" aria-label="Demostración: se pega el enlace, se escanea y aparecen las calidades con su peso.">
<style>text{font-family:Consolas,Menlo,monospace;font-weight:700}</style>
<rect width="920" height="390" rx="18" fill="#1A1A1A"/>
<rect x="24" y="22" width="872" height="72" rx="10" fill="#F1E8D2"/>
<rect x="790" y="22" width="106" height="72" rx="10" fill="#FFB000"/>
<line x1="790" y1="30" x2="790" y2="86" stroke="#1C1710" stroke-width="2" stroke-dasharray="4 5"/>
<circle cx="790" cy="22" r="8" fill="#1A1A1A"/><circle cx="790" cy="94" r="8" fill="#1A1A1A"/>
<text x="42" y="46" font-size="12" fill="#6F6248">DESTINO DEL ENLACE</text>
<text x="843" y="64" font-size="15" fill="#1C1710" text-anchor="middle">PEGAR</text>
$(New-Fade 0.8 "<text x='42' y='76' font-size='19' fill='#1C1710'>youtube.com/watch?v=tu-video</text>")
<rect x="40" y="28" width="4" height="60" fill="#E0301E" opacity="0">
<animate attributeName="opacity" values="0;0;1;1;0;0" keyTimes="0;0.15;0.16;0.36;0.37;1" dur="9s" repeatCount="indefinite"/>
<animate attributeName="x" values="40;40;760;40;40" keyTimes="0;0.16;0.26;0.36;1" dur="9s" repeatCount="indefinite"/>
</rect>
<rect x="24" y="118" width="426" height="180" rx="10" fill="#111"/>
$(New-Fade 3.0 "<rect x='24' y='118' width='426' height='180' rx='10' fill='#2B3A55'/><circle cx='360' cy='170' r='26' fill='#FFB000'/><path d='M24 298 L150 190 L240 260 L310 215 L450 298 Z' fill='#141C2B'/><rect x='392' y='268' width='48' height='20' fill='#111'/><text x='416' y='283' font-size='12' fill='#F5F5F0' text-anchor='middle'>3:45</text>")
<rect x="24" y="312" width="426" height="54" rx="10" fill="#FFB000"/>
<circle cx="24" cy="339" r="9" fill="#1A1A1A"/><circle cx="450" cy="339" r="9" fill="#1A1A1A"/>
<text x="237" y="346" font-size="19" fill="#111" text-anchor="middle">DESCARGAR</text>
$($list -join "`n")
</svg>
"@ | Set-Content (Join-Path $docs 'demo.svg') -Encoding utf8
