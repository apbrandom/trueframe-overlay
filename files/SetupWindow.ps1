# TrueFrame Overlay - setup window.  https://github.com/apbrandom/trueframe-overlay  (MIT License)
# Dot-sourced by install.ps1. Shows what will be installed (detected defaults), lets the user customize it and draws an
# approximate live preview from the overlay files themselves, so the preview always follows the real layout.
# Saved as UTF-8 with BOM: Windows PowerShell 5.1 needs the BOM to read the Russian texts.

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$script:TfRowK  = 1.32     # RTSS text row height / font height (GDI cell height of Segoe UI)
$script:TfCellK = 0.553    # RTSS layout cell width / row height (measured on an in-game screenshot)

function ConvertTo-TfColor([string]$s) {
    if (-not $s) { return [Drawing.Color]::White }
    $t = ($s -split ',')[0].Trim()
    try {
        if ($t.Length -eq 8) { return [Drawing.Color]::FromArgb([Convert]::ToInt32($t, 16)) }
        if ($t.Length -eq 6) { return [Drawing.Color]::FromArgb(255, [Drawing.Color]::FromArgb([Convert]::ToInt32($t, 16))) }
    } catch { }
    return [Drawing.Color]::White
}

function Read-TfOvl([string]$Path) {
    $enc = if ($Path -like '*.template') { [Text.Encoding]::UTF8 } else { [Text.Encoding]::GetEncoding(28591) }
    $master = @{}; $layers = New-Object System.Collections.ArrayList; $cur = $null; $sec = ''
    foreach ($line in ([IO.File]::ReadAllText($Path, $enc) -split "\r?\n")) {
        if ($line -match '^\[(.+)\]$') {
            $sec = $Matches[1]
            if ($sec -like 'Layer*') { $cur = @{}; [void]$layers.Add($cur) } else { $cur = $null }
            continue
        }
        $i = $line.IndexOf('=')
        if ($i -lt 1) { continue }
        $k = $line.Substring(0, $i); $v = $line.Substring($i + 1)
        if ($sec -eq 'Master') { $master[$k] = $v } elseif ($cur) { $cur[$k] = $v }
    }
    [pscustomobject]@{ FontHeight = [math]::Abs([int]$master['FontHeight']); Zoom = [math]::Max(1, [int]$master['ZoomRatio']); Layers = $layers }
}

function Get-TfHardware {
    $hw = @{ Gpu = 'RTX'; Vram = ''; VramGb = '16'; Ram = ''; Battery = $false }
    try {
        $vc = @(Get-CimInstance Win32_VideoController -ErrorAction Stop)
        $pick = $vc | Where-Object { $_.Name -match 'NVIDIA|Radeon RX|Arc' } | Select-Object -First 1
        if (-not $pick) { $pick = $vc | Select-Object -First 1 }
        if ($pick) { $hw.Gpu = (($pick.Name -replace '\((R|TM)\)', '') -replace '^NVIDIA\s+', '' -replace '^GeForce\s+', '' -replace '^AMD\s+', '' -replace '^Intel\s+', '').Trim() }
    } catch { }
    try {
        $max = [uint64]0
        foreach ($k in (Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}' -ErrorAction SilentlyContinue)) {
            try {
                $q = (Get-ItemProperty $k.PSPath -ErrorAction Stop).'HardwareInformation.qwMemorySize'
                if ($q -and [uint64]$q -gt $max) { $max = [uint64]$q }
            } catch { }
        }
        if ($max -gt 0) { $hw.Vram = '{0}GB' -f [math]::Round($max / 1GB); $hw.VramGb = '{0}' -f [math]::Round($max / 1GB) }
    } catch { }
    try {
        $sum = (Get-CimInstance Win32_PhysicalMemory -ErrorAction Stop | Measure-Object -Property Capacity -Sum).Sum
        if ($sum) { $hw.Ram = '{0}GB' -f [math]::Round($sum / 1GB) }
    } catch { }
    try { $hw.Battery = (@(Get-CimInstance Win32_Battery -ErrorAction Stop).Count -gt 0) } catch { }
    return $hw
}

