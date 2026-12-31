$ErrorActionPreference='Stop'
$root = Split-Path $PSScriptRoot -Parent
. "$root\coop-lib.ps1"
$sample = @"
[misc.local_saves]
enabled = false
directory = 'save'
[misc.game_directory]
enabled = false
# Alternate game data directory
directory = 'BIO4'
"@
$path = 'D:\Test Game\BIO4'
$out = Set-DataPath $sample $path
if (!$out.Contains("directory = '$path'") -or !$out.Contains("directory = 'save'") -or !$out.Contains('enabled = true')) {throw 'TOML update failed'}
if ((Set-DataPath $out $path) -cne $out) {throw 'Not idempotent'}
foreach ($invalid in @("bad'path",('a'*101))) {
    $rejected=$false
    try {Set-DataPath $sample $invalid | Out-Null} catch {$rejected=$true}
    if (!$rejected) {throw 'Invalid path was accepted'}
}
function Assert-Rect($r,$folder,$x,$y,$w,$h) {
    if ($r.Folder -ne $folder -or $r.X -ne $x -or $r.Y -ne $y -or $r.W -ne $w -or $r.H -ne $h) {
        throw "Layout mismatch: got $($r.Folder) $($r.X),$($r.Y) $($r.W)x$($r.H), expected $folder $x,$y ${w}x$h"
    }
}
$fhd = [pscustomobject]@{X=0;Y=0;W=1920;H=1080}
$left = [pscustomobject]@{X=-2560;Y=0;W=2560;H=1440}
$l = Get-CoopLayout 'Apilada' @($fhd)
Assert-Rect $l[0] 'CoopP2' 0 0 1920 540; Assert-Rect $l[1] 'CoopP1' 0 540 1920 540
$l = Get-CoopLayout 'Lado' @($fhd)
Assert-Rect $l[0] 'CoopP2' 0 270 960 540; Assert-Rect $l[1] 'CoopP1' 960 270 960 540
$l = Get-CoopLayout 'Ventana' @($fhd)
Assert-Rect $l[0] 'CoopP2' 160 240 800 600; Assert-Rect $l[1] 'CoopP1' 960 240 800 600
$l = Get-CoopLayout 'DosMonitores' @($fhd,$left)
Assert-Rect $l[0] 'CoopP2' -2560 0 2560 1440; Assert-Rect $l[1] 'CoopP1' 0 0 1920 1080
$l = Get-CoopLayout 'Apilada' @($fhd,$left) 1 $true
Assert-Rect $l[0] 'CoopP2' -2560 720 2560 720; Assert-Rect $l[1] 'CoopP1' -2560 0 2560 720
foreach ($bad in @({Get-CoopLayout 'DosMonitores' @($fhd)},{Get-CoopLayout 'Apilada' @($fhd) 3})) {
    $rejected=$false
    try {& $bad | Out-Null} catch {$rejected=$true}
    if (!$rejected) {throw 'Invalid layout was accepted'}
}
$audioSample = @"
[audio.volume]
enabled = false
# Master volume
master = 100
# Music volume
bgm = 100
# Sound effects volume
se = 100
# Cutscene volume
cutscene = 100
[visual.laser_color]
enabled = false
"@
$a = Set-CoopAudio $audioSample 'Separado'
if (!$a.Contains('enabled = true') -or !$a.Contains('bgm = 0') -or !$a.Contains('cutscene = 0') -or !$a.Contains('se = 100') -or !$a.Contains('master = 100')) {throw 'Audio Separado failed'}
if (!$a.Contains("[visual.laser_color]`nenabled = false") -and !$a.Contains("[visual.laser_color]`r`nenabled = false")) {throw 'Audio touched another section'}
$a = Set-CoopAudio $a 'SoloAnfitrion'
if (!$a.Contains('master = 0') -or !$a.Contains('bgm = 100')) {throw 'Audio SoloAnfitrion failed'}
if ((Set-CoopAudio $a 'Ambos') -cne (Set-CoopAudio $audioSample 'Ambos')) {throw 'Audio Ambos not reversible'}
foreach ($script in Get-ChildItem "$root\*.ps1") {
    $parseErrors=$null
    [void][Management.Automation.Language.Parser]::ParseFile($script.FullName,[ref]$null,[ref]$parseErrors)
    if ($parseErrors) {throw $parseErrors[0]}
}
$dll=[IO.File]::ReadAllBytes("$root\build\local-coop.dll")
$pe=[BitConverter]::ToInt32($dll,60)
if ([BitConverter]::ToUInt16($dll,$pe+4) -ne 0x14c) {throw 'Expected Win32 x86'}
Write-Host 'PASS: settings, paths, layouts, syntax and x86 plugin'
