param([Parameter(Mandatory)][string]$GameRoot)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\coop-lib.ps1"
if (Get-Process bio4 -ErrorAction Ignore) {throw 'Close both copies of RE4 first'}
$root = (Resolve-Path -LiteralPath $GameRoot).Path
$base = Join-Path $root 'BIO4'
if (!(Test-Path -LiteralPath "$base\input.ini")) {throw 'Missing BIO4 input.ini'}
$utf8 = New-Object System.Text.UTF8Encoding($false)
$files = @{}
foreach ($name in 'CoopP1','CoopP2') {
    $dir = "$root\$name"
    foreach ($path in @("$dir\bio4.exe","$dir\plugins\input-hooks\input-hooks.dll","$dir\plugins\re4net\re4net.dll","$PSScriptRoot\build\local-coop.dll","$PSScriptRoot\build\plugin.toml")) {
        if (!(Test-Path -LiteralPath $path -PathType Leaf)) {throw "Missing $path"}
    }
    $qol = "$dir\plugins\bio4-tweaks\bio4-qol\bio4-qol.toml"
    $data = $base
    $files[$qol] = Set-DataPath ([IO.File]::ReadAllText($qol)) $data
}
foreach ($qol in $files.Keys) {
    if (!(Test-Path -LiteralPath "$qol.pre-localcoop")) {Copy-Item -LiteralPath $qol -Destination "$qol.pre-localcoop"}
    [IO.File]::WriteAllText($qol,$files[$qol],$utf8)
}
foreach ($name in 'CoopP1','CoopP2') {
    $dest = "$root\$name\plugins\local-coop"
    New-Item -ItemType Directory -Force -Path $dest | Out-Null
    foreach ($file in 'local-coop.dll','plugin.toml') {
        Copy-Item -LiteralPath "$PSScriptRoot\build\$file" -Destination $dest -Force
    }
}
Write-Host 'Local controls installed. CoopP2 = keyboard, CoopP1 = controller.'