function New-TfContext([string]$Resolution, [string]$Cpu, $Hw) {
    $res = @{ '1080' = '1920x1080'; '1440' = '2560x1440'; '2160' = '3840x2160' }[$Resolution]
    $v = [ordered]@{
        '%GPU%' = $Hw.Gpu; '%VRAM%' = $Hw.Vram; '%CPU%' = $Cpu; '%RAM%' = $Hw.Ram
        '%Date%' = (Get-Date -Format 'dd.MM.yy'); '%Time24%' = (Get-Date -Format 'HH:mm:ss')
        '%GPU1 usage%' = '97'; '%GPU1 temperature%' = '68'; '%GPU1 clock%' = '2850'; '%GPU1 power%' = '245.0'
        '%GPU1 memory usage%' = '6.2'; '%GPU1 total memory%' = $Hw.VramGb
        '%CPU usage%' = '24'; '%CPU usage max%' = '61'; '%CPU temperature%' = '71'; '%CPU clock%' = '4820'; '%CPU power%' = '45.3'
        '%RAM usage%' = '14.8'; '%Total RAM%' = '32'; '%RAM usage percent%' = '46'
        '%FrametimeAvg%' = '8.3'; '%FrametimeMax%' = '14'; '%FrameratePresented1Dot0PLow%' = '98'; '%RealFPS%' = '60'; '%FGMult%' = '2'; '%Battery%' = '76'
        '<FR>' = '120'; '<API>' = 'Direct3D12'; '<RES>' = $res
    }
    $vis = @{ FGActive = $true; FGOff = $false; FGWait = $false; IsPresentMonDataAvailable = $true; HasBattery = [bool]$Hw.Battery }
    [pscustomobject]@{ Values = $v; Vis = $vis }
}

function Expand-TfText([string]$t, $ctx) {
    $t = [regex]::Replace($t, '\[\[([^|\]]+)\|\d+\]\]', '$1')
    foreach ($k in $ctx.Values.Keys) { $t = $t.Replace($k, [string]$ctx.Values[$k]) }
    $t = [regex]::Replace($t, '%[^%]+%', '')
    return [regex]::Replace($t, '<[^>]*>', '')
}

function Convert-TfUnit($v, [single]$unit, [single]$px) {
    $n = 0; [void][int]::TryParse([string]$v, [ref]$n)
    if ($n -lt 0) { return [single](-$n * $unit) } else { return [single]($n * $px) }
}

function Get-TfOvlSize($ovl, $ctx) {
    $w = 0; $h = 0
    foreach ($L in $ovl.Layers) {
        if (-not $L['BgndColor'] -or $L['Name'] -notlike 'Background*') { continue }
        $vis = $L['VisibilitySource']; if ($vis -and -not $ctx.Vis[$vis]) { continue }
        $x = [math]::Abs([int]$L['PositionX']) + [math]::Abs([int]$L['ExtentX'])
        $y = [math]::Abs([int]$L['PositionY']) + [math]::Abs([int]$L['ExtentY'])
        if ($x -gt $w) { $w = $x }
        if ($y -gt $h) { $h = $y }
    }
    [pscustomobject]@{ W = [math]::Max(1, $w); H = [math]::Max(1, $h) }
}

function Draw-TfGraph([Drawing.Graphics]$g, [Drawing.Color]$color, [single]$x, [single]$y, [single]$w, [single]$h) {
    $vals = @(8.3, 8.1, 8.6, 8.2, 8.4, 8.0, 8.5, 9.0, 8.2, 8.3, 21.0, 8.4, 8.1, 8.3, 8.2, 8.6, 8.3, 8.1, 8.4, 8.2)
    $pts = New-Object 'System.Collections.Generic.List[System.Drawing.PointF]'
    for ($i = 0; $i -lt $vals.Count; $i++) {
        $pts.Add((New-Object Drawing.PointF(([single]($x + $w * $i / ($vals.Count - 1))), ([single]($y + $h - $h * [math]::Min(1.0, $vals[$i] / 50.0))))))
    }
    $pen = New-Object Drawing.Pen($color, ([single][math]::Max(1.0, $h / 30.0)))
    $g.DrawLines($pen, $pts.ToArray()); $pen.Dispose()
}

