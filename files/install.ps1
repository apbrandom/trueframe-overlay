<#
.SYNOPSIS
  Installs TrueFrame Overlay into RivaTuner Statistics Server (RTSS).
  https://github.com/apbrandom/trueframe-overlay

.EXAMPLE
  Normally started by "TrueFrame Install.cmd" / "TrueFrame Uninstall.cmd". From PowerShell, in the TrueFrame folder:
  .\files\install.ps1                      # interactive: detects the resolution, asks you to confirm
  .\files\install.ps1 -Resolution 1440     # skip the question (1080 | 1440 | 2160)
  .\files\install.ps1 -Style strip         # skip the style question (panel | strip)
  .\files\install.ps1 -Language ru         # skip the language question (en | ru); Russian words are drawn as images
  .\files\install.ps1 -Hotkey keep         # do not touch the OSD toggle hotkey
  .\files\install.ps1 -DryRun              # show what would be changed, change nothing
  .\files\install.ps1 -Console             # questions in the console instead of the setup window
  .\files\install.ps1 -UiPreview           # only show the setup window, change nothing
  .\files\install.ps1 -Uninstall           # restore the RTSS settings saved before the install
#>
[CmdletBinding()]
param(
    [ValidateSet('', '1080', '1440', '2160')][string]$Resolution = '',
    [ValidateSet('auto', 'panel', 'strip')][string]$Style = 'auto',
    [ValidateSet('auto', 'en', 'ru')][string]$Language = 'auto',
    [string]$Hotkey = 'Ctrl+Shift+F10',     # 'keep' = leave current, 'none' = clear
    [string]$RtssPath = '',
    [switch]$NoRestart,
    [switch]$Yes,
    [switch]$DryRun,
    [switch]$Uninstall,
    [switch]$NoPause,
    [switch]$Console,       # ask in the console instead of the setup window
    [switch]$UiPreview,     # only show the setup window and print the choice, change nothing
    [switch]$Elevated
)
$ErrorActionPreference = 'Stop'
$OverlayName = 'TrueFrame'
$Latin1 = [Text.Encoding]::GetEncoding(28591)    # byte-preserving read/write (RTSS configs may contain ANSI paths)

