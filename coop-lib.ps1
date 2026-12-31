function Set-DataPath([string]$Text,[string]$Path) {
    if ($Path.Length -gt 100 -or $Path -match "[^\x20-\x7E]|'") {throw 'Game data path must be ASCII, at most 100 characters and without single quotes'}
    $pattern = '(?m)(^\[misc\.game_directory\]\s*enabled = )(?:true|false)(\s*(?:#[^\n]*\n\s*)*directory = )''[^'']*'''
    if ($Text -notmatch $pattern) {throw 'Missing misc.game_directory in bio4-qol.toml'}
    return [regex]::Replace($Text,$pattern,{param($m) $m.Groups[1].Value+'true'+$m.Groups[2].Value+"'"+$Path+"'"})
}

function New-CoopRect([string]$Folder,[int]$X,[int]$Y,[int]$W,[int]$H,[bool]$Native) {
    [pscustomobject]@{Folder=$Folder;X=$X;Y=$Y;W=$W;H=$H;Native=$Native}
}

# Returns the two game windows (CoopP2 = keyboard/host first, CoopP1 = controller second).
# $Screens: objects with X, Y, W, H (physical pixels, as Windows reports them).
# Modes:
#   Apilada      one monitor split top/bottom; each window is W x H/2 (32:9 on a 16:9 screen,
#                which the bio4-fixes ultrawide fix fills without black bars)
#   Lado         one monitor split left/right; each window is the largest 16:9 that fits in half
#   DosMonitores each window fills its own monitor (left-most monitor first)
#   Ventana      the old 800x600 windows centred on one monitor
function Get-CoopLayout([string]$Mode,[object[]]$Screens,[int]$Monitor=0,[bool]$Swap=$false) {
    if (!$Screens -or $Screens.Count -eq 0) {throw 'No monitors found'}
    if ($Mode -eq 'DosMonitores') {
        if ($Screens.Count -lt 2) {throw 'DosMonitores needs at least two monitors'}
        $sorted = @($Screens | Sort-Object X,Y)
        $a = $sorted[0]; $b = $sorted[1]
        $first  = New-CoopRect 'CoopP2' $a.X $a.Y $a.W $a.H $true
        $second = New-CoopRect 'CoopP1' $b.X $b.Y $b.W $b.H $true
    } else {
        if ($Monitor -lt 0 -or $Monitor -ge $Screens.Count) {throw "Monitor $Monitor does not exist (found $($Screens.Count))"}
        $m = $Screens[$Monitor]
        switch ($Mode) {
            'Apilada' {
                $h = [int][math]::Floor($m.H / 2)
                $first  = New-CoopRect 'CoopP2' $m.X $m.Y $m.W $h $false
                $second = New-CoopRect 'CoopP1' $m.X ($m.Y + $h) $m.W $h $false
            }
            'Lado' {
                $w = [int][math]::Floor($m.W / 2)
                $h = [int][math]::Floor($w * 9 / 16)
                if ($h -gt $m.H) { $h = $m.H; $w = [int][math]::Floor($h * 16 / 9) }
                $w -= $w % 2; $h -= $h % 2
                $half = [int][math]::Floor($m.W / 2)
                $y = $m.Y + [int][math]::Floor(($m.H - $h) / 2)
                $first  = New-CoopRect 'CoopP2' ($m.X + $half - $w) $y $w $h $false
                $second = New-CoopRect 'CoopP1' ($m.X + $half) $y $w $h $false
            }
            'Ventana' {
                $w = 800; $h = 600
                $x = $m.X + [int][math]::Floor(($m.W - 2 * $w) / 2)
                $y = $m.Y + [int][math]::Floor(($m.H - $h) / 2)
                $first  = New-CoopRect 'CoopP2' $x $y $w $h $false
                $second = New-CoopRect 'CoopP1' ($x + $w) $y $w $h $false
            }
            default {throw "Unknown mode $Mode"}
        }
    }
    if ($Swap) {
        $fx=$first.X; $fy=$first.Y; $fw=$first.W; $fh=$first.H
        $first.X=$second.X; $first.Y=$second.Y; $first.W=$second.W; $first.H=$second.H
        $second.X=$fx; $second.Y=$fy; $second.W=$fw; $second.H=$fh
    }
    return @($first,$second)
}

# Per-copy volume in bio4-qol.toml ([audio.volume]). Both copies run the same world, so music,
# cutscenes and nearby effects play twice. Modes for the controller copy (CoopP1):
#   Separado      music and cutscenes only from the keyboard copy; effects from both
#   SoloAnfitrion the controller copy is silent
#   Ambos         no change (both copies at full volume)
function Set-CoopAudio([string]$Text,[string]$Mode) {
    $pattern = '(?s)(\[audio\.volume\]\s*enabled = )(?:true|false)(.*?master = )\d+(.*?bgm = )\d+(.*?se = )\d+(.*?cutscene = )\d+'
    if ($Text -notmatch $pattern) {throw 'Missing audio.volume in bio4-qol.toml'}
    switch ($Mode) {
        'Ambos'         { $v = @('false',100,100,100,100) }
        'Separado'      { $v = @('true',100,0,100,0) }
        'SoloAnfitrion' { $v = @('true',0,100,100,100) }
        default {throw "Unknown audio mode $Mode"}
    }
    return [regex]::Replace($Text,$pattern,{param($m)
        $m.Groups[1].Value+$v[0]+$m.Groups[2].Value+$v[1]+$m.Groups[3].Value+$v[2]+$m.Groups[4].Value+$v[3]+$m.Groups[5].Value+$v[4]})
}