function Draw-TfOvl([Drawing.Graphics]$g, $ovl, [single]$ox, [single]$oy, [single]$row, $ctx) {
    $cell = [single]($row * $script:TfCellK)
    $px = [single]($row / ($ovl.FontHeight * $ovl.Zoom * $script:TfRowK))
    $em = [single]($row / $script:TfRowK)
    foreach ($L in $ovl.Layers) {
        if ($L['Name'] -like 'Cursor position*') { continue }
        $vis = $L['VisibilitySource']; if ($vis -and -not $ctx.Vis[$vis]) { continue }
        $x = $ox + (Convert-TfUnit $L['PositionX'] $cell $px)
        $y = $oy + (Convert-TfUnit $L['PositionY'] $row $px)
        $w = [single][math]::Max(1, (Convert-TfUnit $L['ExtentX'] $cell $px))
        $h = [single][math]::Max(1, (Convert-TfUnit $L['ExtentY'] $row $px))
        if ($L['BgndColor']) {
            $b = New-Object Drawing.SolidBrush (ConvertTo-TfColor $L['BgndColor'])
            $g.FillRectangle($b, $x, $y, $w, $h); $b.Dispose()
        }
        $text = [string]$L['Text']
        if (-not $text) { continue }
        $color = ConvertTo-TfColor $L['TextColor']
        if ($text -like '<G=*') { Draw-TfGraph $g $color $x $y $w $h; continue }
        $s = Expand-TfText $text $ctx
        if (-not $s.Trim()) { continue }
        $size = 100; if ($L['Size']) { $size = [int]$L['Size'] }
        $f = New-Object Drawing.Font('Segoe UI Semibold', ([single][math]::Max(1.0, $em * $size / 100.0)), [Drawing.GraphicsUnit]::Pixel)
        $sf = New-Object Drawing.StringFormat
        $sf.LineAlignment = [Drawing.StringAlignment]::Center
        $sf.Alignment = if ($L['ExtentOrigin'] -eq '5') { [Drawing.StringAlignment]::Far } else { [Drawing.StringAlignment]::Near }
        $sf.FormatFlags = [Drawing.StringFormatFlags]::NoWrap -bor [Drawing.StringFormatFlags]::NoClip
        $b = New-Object Drawing.SolidBrush $color
        $g.DrawString($s, $f, $b, (New-Object Drawing.RectangleF($x, $y, $w, $h)), $sf)
        $b.Dispose(); $f.Dispose(); $sf.Dispose()
    }
}

function New-TfGraphics([Drawing.Bitmap]$bmp) {
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    return $g
}

function Draw-TfScenery([Drawing.Graphics]$g, [int]$w, [int]$h) {
    $rect = New-Object Drawing.Rectangle(0, 0, $w, $h)
    $sky = New-Object Drawing.Drawing2D.LinearGradientBrush($rect, [Drawing.Color]::FromArgb(255, 58, 92, 128), [Drawing.Color]::FromArgb(255, 18, 26, 36), ([single]90))
    $g.FillRectangle($sky, $rect); $sky.Dispose()
    $far = New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(255, 40, 58, 66))
    $g.FillPolygon($far, [Drawing.PointF[]]@(
        (New-Object Drawing.PointF(0, ($h * 0.62))), (New-Object Drawing.PointF(($w * 0.22), ($h * 0.45))), (New-Object Drawing.PointF(($w * 0.45), ($h * 0.6))),
        (New-Object Drawing.PointF(($w * 0.7), ($h * 0.4))), (New-Object Drawing.PointF($w, ($h * 0.58))), (New-Object Drawing.PointF($w, $h)), (New-Object Drawing.PointF(0, $h))))
    $far.Dispose()
    $near = New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(255, 24, 38, 32))
    $g.FillPolygon($near, [Drawing.PointF[]]@(
        (New-Object Drawing.PointF(0, ($h * 0.8))), (New-Object Drawing.PointF(($w * 0.3), ($h * 0.68))), (New-Object Drawing.PointF(($w * 0.62), ($h * 0.78))),
        (New-Object Drawing.PointF(($w * 0.85), ($h * 0.7))), (New-Object Drawing.PointF($w, ($h * 0.76))), (New-Object Drawing.PointF($w, $h)), (New-Object Drawing.PointF(0, $h))))
    $near.Dispose()
}