# ---------- elevation (RTSS lives in Program Files) ----------
function Test-Admin {
    ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
if (-not $DryRun -and -not $UiPreview -and -not (Test-Admin)) {
    Write-Host 'Administrator rights are required to edit RTSS settings. Requesting elevation...'
    $a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"{0}"' -f $PSCommandPath), '-Elevated')
    foreach ($k in $PSBoundParameters.Keys) {
        if ($k -eq 'Elevated') { continue }
        $v = $PSBoundParameters[$k]
        if ($v -is [switch]) { if ($v.IsPresent) { $a += "-$k" } } else { $a += "-$k"; $a += ('"{0}"' -f $v) }
    }
    # No -Wait: this launcher window closes as soon as UAC is accepted; the elevated window does the work.
    try { Start-Process powershell.exe -Verb RunAs -ArgumentList $a }
    catch { Write-Host 'Elevation was cancelled. Nothing was changed.' -ForegroundColor Red; exit 1 }
    exit 0
}

# ---------- helpers ----------
function Find-Rtss {
    if ($RtssPath) { return $RtssPath }
    foreach ($p in @("${env:ProgramFiles(x86)}\RivaTuner Statistics Server", "$env:ProgramFiles\RivaTuner Statistics Server")) {
        if (Test-Path (Join-Path $p 'RTSS.exe')) { return $p }
    }
    $proc = Get-Process RTSS -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($proc) { return (Split-Path $proc.Path) }
    return $null
}

function Get-IniValue([string]$Path, [string]$Section, [string]$Key) {
    if (-not (Test-Path $Path)) { return $null }      # fresh RTSS: plugin settings files do not exist until first use
    $in = $false
    foreach ($l in ([IO.File]::ReadAllText($Path, $Latin1) -split "\r?\n")) {
        if ($l -match '^\s*\[(.+?)\]\s*$') { $in = ($Matches[1] -ieq $Section); continue }
        if ($in -and $l -match ('^\s*' + [regex]::Escape($Key) + '\s*=\s*(.*?)\s*$')) { return $Matches[1] }
    }
    return $null
}

function Set-IniValue([string]$Path, [string]$Section, [string]$Key, [string]$Value) {
    Write-Host ("   [{0}] {1}={2}   ({3})" -f $Section, $Key, $Value, (Split-Path $Path -Leaf))
    $text = if (Test-Path $Path) { [IO.File]::ReadAllText($Path, $Latin1) } else { '' }     # a missing file is created
    $nl = if ($text.Contains("`n") -and -not $text.Contains("`r`n")) { "`n" } else { "`r`n" }
    $lines = New-Object 'System.Collections.Generic.List[string]'
    $lines.AddRange([string[]]($text -split "\r?\n"))
    $in = $false; $done = $false; $last = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $l = $lines[$i]
        if ($l -match '^\s*\[(.+?)\]\s*$') { $in = ($Matches[1] -ieq $Section); if ($in) { $last = $i }; continue }
        if ($in) {
            if ($l.Trim() -ne '') { $last = $i }
            if (-not $done -and $l -match ('^(\s*' + [regex]::Escape($Key) + '\s*=\s*)')) {
                $lines[$i] = $Matches[1] + $Value      # keeps the file's own spacing style
                $done = $true
            }
        }
    }
    if (-not $done) {
        if ($last -ge 0) { $lines.Insert($last + 1, "$Key=$Value") }
        else {
            # new section at the end, keeping the final line break
            $at = if ($lines.Count -and $lines[$lines.Count - 1] -eq '') { $lines.Count - 1 } else { $lines.Count }
            $lines.InsertRange($at, [string[]]@("[$Section]", "$Key=$Value"))
        }
    }
    if (-not $DryRun) {
        $dir = Split-Path $Path
        if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
        [IO.File]::WriteAllText($Path, ($lines -join $nl), $Latin1)
    }
}

function Backup-File([string]$Path) {
    $b = "$Path.overlay-backup"
    if (Test-Path $b) { return }
    if (Test-Path $Path) {
        Write-Host ("   backup: {0}" -f (Split-Path $b -Leaf))
        if (-not $DryRun) { Copy-Item $Path $b }
    }
    else {
        # the file does not exist yet (fresh RTSS): an empty backup marks "it did not exist", so Uninstall can remove it again
        Write-Host ("   {0} does not exist yet, it will be created" -f (Split-Path $Path -Leaf))
        if (-not $DryRun) {
            $dir = Split-Path $Path
            if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
            [IO.File]::WriteAllBytes($b, [byte[]]@())
        }
    }
}

function ConvertTo-HotkeyValue([string]$s) {
    # RTSS hotkey format: low word = virtual key code, high word = modifiers (Shift=1, Ctrl=2, Alt=4)
    $mods = 0; $vk = $null
    foreach ($part in ($s -split '\+')) {
        $p = $part.Trim()
        if     ($p -match '^(ctrl|control)$') { $mods = $mods -bor 2 }
        elseif ($p -match '^shift$')          { $mods = $mods -bor 1 }
        elseif ($p -match '^alt$')            { $mods = $mods -bor 4 }
        elseif ($p -match '^f(\d{1,2})$')     { $n = [int]$Matches[1]; if ($n -lt 1 -or $n -gt 24) { throw "Bad key '$p'" }; $vk = 0x6F + $n }
        elseif ($p -match '^[a-z0-9]$')       { $vk = [int][char]$p.ToUpper() }
        elseif ($p -match '^scrolllock$')     { $vk = 0x91 }
        elseif ($p -match '^pause$')          { $vk = 0x13 }
        else { throw "Unknown key '$p' in hotkey '$s'" }
    }
    if (-not $vk) { throw "No main key in hotkey '$s'" }
    return ('{0:X8}' -f (($mods -shl 16) -bor $vk))
}

