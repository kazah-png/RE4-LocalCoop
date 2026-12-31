param(
    [ValidateSet('Auto','Stacked','SideBySide','DualMonitor','Windowed')][string]$Layout='Auto',
    [switch]$Split,
    [int]$Monitor=0,
    [switch]$Swap,
    [switch]$KeepTaskbar,
    [ValidateSet('Effects','Muted','Full')][string]$Audio='Effects',
    [switch]$Check,
    [string]$GameRoot=$env:RE4_GAME_ROOT
)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\coop-lib.ps1"
if (!$GameRoot) { throw 'Set RE4_GAME_ROOT or pass -GameRoot' }
$root=(Resolve-Path -LiteralPath $GameRoot).Path
$cfg="$env:USERPROFILE\Documents\My Games\Capcom\RE4\config.ini"
$env:SteamAppId='254700';$env:SteamGameId='254700'

function Set-Re4Frame($dir,$x,$y) {
    $f="$dir\plugins\bio4-tweaks\bio4-qol\bio4-qol.toml"
    $s=[IO.File]::ReadAllText($f)
    $s=$s -replace '(\[window.frame\]\s*enabled = )false','${1}true'
    $s=$s -replace 'borderless = false','borderless = true'
    $s=$s -replace 'fill_monitor = true','fill_monitor = false'
    $s=$s -replace 'use_position = false','use_position = true'
    $s=$s -replace 'remember_position = true','remember_position = false'
    $s=$s -replace 'position_x = -?\d+', "position_x = $x"
    $s=$s -replace 'position_y = -?\d+', "position_y = $y"
    [IO.File]::WriteAllText($f,$s)
}

Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public static class Re4Native {
    [DllImport("xinput1_4.dll")]
    static extern uint XInputGetCapabilities(uint index, uint flags, IntPtr caps);
    public static int PadCount() {
        IntPtr caps = Marshal.AllocHGlobal(64);
        try {
            int n=0;
            for(uint i=0;i<4;i++) if(XInputGetCapabilities(i,0,caps)==0) n++;
            return n;
        } finally { Marshal.FreeHGlobal(caps); }
    }

    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
    [StructLayout(LayoutKind.Sequential)] struct MONITORINFO { public int cbSize; public RECT rcMonitor; public RECT rcWork; public uint dwFlags; }
    delegate bool MonitorEnum(IntPtr h, IntPtr dc, ref RECT r, IntPtr data);
    [DllImport("user32.dll")] static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] static extern bool EnumDisplayMonitors(IntPtr dc, IntPtr clip, MonitorEnum cb, IntPtr data);
    [DllImport("user32.dll")] static extern bool GetMonitorInfo(IntPtr h, ref MONITORINFO mi);

    // Each entry: X, Y, W, H, workX, workY, workW, workH, primary (1/0). Physical pixels.
    public static int[][] Monitors() {
        SetProcessDPIAware();
        var list = new List<int[]>();
        EnumDisplayMonitors(IntPtr.Zero, IntPtr.Zero, delegate(IntPtr h, IntPtr dc, ref RECT r, IntPtr d) {
            var mi = new MONITORINFO(); mi.cbSize = Marshal.SizeOf(typeof(MONITORINFO));
            if (GetMonitorInfo(h, ref mi)) list.Add(new int[] {
                mi.rcMonitor.L, mi.rcMonitor.T, mi.rcMonitor.R - mi.rcMonitor.L, mi.rcMonitor.B - mi.rcMonitor.T,
                mi.rcWork.L, mi.rcWork.T, mi.rcWork.R - mi.rcWork.L, mi.rcWork.B - mi.rcWork.T,
                (int)(mi.dwFlags & 1) });
            return true;
        }, IntPtr.Zero);
        return list.ToArray();
    }
}
'@

# Monitor 0 is the primary one, the rest are ordered left to right.
$screens = @([Re4Native]::Monitors() | ForEach-Object {
    if ($KeepTaskbar) { [pscustomobject]@{X=$_[4];Y=$_[5];W=$_[6];H=$_[7];Primary=$_[8]} }
    else { [pscustomobject]@{X=$_[0];Y=$_[1];W=$_[2];H=$_[3];Primary=$_[8]} }
} | Sort-Object @{Expression='Primary';Descending=$true},X,Y)
for ($i=0; $i -lt $screens.Count; $i++) {
    $m=$screens[$i]; $p=''; if ($m.Primary) {$p=' (primary)'}
    Write-Host ("Monitor {0}: {1}x{2} at {3},{4}{5}" -f $i,$m.W,$m.H,$m.X,$m.Y,$p)
}
if ($Split -and $Layout -eq 'Auto') { $Layout='Stacked' }
if ($Layout -eq 'Auto') { if ($screens.Count -ge 2) {$Layout='DualMonitor'} else {$Layout='Stacked'} }
$windows = Get-CoopLayout $Layout $screens $Monitor ([bool]$Swap)
Write-Host "Layout: $Layout   Audio: $Audio"
foreach ($w in $windows) {
    $dev='controller'; if ($w.Folder -eq 'CoopP2') {$dev='keyboard'}
    Write-Host ("  {0} ({1}): {2}x{3} at {4},{5}" -f $w.Folder,$dev,$w.W,$w.H,$w.X,$w.Y)
}