# a 16:9 "screen" with the overlay at its real size for that resolution, plus an optional close-up inset
function New-TfScreen([int]$w, [int]$h, $ovl, [int]$screenH, $ctx, [bool]$Inset, [string]$InsetLabel) {
    $bmp = New-Object Drawing.Bitmap($w, $h)
    $g = New-TfGraphics $bmp
    Draw-TfScenery $g $w $h
    $row = [single]($ovl.FontHeight * $ovl.Zoom * $script:TfRowK * $h / $screenH)
    $m = [single][math]::Max(2, $h * 0.012)
    Draw-TfOvl $g $ovl $m $m $row $ctx
    if ($Inset) {
        $size = Get-TfOvlSize $ovl $ctx
        $strip = ($size.W -gt $size.H * 3)
        if ($strip) { $bx = [single]($w * 0.03); $bw = [single]($w * 0.94); $bh = [single]($h * 0.22); $by = [single]($h - $bh - $h * 0.05) }
        else { $bw = [single]($w * 0.40); $bh = [single]($h * 0.92); $bx = [single]($w - $bw - $w * 0.03); $by = [single]($h * 0.04) }
        $box = New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(235, 12, 12, 16))
        $g.FillRectangle($box, $bx, $by, $bw, $bh); $box.Dispose()
        $pen = New-Object Drawing.Pen([Drawing.Color]::FromArgb(255, 255, 138, 30), ([single]1.5))
        $g.DrawRectangle($pen, $bx, $by, $bw, $bh); $pen.Dispose()
        $lf = New-Object Drawing.Font('Segoe UI', ([single][math]::Max(7, $h * 0.032)), [Drawing.GraphicsUnit]::Pixel)
        $lb = New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(255, 255, 138, 30))
        $g.DrawString($InsetLabel, $lf, $lb, ($bx + 4), ($by + 2)); $lb.Dispose()
        $top = [single]($lf.GetHeight() + 6); $lf.Dispose()
        $r = [single][math]::Min([math]::Min(($bh - $top - 8) / $size.H, ($bw - 16) / ($size.W * $script:TfCellK)), ($h * 0.07))
        $ow = [single]($size.W * $script:TfCellK * $r); $oh = [single]($size.H * $r)
        Draw-TfOvl $g $ovl ([single]($bx + ($bw - $ow) / 2)) ([single]($by + $top + ($bh - $top - $oh) / 2)) $r $ctx
    }
    $g.Dispose()
    return $bmp
}

function New-TfMonitorIcon([int]$step) {
    $kk = [single]$script:TfK; if (-not $kk) { $kk = [single]1 }
    $bmp = New-Object Drawing.Bitmap(([int](72 * $kk)), ([int](46 * $kk)))
    $g = New-TfGraphics $bmp
    $g.ScaleTransform($kk, $kk)
    $sw = 34 + 12 * $step; $sh = [int]($sw * 9 / 16)
    $x = [int]((72 - $sw) / 2); $y = 38 - 5 - $sh
    $fill = New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(255, 44, 70, 96))
    $g.FillRectangle($fill, $x, $y, $sw, $sh); $fill.Dispose()
    $pen = New-Object Drawing.Pen([Drawing.Color]::FromArgb(255, 210, 210, 216), ([single]2))
    $g.DrawRectangle($pen, $x, $y, $sw, $sh)
    $g.DrawLine($pen, 36, ($y + $sh), 36, ($y + $sh + 5)); $g.DrawLine($pen, 28, ($y + $sh + 6), 44, ($y + $sh + 6))
    $pen.Dispose(); $g.Dispose()
    return $bmp
}

function Confirm-TfHotkeyReplace([string]$Hotkey, [bool]$Russian) {
    $q = if ($Russian) { "В RTSS уже назначена горячая клавиша показа оверлея. Заменить её на $($Hotkey)?" } else { "An overlay show/hide hotkey is already set in RTSS. Replace it with $($Hotkey)?" }
    $r = [Windows.Forms.MessageBox]::Show($q, 'TrueFrame Overlay', [Windows.Forms.MessageBoxButtons]::YesNo, [Windows.Forms.MessageBoxIcon]::Question)
    return ($r -eq [Windows.Forms.DialogResult]::Yes)
}