function Get-DesktopSize {
    try {
        Add-Type -ErrorAction Stop -TypeDefinition 'using System.Runtime.InteropServices; public class RtssOvlScreen { [DllImport("user32.dll")] public static extern bool SetProcessDPIAware(); [DllImport("user32.dll")] public static extern int GetSystemMetrics(int i); }'
    } catch { }
    try {
        [void][RtssOvlScreen]::SetProcessDPIAware()      # report real pixels even with Windows scaling
        return [pscustomobject]@{ W = [RtssOvlScreen]::GetSystemMetrics(0); H = [RtssOvlScreen]::GetSystemMetrics(1) }
    } catch { return $null }
}

function Test-RussianUi {
    # only used to pick the default answer of the language question
    try { return ((Get-UICulture).TwoLetterISOLanguageName -eq 'ru') } catch { return $false }
}

# RTSS's %CPU% can be too long for the overlay ("Ryzen AI 9 HX 370 w/ Radeon 890M" runs past the edge).
# The installer writes a shortened name from Windows instead: no vendor words, no built-in graphics, long names cut with "...".
function ConvertTo-CpuDisplayName([string]$n) {
    if (-not $n) { return $null }
    $n = $n -replace '\((R|TM)\)', '' -replace '[^\x20-\x7E]', ''
    $n = $n -replace '\s+(w/|with)\s+Radeon.*$', ''
    $n = $n -replace '\s+CPU\s+@.*$', '' -replace '\s+@\s*[\d.]+\s*GHz.*$', '' -replace '\s+CPU\b', ''
    $n = $n -replace '\s+\d+-Core\s+Processor\s*$', '' -replace '\s+Processor\s*$', ''
    $n = ($n -replace '\s+', ' ').Trim()
    $n = $n -replace '^\d+th Gen\s+', '' -replace '^(AMD|Intel)\s+', ''
    $n = ($n -replace '[%<>$]', '').Trim()
    if ($n.Length -gt 24) { $n = $n.Substring(0, 21).TrimEnd() + '...' }
    if ($n) { return $n } else { return $null }
}

function Get-CpuDisplayName {
    try { return ConvertTo-CpuDisplayName ((Get-CimInstance Win32_Processor -ErrorAction Stop | Select-Object -First 1).Name) } catch { return $null }
}

function Set-CpuName([string[]]$Paths) {
    $name = Get-CpuDisplayName
    if (-not $name) { Write-Host ' - CPU name: left to RTSS'; return }
    Write-Host (" - CPU name in the overlay: {0}" -f $name)
    if ($DryRun) { return }
    foreach ($p in $Paths) {
        if (-not (Test-Path $p)) { continue }
        $t = [IO.File]::ReadAllText($p, $Latin1)
        [IO.File]::WriteAllText($p, ($t -replace '(?m)^Text=%CPU%(\r?)$', ('Text=' + $name + '$1')), $Latin1)
    }
}