$backup="$cfg.before-coop"
foreach($old in @($backup,"$cfg.antes-coop")){ if(Test-Path $old){throw "A config.ini backup is waiting to be restored at $old. Check config.ini before continuing."} }
if(!(Get-Process steam -ErrorAction Ignore)){throw 'Start Steam with the account that owns the game.'}
foreach($w in $windows){
    $d="$root\$($w.Folder)"
    foreach($f in @('bio4.exe','plugins\local-coop\local-coop.dll','plugins\re4net\re4net.dll','plugins\bio4-tweaks\bio4-fixes\bio4-fixes.toml','plugins\bio4-tweaks\bio4-qol\bio4-qol.toml')){
        if(!(Test-Path "$d\$f")){throw "Missing $d\$f"}
    }
}
if([Re4Native]::PadCount() -eq 0){Write-Warning "No XInput controller found. The menus will open, but you cannot test two players."}else{Write-Host "XInput controller found"}
if($Check){Write-Host 'All files found';return}
if(Get-Process bio4 -ErrorAction Ignore){throw 'Close every Resident Evil 4 window before launching again.'}

foreach($w in $windows){
    $d="$root\$($w.Folder)"
    $f="$d\plugins\bio4-tweaks\bio4-fixes\bio4-fixes.toml"
    $s=[IO.File]::ReadAllText($f)
    # Custom refresh rates only for native monitor modes; split sizes are not real display modes.
    $s=$s -replace '(\[display.refresh_rates\]\s*enabled = )(true|false)',('${1}'+$w.Native.ToString().ToLowerInvariant())
    # The ultrawide fix is what lets the 32:9 halves of Stacked fill without black bars.
    $s=$s -replace '(\[display.aspect_ratio\]\s*enabled = )false','${1}true'
    $s=$s -replace '(\[display.dpi_scale\]\s*enabled = )false','${1}true'
    [IO.File]::WriteAllText($f,$s)
    $f="$d\plugins\bio4-tweaks\bio4-qol\bio4-qol.toml"
    $s=[IO.File]::ReadAllText($f) -replace '(\[misc.local_saves\]\s*enabled = )false','${1}true'
    $s=$s.Replace("directory = 'save'","directory = '$d\save'")
    $sound='Full'; if ($w.Folder -eq 'CoopP1') {$sound=$Audio}
    $s=Set-CoopAudio $s $sound
    [IO.File]::WriteAllText($f,$s)
    Set-Re4Frame $d $w.X $w.Y
}

Copy-Item $cfg $backup
try{
    foreach($w in $windows){
        $d="$root\$($w.Folder)"
        # config.ini is shared by both copies and read at startup, so write it right before each launch.
        $s=[IO.File]::ReadAllText($backup) -replace 'fullscreen [01]','fullscreen 0' -replace 'resolution \d+ \d+ \d+', "resolution $($w.W) $($w.H) 60"
        [IO.File]::WriteAllText($cfg,$s)
        Write-Host "Starting $d"
        $proc=Start-Process "$d\bio4.exe" -WorkingDirectory $d -PassThru
        $log="$d\plugins\re4net\logs\$($proc.Id)-latest.log"
        for($i=0;$i -lt 65;$i++){
            Start-Sleep 1
            if($proc.HasExited){throw "$d closed during startup."}
            if((Test-Path $log) -and (Select-String -Path $log -Pattern 'Main menu' -Quiet -ErrorAction SilentlyContinue)){break}
        }
        if($i -ge 65){throw "Could not confirm the main menu of $d."}
    }
    Write-Host 'Both menus ready. Keyboard (CoopP2): Multiplayer > Host. Controller (CoopP1): Multiplayer > Connect.'
}finally{
    Copy-Item $backup $cfg -Force
    if((Get-FileHash $backup).Hash -eq (Get-FileHash $cfg).Hash){Remove-Item -LiteralPath $backup}
}