function Show-SetupWindow {
    param([string]$OverlayDir, [string]$DefaultResolution, [string]$DefaultLanguage, [bool]$Russian, [string]$CpuName, [string]$DetectedText, [string]$Hotkey)

    # Manual DPI scaling. The installer process is DPI-aware (sharp text on 4K), so fonts already grow with the Windows
    # scale; every position and size is multiplied by the same factor here. (WinForms auto-scaling mixed scaled and
    # unscaled parts on a 4K screen with 150% scale.)
    $gfx = [Drawing.Graphics]::FromHwnd([IntPtr]::Zero); $k = [double]($gfx.DpiX / 96.0); $gfx.Dispose()
    if ($k -lt 1) { $k = 1.0 }
    $script:TfK = $k
    function TfPx([double]$v) { return [int][math]::Round($v * $k) }

    $T = if ($Russian) {
        @{ Sub = 'Оверлей FPS и датчиков для RivaTuner Statistics Server'; Ready = 'Будет установлено:'; Res = 'Разрешение'; Style = 'Стиль'; Lang = 'Язык'
           Key = 'Показать / скрыть'; Panel = 'Панель'; Strip = 'Полоска'; PanelHint = 'подробная, сбоку'; StripHint = 'одна строка вверху'
           Ru = 'Русский'; En = 'English'; Install = 'Установить'; Custom = 'Настроить…'; Cancel = 'Отмена'; Back = 'Назад'
           Detected = 'найдено автоматически'; Change = 'Всё это можно поменять: нажмите «Настроить».'; Preview = 'Как это будет выглядеть'
           Close = 'крупно'; Note = 'Примерный вид. В игре будут настоящие значения; положение оверлея можно поменять в RTSS.'; StripLang = 'полоска без слов, язык не нужен' }
    } else {
        @{ Sub = 'FPS and sensor overlay for RivaTuner Statistics Server'; Ready = 'Ready to install:'; Res = 'Resolution'; Style = 'Style'; Lang = 'Language'
           Key = 'Show / hide'; Panel = 'Panel'; Strip = 'Strip'; PanelHint = 'detailed, at the side'; StripHint = 'one line at the top'
           Ru = 'Русский'; En = 'English'; Install = 'Install'; Custom = 'Customize…'; Cancel = 'Cancel'; Back = 'Back'
           Detected = 'detected'; Change = 'You can change all of this: click Customize.'; Preview = 'How it will look'
           Close = 'close-up'; Note = 'Approximate preview. In the game you will see real values; the overlay position can be changed in RTSS.'; StripLang = 'the strip has no words, no language needed' }
    }
    $resText = @{ '1080' = '1080p  ·  1920×1080'; '1440' = '1440p  ·  2560×1440'; '2160' = '4K  ·  3840×2160' }
    $resShort = @{ '1080' = "1080p`n1920×1080"; '1440' = "1440p`n2560×1440"; '2160' = "4K`n3840×2160" }
    $screenH = @{ '1080' = 1080; '1440' = 1440; '2160' = 2160 }
    $base = @{ '1080' = 'TrueFrame_1080p'; '1440' = 'TrueFrame_1440p'; '2160' = 'TrueFrame_4k' }

    $hw = Get-TfHardware
    $state = @{ Resolution = $DefaultResolution; Style = 'panel'; Language = $DefaultLanguage; Result = $null }
    $cache = @{}
    function Get-TfLayout([string]$res, [string]$style, [string]$lang) {
        $name = $base[$res] + $(if ($style -eq 'strip') { '_strip.ovl' } elseif ($lang -eq 'ru') { '_ru.template' } else { '.ovl' })
        if (-not $cache.ContainsKey($name)) { $cache[$name] = Read-TfOvl (Join-Path $OverlayDir $name) }
        return $cache[$name]
    }

    $cBg = [Drawing.Color]::FromArgb(255, 24, 24, 28); $cFg = [Drawing.Color]::FromArgb(255, 236, 236, 240)
    $cDim = [Drawing.Color]::FromArgb(255, 150, 150, 158); $cCard = [Drawing.Color]::FromArgb(255, 40, 40, 46)
    $cAcc = [Drawing.Color]::FromArgb(255, 255, 138, 30); $cAccDark = [Drawing.Color]::FromArgb(255, 84, 52, 20)

    [Windows.Forms.Application]::EnableVisualStyles()
    $form = New-Object Windows.Forms.Form
    $form.SuspendLayout()
    $form.AutoScaleMode = [Windows.Forms.AutoScaleMode]::None     # scaled by hand (TfPx), see the top of this function
    $form.Text = 'TrueFrame Overlay'
    $form.ClientSize = New-Object Drawing.Size((TfPx 1000), (TfPx 520))
    $form.FormBorderStyle = [Windows.Forms.FormBorderStyle]::FixedDialog
    $form.MaximizeBox = $false; $form.MinimizeBox = $false
    $form.StartPosition = [Windows.Forms.FormStartPosition]::CenterScreen
    $form.BackColor = $cBg; $form.ForeColor = $cFg
    $form.Font = New-Object Drawing.Font('Segoe UI', ([single]10))

    function New-TfLabel([string]$text, [int]$x, [int]$y, [int]$w, [int]$h, $color, $font) {
        $l = New-Object Windows.Forms.Label
        $l.Text = $text; $l.Location = New-Object Drawing.Point((TfPx $x), (TfPx $y)); $l.Size = New-Object Drawing.Size((TfPx $w), (TfPx $h))
        if ($color) { $l.ForeColor = $color }
        if ($font) { $l.Font = $font }
        return $l
    }
    function New-TfButton([string]$text, [int]$x, [int]$y, [int]$w, [bool]$primary) {
        $b = New-Object Windows.Forms.Button
        $b.Text = $text; $b.Location = New-Object Drawing.Point((TfPx $x), (TfPx $y)); $b.Size = New-Object Drawing.Size((TfPx $w), (TfPx 40))
        $b.FlatStyle = [Windows.Forms.FlatStyle]::Flat
        $b.FlatAppearance.BorderColor = if ($primary) { $cAcc } else { [Drawing.Color]::FromArgb(255, 80, 80, 88) }
        $b.BackColor = if ($primary) { $cAcc } else { $cCard }
        $b.ForeColor = if ($primary) { [Drawing.Color]::FromArgb(255, 20, 20, 20) } else { $cFg }
        $b.Font = New-Object Drawing.Font('Segoe UI Semibold', ([single]10.5))
        $b.Cursor = [Windows.Forms.Cursors]::Hand
        return $b
    }
    function New-TfChoice([string]$text, [string]$tag, [int]$w, [int]$h, $image) {
        $r = New-Object Windows.Forms.RadioButton
        $r.Appearance = [Windows.Forms.Appearance]::Button
        $r.FlatStyle = [Windows.Forms.FlatStyle]::Flat
        $r.FlatAppearance.BorderColor = [Drawing.Color]::FromArgb(255, 70, 70, 78)
        $r.FlatAppearance.CheckedBackColor = $cAccDark
        $r.BackColor = $cCard; $r.ForeColor = $cFg
        $r.Size = New-Object Drawing.Size((TfPx $w), (TfPx $h)); $r.Margin = New-Object Windows.Forms.Padding(0, 0, (TfPx 8), 0)
        $r.Text = $text; $r.Tag = $tag
        $r.TextAlign = [Drawing.ContentAlignment]::MiddleCenter
        if ($image) { $r.Image = $image; $r.TextImageRelation = [Windows.Forms.TextImageRelation]::ImageAboveText; $r.ImageAlign = [Drawing.ContentAlignment]::MiddleCenter }
        $r.Cursor = [Windows.Forms.Cursors]::Hand
        return $r
    }
    function New-TfRow([int]$x, [int]$y, [int]$w, [int]$h) {
        $p = New-Object Windows.Forms.FlowLayoutPanel
        $p.Location = New-Object Drawing.Point((TfPx $x), (TfPx $y)); $p.Size = New-Object Drawing.Size((TfPx $w), (TfPx $h))
        $p.WrapContents = $false; $p.Margin = New-Object Windows.Forms.Padding(0)
        return $p
    }

    $form.Controls.Add((New-TfLabel 'TrueFrame Overlay' 24 16 400 40 $cFg (New-Object Drawing.Font('Segoe UI Semibold', ([single]18)))))
    $form.Controls.Add((New-TfLabel $T.Sub 26 56 400 22 $cDim $null))

    # ---------- preview (right) ----------
    $form.Controls.Add((New-TfLabel $T.Preview 400 20 576 22 $cDim $null))
    $pic = New-Object Windows.Forms.PictureBox
    $pic.Location = New-Object Drawing.Point((TfPx 400), (TfPx 46)); $pic.Size = New-Object Drawing.Size((TfPx 576), (TfPx 324))
    $pic.BackColor = [Drawing.Color]::Black
    $form.Controls.Add($pic)
    $form.Controls.Add((New-TfLabel $T.Note 400 378 576 40 $cDim (New-Object Drawing.Font('Segoe UI', ([single]9)))))

    function Update-TfPreview {
        try {
            $ctx = New-TfContext $state.Resolution $CpuName $hw
            $ovl = Get-TfLayout $state.Resolution $state.Style $state.Language
            $img = New-TfScreen $pic.ClientSize.Width $pic.ClientSize.Height $ovl $screenH[$state.Resolution] $ctx $true $T.Close
            $old = $pic.Image; $pic.Image = $img
            if ($old) { $old.Dispose() }
        } catch { }
    }

    # ---------- page 1: summary ----------
    $p1 = New-Object Windows.Forms.Panel
    $p1.Location = New-Object Drawing.Point((TfPx 24), (TfPx 96)); $p1.Size = New-Object Drawing.Size((TfPx 360), (TfPx 410))
    $form.Controls.Add($p1)
    $p1.Controls.Add((New-TfLabel $T.Ready 0 0 360 26 $cFg (New-Object Drawing.Font('Segoe UI Semibold', ([single]11)))))
    $vals = @{}
    $yy = 40
    foreach ($k in 'Res', 'Style', 'Lang', 'Key') {
        $p1.Controls.Add((New-TfLabel $T[$k] 0 $yy 130 24 $cDim $null))
        $vals[$k] = New-TfLabel '' 132 $yy 228 44 $cFg $null
        $p1.Controls.Add($vals[$k])
        $yy += 46
    }
    $p1.Controls.Add((New-TfLabel $T.Change 0 ($yy + 6) 360 40 $cDim (New-Object Drawing.Font('Segoe UI', ([single]9)))))
    $bInstall1 = New-TfButton $T.Install 0 352 150 $true
    $bCustom = New-TfButton $T.Custom 160 352 120 $false
    $bCancel = New-TfButton $T.Cancel 290 352 70 $false
    $p1.Controls.AddRange(@($bInstall1, $bCustom, $bCancel))

    function Update-TfSummary {
        $vals['Res'].Text = $resText[$state.Resolution] + $(if ($state.Resolution -eq $DefaultResolution -and $DetectedText) { "`n" + $T.Detected } else { '' })
        $vals['Style'].Text = if ($state.Style -eq 'strip') { $T.Strip + ' (' + $T.StripHint + ')' } else { $T.Panel + ' (' + $T.PanelHint + ')' }
        $vals['Lang'].Text = if ($state.Style -eq 'strip') { '—' } elseif ($state.Language -eq 'ru') { $T.Ru } else { $T.En }
        $vals['Key'].Text = $Hotkey
    }

    # ---------- page 2: customize ----------
    $p2 = New-Object Windows.Forms.Panel
    $p2.Location = New-Object Drawing.Point((TfPx 24), (TfPx 96)); $p2.Size = New-Object Drawing.Size((TfPx 360), (TfPx 410)); $p2.Visible = $false
    $form.Controls.Add($p2)
    $p2.Controls.Add((New-TfLabel $T.Res 0 0 360 22 $cDim $null))
    $rowRes = New-TfRow 0 24 360 96; $p2.Controls.Add($rowRes)
    $i = 0
    foreach ($r in '1080', '1440', '2160') {
        $c = New-TfChoice $resShort[$r] $r 108 94 (New-TfMonitorIcon $i)
        $c.Add_CheckedChanged({ if ($this.Checked) { $state.Resolution = [string]$this.Tag; Update-TfStyleImages; Update-TfPreview } })
        $rowRes.Controls.Add($c); $i++
    }
    $p2.Controls.Add((New-TfLabel $T.Style 0 130 360 22 $cDim $null))
    $rowStyle = New-TfRow 0 154 360 118; $p2.Controls.Add($rowStyle)
    $chPanel = New-TfChoice ($T.Panel + ' — ' + $T.PanelHint) 'panel' 168 116 $null
    $chStrip = New-TfChoice ($T.Strip + ' — ' + $T.StripHint) 'strip' 168 116 $null
    foreach ($c in $chPanel, $chStrip) {
        $c.Font = New-Object Drawing.Font('Segoe UI', ([single]9))
        $c.Add_CheckedChanged({ if ($this.Checked) { $state.Style = [string]$this.Tag; $rowLang.Enabled = ($state.Style -ne 'strip'); $langNote.Visible = ($state.Style -eq 'strip'); Update-TfPreview } })
        $rowStyle.Controls.Add($c)
    }
    $p2.Controls.Add((New-TfLabel $T.Lang 0 282 360 22 $cDim $null))
    $rowLang = New-TfRow 0 306 360 40; $p2.Controls.Add($rowLang)
    foreach ($l in @(@('ru', $T.Ru), @('en', $T.En))) {
        $c = New-TfChoice $l[1] $l[0] 168 38 $null
        $c.Add_CheckedChanged({ if ($this.Checked) { $state.Language = [string]$this.Tag; Update-TfStyleImages; Update-TfPreview } })
        $rowLang.Controls.Add($c)
    }
    $langNote = New-TfLabel $T.StripLang 0 306 360 40 $cDim (New-Object Drawing.Font('Segoe UI', ([single]9)))
    $langNote.Visible = $false; $p2.Controls.Add($langNote); $langNote.BringToFront()
    $bInstall2 = New-TfButton $T.Install 0 352 150 $true
    $bBack = New-TfButton $T.Back 160 352 120 $false
    $p2.Controls.AddRange(@($bInstall2, $bBack))

    function Update-TfStyleImages {
        try {
            $ctx = New-TfContext $state.Resolution $CpuName $hw
            foreach ($c in $chPanel, $chStrip) {
                $ovl = Get-TfLayout $state.Resolution ([string]$c.Tag) $state.Language
                $img = New-TfScreen (TfPx 150) (TfPx 84) $ovl $screenH[$state.Resolution] $ctx $false ''
                $old = $c.Image; $c.Image = $img; $c.TextImageRelation = [Windows.Forms.TextImageRelation]::ImageAboveText
                if ($old) { $old.Dispose() }
            }
        } catch { }
    }

    # ---------- wiring ----------
    $bInstall1.Add_Click({ $state.Result = 'install'; $form.Close() })
    $bInstall2.Add_Click({ $state.Result = 'install'; $form.Close() })
    $bCancel.Add_Click({ $form.Close() })
    $bCustom.Add_Click({ $p1.Visible = $false; $p2.Visible = $true; $form.AcceptButton = $bInstall2; $form.CancelButton = $bBack; foreach ($c in $rowRes.Controls) { if ($c.Checked) { $c.Focus() } } })
    $bBack.Add_Click({ Update-TfSummary; $p2.Visible = $false; $p1.Visible = $true; $form.AcceptButton = $bInstall1; $form.CancelButton = $bCancel; $bInstall1.Focus() })
    $form.AcceptButton = $bInstall1
    $form.CancelButton = $bCancel

    foreach ($c in $rowRes.Controls) { if ([string]$c.Tag -eq $state.Resolution) { $c.Checked = $true } }
    $chPanel.Checked = $true
    foreach ($c in $rowLang.Controls) { if ([string]$c.Tag -eq $state.Language) { $c.Checked = $true } }
    Update-TfSummary
    $form.ResumeLayout($false)
    $form.Add_Shown({ Update-TfStyleImages; Update-TfPreview; $form.Activate() })
    [void]$form.ShowDialog()
    $form.Dispose()

    if ($state.Result -ne 'install') { return $null }
    $lang = if ($state.Style -eq 'strip') { 'en' } else { $state.Language }
    return [pscustomobject]@{ Resolution = $state.Resolution; Style = $state.Style; Language = $lang }
}