# A freshly installed RTSS that has never been started may not have its settings files yet.
# If RTSS is not running, start it once and give it a few seconds before the install continues.
function Initialize-Rtss([string]$Dir) {
    if (Get-Process RTSS -ErrorAction SilentlyContinue) { return }
    if (Get-Process MSIAfterburner -ErrorAction SilentlyContinue) { return }     # Stop-Rtss explains what to do
    Write-Host 'RTSS is not running: starting it once so it can prepare its settings...'
    if ($DryRun) { return }
    Start-Process (Join-Path $Dir 'RTSS.exe') -WorkingDirectory $Dir
    for ($i = 0; $i -lt 20 -and -not (Get-Process RTSS -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 250 }
    Start-Sleep -Seconds 4
}

function Stop-Rtss {
    if (Get-Process MSIAfterburner -ErrorAction SilentlyContinue) {
        throw 'MSI Afterburner is running and hosts RTSS. Close Afterburner first (check the system tray too), then try again.'
    }
    Write-Host ' - closing RTSS'
    if ($DryRun) { return }
    # ask RTSS to exit normally first, so it saves its own settings before we change them; force it only if it does not react
    if (Get-Process RTSS -ErrorAction SilentlyContinue) {
        try { Start-Process taskkill.exe -ArgumentList '/IM', 'RTSS.exe' -WindowStyle Hidden -Wait } catch { }
        for ($i = 0; $i -lt 12 -and (Get-Process RTSS -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 250 }
    }
    Get-Process RTSS, PresentMonDataProvider -ErrorAction SilentlyContinue | Stop-Process -Force
    for ($i = 0; $i -lt 20 -and (Get-Process RTSS -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 250 }
}

function Start-Rtss([string]$Dir) {
    if ($NoRestart) { Write-Host ' - RTSS was not restarted (-NoRestart). Start it manually.'; return }
    Write-Host ' - starting RTSS'
    if (-not $DryRun) { Start-Process (Join-Path $Dir 'RTSS.exe') -WorkingDirectory $Dir }
}

# The elevated window is a separate console: keep it open long enough to read the result.
# Success: closes by itself after 15 s (any key closes it earlier). Error: waits for Enter.
function Wait-Close([bool]$Failed) {
    if ($NoPause -or $DryRun) { return }
    Write-Host ''
    if ($Failed) { Read-Host 'Press Enter to close'; return }
    Write-Host 'This window closes in 15 seconds (press any key to close it now)...'
    for ($i = 0; $i -lt 30; $i++) {
        try { if ([Console]::KeyAvailable) { break } } catch { break }
        Start-Sleep -Milliseconds 500
    }
}

# Setup window (files\SetupWindow.ps1, dot-sourced at script level before this is called):
# returns @{Resolution; Style; Language}, or $null if the user closed it. Throws if the window cannot be shown.
function Invoke-SetupWindow([string]$OverlayDir) {
    $scr = Get-DesktopSize
    $def = '1080'
    if ($scr) { if ($scr.H -ge 1900) { $def = '2160' } elseif ($scr.H -ge 1300) { $def = '1440' } }
    $lang = if (Test-RussianUi) { 'ru' } else { 'en' }
    $key = if ($Hotkey -eq 'keep' -or $Hotkey -eq 'none') { '-' } else { $Hotkey }
    $cpu = Get-CpuDisplayName
    if (-not $cpu) { $cpu = 'CPU' }
    return Show-SetupWindow -OverlayDir $OverlayDir -DefaultResolution $def -DefaultLanguage $lang -Russian ($lang -eq 'ru') -CpuName $cpu -DetectedText $(if ($scr) { 'yes' } else { '' }) -Hotkey $key
}
$setupUi = Join-Path $PSScriptRoot 'SetupWindow.ps1'

if ($UiPreview) {
    . $setupUi
    $pick = Invoke-SetupWindow (Join-Path $PSScriptRoot 'overlays')
    if ($pick) { Write-Host ("Chosen: resolution {0}, style {1}, language {2} (preview only, nothing was changed)" -f $pick.Resolution, $pick.Style, $pick.Language) }
    else { Write-Host 'Closed without installing (preview only, nothing was changed).' }
    exit 0
}

# ---------- main ----------
$rtss = Find-Rtss
if (-not $rtss -or -not (Test-Path (Join-Path $rtss 'Plugins\Client\OverlayEditor.dll'))) {
    Write-Host 'RivaTuner Statistics Server (RTSS) was not found.' -ForegroundColor Red
    Write-Host 'Install RTSS (the "Statistics Server", NOT the old 2008 "RivaTuner v2.24"): https://www.guru3d.com/download/rtss-rivatuner-statistics-server-download/' -ForegroundColor Red
    Write-Host 'RTSS also comes with MSI Afterburner. If RTSS is installed in a custom folder, pass -RtssPath.' -ForegroundColor Red
    Wait-Close $true
    exit 1
}
$client = Join-Path $rtss 'Plugins\Client'
$cfg = [ordered]@{
    Layout   = Join-Path $client 'OverlayEditor.cfg'
    Hotkey   = Join-Path $client 'HotkeyHandler.cfg'
    Config   = Join-Path $rtss 'Profiles\Config'
}
$ovlDir = Join-Path $client 'Overlays'
$presets = [ordered]@{ '1080' = 'TrueFrame_1080p'; '1440' = 'TrueFrame_1440p'; '2160' = 'TrueFrame_4k' }
# English overlays are ready .ovl files. Russian ones are templates: the words are drawn into a PNG sprite sheet
# on this PC (files\TextSprites.ps1), because RTSS itself cannot draw Cyrillic text.
$enFiles = @(foreach ($b in $presets.Values) { "$b.ovl" })
$ruTemplates = @(foreach ($b in $presets.Values) { "${b}_ru.template" })
# the strip style has no words (only abbreviations and units), so it is one ready .ovl per resolution
$stripFiles = @(foreach ($b in $presets.Values) { "${b}_strip.ovl" })
# LibreHardwareMonitor ships with RTSS; its battery sensors (used by the strip) are off by default
$lhmCfg = Join-Path $client 'LHMDataProvider\Exporter.config'
Write-Host "RTSS found: $rtss"

try {
    if ($Uninstall) {
        Stop-Rtss
        foreach ($p in $cfg.Values) {
            $b = "$p.overlay-backup"
            if (-not (Test-Path $b)) { continue }
            if ((Get-Item $b).Length -eq 0) {
                # the file was created by the installer. Plugin settings files are removed; the global RTSS Config is kept, RTSS rewrites it itself
                if ((Split-Path $p -Leaf) -ne 'Config') { Write-Host ("   remove: {0} (created by the installer)" -f (Split-Path $p -Leaf)); if (-not $DryRun) { Remove-Item $p -Force -ErrorAction SilentlyContinue } }
            }
            else { Write-Host ("   restore: {0}" -f (Split-Path $p -Leaf)); if (-not $DryRun) { Copy-Item $b $p -Force } }
        }
        $b = "$lhmCfg.overlay-backup"
        if ((Test-Path $b) -and (Get-Item $b).Length -gt 0) {
            Write-Host '   restore: Exporter.config (LibreHardwareMonitor)'
            if (-not $DryRun) { Copy-Item $b $lhmCfg -Force }
        }
        $mine = @(Get-ChildItem -Path $ovlDir -Filter 'TrueFrame*' -ErrorAction SilentlyContinue | Where-Object { $_.Extension -in '.ovl', '.png' })
        if ($mine.Count) { Write-Host ("   remove: {0} overlay file(s)" -f $mine.Count); if (-not $DryRun) { $mine | Remove-Item -Force } }
        Start-Rtss $rtss
        Write-Host 'Done. RTSS settings are restored.' -ForegroundColor Green
    }
    else {
        Initialize-Rtss $rtss

        $srcDir = $null
        foreach ($d in 'overlays', 'dist') { $c = Join-Path $PSScriptRoot $d; if (Test-Path (Join-Path $c $enFiles[0])) { $srcDir = $c; break } }
        if (-not $srcDir) { throw "Overlay files not found next to the script (expected an 'overlays' folder)." }

        # 0) setup window: install with the detected defaults or customize (console questions are the fallback)
        $guiUsed = $false
        if (-not $Console -and -not $Resolution -and $Style -eq 'auto' -and $Language -eq 'auto') {
            try {
                if (-not (Test-Path $setupUi)) { throw 'SetupWindow.ps1 is missing' }
                . $setupUi
                $pick = Invoke-SetupWindow $srcDir
                if (-not $pick) { Write-Host 'Installation cancelled. Nothing was changed.'; exit 0 }
                $Resolution = $pick.Resolution; $Style = $pick.Style; $Language = $pick.Language; $guiUsed = $true
            }
            catch { Write-Host ("The setup window could not be shown ({0}). Answer in this window instead." -f $_.Exception.Message) -ForegroundColor Yellow }
        }

        # 1) resolution
        if (-not $Resolution) {
            $scr = Get-DesktopSize
            $def = '3'
            if ($scr) { if ($scr.H -ge 1900) { $def = '3' } elseif ($scr.H -ge 1300) { $def = '2' } else { $def = '1' } }
            Write-Host ''
            Write-Host 'Which resolution do you play at? The overlay text size is tuned for it.'
            Write-Host '  [1] 1080p  (1920x1080)'
            Write-Host '  [2] 1440p  (2560x1440)'
            Write-Host '  [3] 4K     (3840x2160)'
            if ($scr) { Write-Host ("Detected desktop resolution: {0}x{1}" -f $scr.W, $scr.H) }
            $ans = Read-Host "Choose 1-3 [Enter = $def]"
            if (-not $ans) { $ans = $def }
            $Resolution = @{ '1' = '1080'; '2' = '1440'; '3' = '2160' }[$ans.Trim()]
            if (-not $Resolution) { throw 'Invalid choice.' }
        }

        # 2) style
        if ($Style -eq 'auto') {
            Write-Host ''
            Write-Host 'Overlay style:'
            Write-Host '  [1] Panel - detailed panel at the side of the screen (English or Russian)'
            Write-Host '  [2] Strip - one compact line at the top of the screen'
            $ans = Read-Host 'Choose 1-2 [Enter = 1]'
            if (-not $ans) { $ans = '1' }
            $pick = @{ '1' = 'panel'; '2' = 'strip' }[$ans.Trim()]
            if (-not $pick) { throw 'Invalid choice.' }
            $Style = $pick
        }
        $Style = $Style.ToLower()

        # 3) language (the strip has no words)
        if ($Style -eq 'strip') { $Language = 'en' }
        if ($Language -eq 'auto') {
            $def = if (Test-RussianUi) { '2' } else { '1' }
            Write-Host ''
            Write-Host 'Overlay language:'
            Write-Host '  [1] English'
            Write-Host '  [2] Russian'
            $ans = Read-Host "Choose 1-2 [Enter = $def]"
            if (-not $ans) { $ans = $def }
            $pick = @{ '1' = 'en'; '2' = 'ru' }[$ans.Trim()]
            if (-not $pick) { throw 'Invalid choice.' }
            $Language = $pick
        }
        $Language = $Language.ToLower()

        foreach ($f in ($enFiles + $stripFiles)) { if (-not (Test-Path (Join-Path $srcDir $f))) { throw "Overlay file $f is missing in $srcDir." } }
        $sprites = $null
        $c = Join-Path $PSScriptRoot 'TextSprites.ps1'
        if (Test-Path $c) { $sprites = $c }
        $ruReady = [bool]$sprites
        foreach ($f in $ruTemplates) { if (-not (Test-Path (Join-Path $srcDir $f))) { $ruReady = $false } }
        if ($Language -eq 'ru' -and -not $ruReady) {
            Write-Host 'Russian overlay files (files\overlays\*_ru.template, files\TextSprites.ps1) were not found, installing the English overlay.' -ForegroundColor Yellow
            $Language = 'en'
        }

        $fileName = $presets[$Resolution] + $(if ($Style -eq 'strip') { '_strip' } elseif ($Language -eq 'ru') { '_ru' } else { '' }) + '.ovl'
        $label = @{ '1080' = '1080p'; '1440' = '1440p'; '2160' = '4K' }[$Resolution] + ', ' + $(if ($Style -eq 'strip') { 'strip' } else { 'panel, ' + @{ 'en' = 'English'; 'ru' = 'Russian' }[$Language] })
        $target = Join-Path $ovlDir $fileName

        # 4) hotkey
        $hk = $null
        if ($Hotkey -ne 'keep') {
            $hk = if ($Hotkey -eq 'none') { '00000000' } else { ConvertTo-HotkeyValue $Hotkey }
            $cur = Get-IniValue $cfg.Hotkey 'Settings' 'OSDToggleHotkey'
            if ($cur -and $cur -ne '00000000' -and $cur -ne $hk -and -not $Yes) {
                if ($guiUsed) {
                    if (-not (Confirm-TfHotkeyReplace $Hotkey (Test-RussianUi))) { $hk = $null }
                }
                else {
                    $r = Read-Host "An OSD toggle hotkey is already set (code $cur). Replace it with $Hotkey ? [y/N]"
                    if ($r -notmatch '^(y|yes)$') { $hk = $null }
                }
            }
        }

        Write-Host ''
        Write-Host ("Installing '{0}' for {1}{2}" -f $OverlayName, $label, $(if ($DryRun) { ' (dry run)' } else { '' }))
        Stop-Rtss
        Write-Host ' - saving backups of RTSS settings (first install only)'
        foreach ($p in $cfg.Values) { Backup-File $p }
        if (Test-Path $lhmCfg) {
            $t = [IO.File]::ReadAllText($lhmCfg, $Latin1)
            if ($t -match '<battery>\s*false\s*</battery>') {
                Backup-File $lhmCfg
                Write-Host ' - turning on battery sensors in LibreHardwareMonitor (comes with RTSS) for the battery level'
                if (-not $DryRun) { [IO.File]::WriteAllText($lhmCfg, ($t -replace '<battery>\s*false\s*</battery>', '<battery>true</battery>'), $Latin1) }
            }
        }

        Write-Host ' - copying overlays (all resolutions, styles and languages, so you can switch later)'
        if (-not $DryRun) {
            if (-not (Test-Path $ovlDir)) { New-Item -ItemType Directory -Path $ovlDir | Out-Null }
            foreach ($f in ($enFiles + $stripFiles)) { Copy-Item (Join-Path $srcDir $f) (Join-Path $ovlDir $f) -Force }
            $legacy = Join-Path $ovlDir 'TrueFrame.ovl'      # file name used by the first beta installer
            if (Test-Path $legacy) { Remove-Item $legacy -Force }
        }
        if ($ruReady) {
            Write-Host ' - drawing the Russian words (RTSS cannot draw Cyrillic text itself, so they become images)'
            if (-not $DryRun) {
                try {
                    foreach ($f in $ruTemplates) {
                        & $sprites -Template (Join-Path $srcDir $f) -OutOvl (Join-Path $ovlDir ($f -replace '\.template$', '.ovl'))
                    }
                }
                catch {
                    if ($Language -ne 'ru') {
                        Write-Host ("   Russian overlay was skipped: {0}" -f $_.Exception.Message) -ForegroundColor Yellow
                    }
                    else {
                        Write-Host ("   Could not draw the Russian words ({0}). Installing the English overlay instead." -f $_.Exception.Message) -ForegroundColor Yellow
                        $Language = 'en'
                        $target = Join-Path $ovlDir ($presets[$Resolution] + '.ovl')
                    }
                    foreach ($f in $ruTemplates) { foreach ($e in '.ovl', '.png') { Remove-Item (Join-Path $ovlDir ($f -replace '\.template$', $e)) -Force -ErrorAction SilentlyContinue } }
                }
            }
        }
        Set-CpuName @(Get-ChildItem -Path $ovlDir -Filter 'TrueFrame*.ovl' -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
        Write-Host ' - updating RTSS settings'
        Set-IniValue $cfg.Layout 'Settings' 'Layout' $target
        Set-IniValue $cfg.Config 'Plugins' 'OverlayEditor.dll' '1'
        Set-IniValue $cfg.Config 'Plugins' 'HotkeyHandler.dll' '1'
        if ($hk) { Set-IniValue $cfg.Hotkey 'Settings' 'OSDToggleHotkey' $hk }

        Start-Rtss $rtss
        Write-Host ''
        Write-Host 'Done. Start a game: the overlay appears automatically.' -ForegroundColor Green
        if ($hk -and $hk -ne '00000000') { Write-Host "Show/hide hotkey: $Hotkey" }
        Write-Host 'To change the resolution, style or language later: run TrueFrame Install again, or in RTSS use OverlayEditor -> Layouts -> Load.'
        if ($Style -eq 'strip') { Write-Host 'Tip: the strip appears where RTSS puts its overlay (top left by default). Move it in RTSS: On-Screen Display position.' }
    }
}
catch {
    Write-Host ("ERROR: {0}" -f $_.Exception.Message) -ForegroundColor Red
    Wait-Close $true
    exit 1
}
Wait-Close $false
