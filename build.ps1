param([string]$Zig='zig')
$ErrorActionPreference='Stop'
$build = Join-Path $PSScriptRoot 'build'
New-Item $build -ItemType Directory -Force | Out-Null
& $Zig cc -target x86-windows-gnu -O2 -Wall -shared "$PSScriptRoot\src\local-coop.c" -o "$build\local-coop.dll" -lxinput1_3 -luser32
if ($LASTEXITCODE) {throw 'Compilation failed'}
Copy-Item "$PSScriptRoot\src\plugin.toml" "$build\plugin.toml" -Force
