# Copyright (c) 2026 ishesensei. Personal use only. See https://github.com/ishesensei/llr-bridge/blob/main/LICENSE
<#
  LLR Control - guided setup + tools (Windows GUI).
  Start it with "LLR Control.bat". Engine: setup_llr_control.py in the same folder.
#>
param([switch]$Elevated)

# ---------------- admin (needed to install Python and to let the phone download the bridge) ----------------
function Test-Admin { ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) }
if (-not (Test-Admin) -and -not $Elevated) {
  try {
    Start-Process powershell.exe -Verb RunAs -WindowStyle Hidden -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-WindowStyle','Hidden','-File',"`"$($MyInvocation.MyCommand.Path)`"",'-Elevated')
    exit
  } catch { }   # user said No -> run without admin
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()
trap { [System.Windows.Forms.MessageBox]::Show("LLR Control hit an error:`n`n" + $_.Exception.Message + "`n`nTake a screenshot of this and send it to your AI.", 'LLR Control') | Out-Null; break }

$Here  = Split-Path -Parent $MyInvocation.MyCommand.Path
$licensePath = Join-Path (Split-Path -Parent $Here) 'LICENSE'
$terms = Get-Content -LiteralPath $licensePath -Raw -Encoding UTF8 -ErrorAction Stop
if ($terms -notmatch '^LLR-Bridge Personal Use License v1\.3\r?\n') {
  throw 'Missing or incompatible LICENSE. Extract the complete release.'
}
$dialog = New-Object Windows.Forms.Form
$dialog.Text = 'LLR-Bridge | Personal Use License v1.3'
$dialog.Size = New-Object Drawing.Size(720, 620)
$dialog.MinimumSize = New-Object Drawing.Size(480, 360)
$dialog.StartPosition = 'CenterScreen'
$viewer = New-Object Windows.Forms.TextBox
$viewer.Multiline = $true
$viewer.ReadOnly = $true
$viewer.ScrollBars = 'Vertical'
$viewer.Dock = 'Fill'
$viewer.Text = $terms -replace "\r?\n", "`r`n"
$viewer.Select(0,0)
$actions = New-Object Windows.Forms.FlowLayoutPanel
$actions.Dock = 'Bottom'
$actions.AutoSize = $true
$decline = New-Object Windows.Forms.Button
$decline.Text = 'Decline and exit'
$decline.AutoSize = $true
$decline.DialogResult = 'Cancel'
$accept = New-Object Windows.Forms.Button
$accept.Text = 'I accept the license and risks'
$accept.AutoSize = $true
$accept.DialogResult = 'OK'
$actions.Controls.AddRange(@($decline, $accept))
$dialog.Controls.Add($viewer)
$dialog.Controls.Add($actions)
$dialog.CancelButton = $decline
$dialog.ActiveControl = $decline
try { $decision = $dialog.ShowDialog() } finally { $dialog.Dispose() }
if ($decision -ne [Windows.Forms.DialogResult]::OK) { exit }
try { Get-ChildItem -LiteralPath $Here -File | Unblock-File } catch {}
$S = @{
  Here    = $Here
  Setup   = (Join-Path $Here 'setup_llr_control.py')
  Base    = (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'LLR-Control')
  Cfg     = (Join-Path $env:USERPROFILE '.llr_bridge.json')
  Py      = $null
  Page    = 0
  Done    = @{}
  Busy    = $false
  Cancel  = $false
  Admin   = (Test-Admin)
}
$S.Llr   = Join-Path $S.Base 'llr.py'
$S.Ready = Join-Path $S.Base 'phone\LLR_Remote_Bridge_READY.js'
$S.Guide = Join-Path $S.Base 'AI_GUIDE.md'

$C = @{
  Bg      = [Drawing.Color]::FromArgb(24,24,30)
  Side    = [Drawing.Color]::FromArgb(32,32,40)
  Card    = [Drawing.Color]::FromArgb(38,38,48)
  Text    = [Drawing.Color]::FromArgb(235,235,240)
  Dim     = [Drawing.Color]::FromArgb(150,150,165)
  Accent  = [Drawing.Color]::FromArgb(79,140,255)
  Green   = [Drawing.Color]::FromArgb(70,200,120)
  Red     = [Drawing.Color]::FromArgb(240,90,90)
  Yellow  = [Drawing.Color]::FromArgb(240,190,70)
  Btn2    = [Drawing.Color]::FromArgb(60,60,75)
}
$F = @{
  Title = New-Object Drawing.Font('Segoe UI', 18, [Drawing.FontStyle]::Bold)
  Body  = New-Object Drawing.Font('Segoe UI', 10.5)
  Bold  = New-Object Drawing.Font('Segoe UI', 10.5, [Drawing.FontStyle]::Bold)
  Big   = New-Object Drawing.Font('Segoe UI', 13, [Drawing.FontStyle]::Bold)
  Side  = New-Object Drawing.Font('Segoe UI', 10.5)
  Mono  = New-Object Drawing.Font('Consolas', 9.5)
}
$UI = @{}

# ---------------- helpers ----------------
function Log($t) {
  if (-not $UI.Log) { return }
  $UI.Log.AppendText(("[" + (Get-Date -Format 'HH:mm:ss') + "] " + $t + "`r`n"))
}
function Pump { [System.Windows.Forms.Application]::DoEvents() }
function Quote-Arg([string]$a) {
  if ($a -eq '') { return '""' }
  if ($a -notmatch '[\s"]') { return $a }
  return '"' + ($a -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"'
}
function Refresh-Path {
  $m = [Environment]::GetEnvironmentVariable('Path','Machine'); $u = [Environment]::GetEnvironmentVariable('Path','User')
  $env:Path = "$m;$u"
}
# run a program, keep the window responsive, return output
function Run-Exe([string]$file, [string[]]$argList, [int]$timeoutSec = 120) {
  $psi = New-Object Diagnostics.ProcessStartInfo
  $psi.FileName = $file
  $psi.Arguments = (@($argList) | ForEach-Object { Quote-Arg $_ }) -join ' '
  $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
  $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
  $psi.StandardOutputEncoding = [Text.Encoding]::UTF8; $psi.StandardErrorEncoding = [Text.Encoding]::UTF8
  $psi.EnvironmentVariables['PYTHONIOENCODING'] = 'utf-8'
  $psi.WorkingDirectory = $(if (Test-Path $S.Base) { $S.Base } else { $S.Here })
  try { $p = [Diagnostics.Process]::Start($psi) } catch { return [pscustomobject]@{ Code = -1; Out = ''; Err = $_.Exception.Message } }
  $o = $p.StandardOutput.ReadToEndAsync(); $e = $p.StandardError.ReadToEndAsync()
  $sw = [Diagnostics.Stopwatch]::StartNew()
  while (-not $p.HasExited) {
    Pump; Start-Sleep -Milliseconds 40
    if ($sw.Elapsed.TotalSeconds -gt $timeoutSec) { try { $p.Kill() } catch {}; break }
  }
  try { $p.WaitForExit(3000) | Out-Null } catch {}
  return [pscustomobject]@{ Code = $p.ExitCode; Out = $o.Result; Err = $e.Result }
}
function Run-Py([string[]]$argList, [int]$timeoutSec = 120) {
  if (-not $S.Py) { return [pscustomobject]@{ Code = -1; Out = ''; Err = 'Python not found' } }
  $pre = @(); if ($S.Py.Count -gt 1) { $pre = $S.Py[1..($S.Py.Count-1)] }
  return Run-Exe $S.Py[0] (@($pre) + @($argList)) $timeoutSec
}
function Find-Python {
  Refresh-Path
  $cands = [System.Collections.ArrayList]@()
  foreach ($cand in @('py -3', 'python', 'python3')) {
    $c = [string[]]($cand -split ' ')
    $cmd = Get-Command $c[0] -ErrorAction SilentlyContinue
    if ($cmd -and $cmd.Source -notlike '*\WindowsApps\*') { [void]$cands.Add($c) }
  }
  foreach ($glob in @("$env:LOCALAPPDATA\Programs\Python\Python3*\python.exe", "C:\Program Files\Python3*\python.exe")) {
    Get-Item $glob -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | ForEach-Object { [void]$cands.Add(@($_.FullName)) }
  }
  foreach ($c in $cands) {
    $pre = @(); if ($c.Count -gt 1) { $pre = $c[1..($c.Count-1)] }
    $r = Run-Exe $c[0] (@($pre) + @('-c', 'import sys;print(sys.version_info[0])')) 20
    if ("$($r.Out)".Trim() -eq '3') { $S.Py = $c; return $true }
  }
  $S.Py = $null; return $false
}
function Get-WifiGateway {
  try {
    $cfg = Get-NetIPConfiguration -ErrorAction SilentlyContinue | Where-Object { $_.IPv4DefaultGateway -and $_.NetAdapter.Status -eq 'Up' } | Sort-Object { if ($_.InterfaceAlias -match 'Wi-?Fi|Wireless') { 0 } else { 1 } } | Select-Object -First 1
    if ($cfg -and $cfg.IPv4DefaultGateway.NextHop) { return $cfg.IPv4DefaultGateway.NextHop }
  } catch {}
  return ''
}
function Ensure-Qr {
  if ($S.QrReady) { return $true }
  $chk = Run-Py @('-c', 'import qrcode;print("OK")') 20
  if ("$($chk.Out)".Trim() -eq 'OK') { $S.QrReady = $true; return $true }
  if (-not $S.QrTried) {
    $S.QrTried = $true; Log 'Installing QR-code helper (qrcode)...'
    Run-Py @('-m','pip','install','--user','--quiet','--disable-pip-version-check','qrcode') 180 | Out-Null
    $chk2 = Run-Py @('-c', 'import qrcode;print("OK")') 20
    if ("$($chk2.Out)".Trim() -eq 'OK') { $S.QrReady = $true; return $true }
  }
  return $false
}
function Have-Node { Refresh-Path; return [bool](Get-Command node -ErrorAction SilentlyContinue) }
function Get-Cfg { if (Test-Path $S.Cfg) { try { return (Get-Content $S.Cfg -Raw | ConvertFrom-Json) } catch {} }; return $null }
function Cfg-Ip { $c = Get-Cfg; if ($c -and $c.host) { return ($c.host -split ':')[0] }; return '' }
function Is-SetUp { return ((Test-Path $S.Llr) -and (Test-Path $S.Ready) -and (Get-Cfg)) }
function Ping-Detail {
  $r = Run-Py @($S.Llr, 'ping') 25
  $txt = ("$($r.Out)`n$($r.Err)").Trim()
  return [pscustomobject]@{ Ok = ("$($r.Out)" -match 'pong v4'); Msg = $txt }
}
function Ping-Phone { return (Ping-Detail).Ok }
function Wait-Proc($p) { while (-not $p.HasExited) { Pump; Start-Sleep -Milliseconds 100 } }

# ---------------- UI building blocks (all added to the content area) ----------------
function Add-Ctl($ctl) { $UI.Content.Controls.Add($ctl) | Out-Null; return $ctl }
function Add-Title($t) {
  $l = New-Object Windows.Forms.Label; $l.Text = $t; $l.Font = $F.Title; $l.ForeColor = $C.Text; $l.AutoSize = $true
  $l.Margin = New-Object Windows.Forms.Padding(0,0,0,10); Add-Ctl $l | Out-Null
}
function Add-Text($t, $color = $null, $font = $null) {
  $l = New-Object Windows.Forms.Label; $l.Text = $t; $l.AutoSize = $true
  $l.MaximumSize = New-Object Drawing.Size(700, 0)
  $l.Font = $(if ($font) { $font } else { $F.Body }); $l.ForeColor = $(if ($color) { $color } else { $C.Text })
  $l.Margin = New-Object Windows.Forms.Padding(0,2,0,8); return (Add-Ctl $l)
}
function Add-Status($t, $color) { $l = Add-Text $t $color $F.Big; return $l }
function Set-Status($label, $t, $color) { if ($label) { $label.Text = $t; $label.ForeColor = $color } }
# button: $action is a scriptblock stored in Tag, run with error protection
function Add-Btn($t, [scriptblock]$action, $primary = $true, $w = 300, [switch]$Always) {
  $b = New-Object Windows.Forms.Button; $b.Text = $t; $b.Width = $w; $b.Height = 42
  $b.FlatStyle = 'Flat'; $b.FlatAppearance.BorderSize = 0; $b.Font = $F.Bold; $b.ForeColor = [Drawing.Color]::White
  $b.BackColor = $(if ($primary) { $C.Accent } else { $C.Btn2 }); $b.Cursor = 'Hand'
  $b.Margin = New-Object Windows.Forms.Padding(0,4,0,8); $b.Tag = $action
  if ($Always) {
    $b.Add_Click({ param($sender, $ev) try { & $sender.Tag } catch { Log ("Error: " + $_.Exception.Message) } })
    return (Add-Ctl $b)
  }
  $b.Add_Click({ param($sender, $ev)
    if ($S.Busy) { return }
    $S.Busy = $true; $UI.Form.Cursor = 'WaitCursor'; $UI.Next.Enabled = $false; $UI.Back.Enabled = $false
    try { & $sender.Tag } catch { Log ("Error: " + $_.Exception.Message); [Windows.Forms.MessageBox]::Show("Something went wrong:`n`n" + $_.Exception.Message, "LLR Control") | Out-Null }
    finally { $S.Busy = $false; $UI.Form.Cursor = 'Default'; Update-Nav }
  })
  return (Add-Ctl $b)
}
function Add-Box($text, $w = 300) {
  $t = New-Object Windows.Forms.TextBox; $t.Text = $text; $t.Width = $w; $t.Font = $F.Big
  $t.BackColor = $C.Card; $t.ForeColor = $C.Text; $t.BorderStyle = 'FixedSingle'
  $t.Margin = New-Object Windows.Forms.Padding(0,4,0,8); return (Add-Ctl $t)
}
function Add-Pic($w, $h) {
  $p = New-Object Windows.Forms.PictureBox; $p.Width = $w; $p.Height = $h; $p.SizeMode = 'Zoom'; $p.BackColor = $C.Bg
  $p.Margin = New-Object Windows.Forms.Padding(0,4,0,8); return (Add-Ctl $p)
}
function Valid-Ip($ip) { return ($ip -match '^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$') }

function Show-QR($pic, $text) {
  $r = Run-Py @($S.Setup, '--qr', $text) 30
  $rows = @("$($r.Out)" -split "`r?`n" | Where-Object { $_ -match '^[01]+$' })
  if ($rows.Count -lt 10) { $pic.Visible = $false; return $false }
  $n = $rows.Count; $sc = [Math]::Max(2, [Math]::Floor(260 / $n))
  $bmp = New-Object Drawing.Bitmap ($n * $sc), ($n * $sc)
  $g = [Drawing.Graphics]::FromImage($bmp); $g.Clear([Drawing.Color]::White)
  for ($y = 0; $y -lt $n; $y++) { $row = $rows[$y]
    for ($x = 0; $x -lt $row.Length; $x++) { if ($row[$x] -eq '1') { $g.FillRectangle([Drawing.Brushes]::Black, $x * $sc, $y * $sc, $sc, $sc) } } }
  $g.Dispose(); $pic.Image = $bmp; $pic.Width = $n * $sc; $pic.Height = $n * $sc; $pic.Visible = $true
  return $true
}

# ---------------- pages ----------------
$Pages = @(
  @{ Name = 'Welcome'; Show = {
      Add-Title 'Welcome to LLR Control'
      Add-Text "This tool connects your PC to Lightning Launcher Revival (LLR) on your phone, over your home Wi-Fi.`n`nWhen it's done, an acknowledged HiveMind session can read and edit LLR scripts and take screenshots of your launcher."
      Add-Text "What you need:" $C.Text $F.Bold
      Add-Text "  -  Lightning Launcher Revival with HiveMind running and AgentGuide installed`n  -  Phone and PC on the SAME Wi-Fi`n  -  About 10 minutes"
      Add-Text "The steps are on the left. Press Next to start. You can always come back to any step." $C.Dim
      if (Is-SetUp) {
        Add-Text "This PC is already set up." $C.Green $F.Bold
        Add-Btn 'Go to Tools' { Show-Page 8 } $false | Out-Null
      }
      $S.Done[0] = $true
    } }

  @{ Name = 'Install tools'; Show = {
      Add-Title 'Step 1 - Install the helper programs'
      Add-Text "The tool needs Python (a free program) to talk to the phone. Node.js is optional: it lets the AI check scripts for mistakes before sending them.`n`nIf something is missing, press the button and wait. An install window may open - just let it finish."
      $UI.PyStat = Add-Status 'Checking Python...' $C.Dim
      $UI.PyBtn  = Add-Btn 'Install Python' {
        Set-Status $UI.PyStat 'Installing Python... (this can take a few minutes)' $C.Yellow
        if (Get-Command winget -ErrorAction SilentlyContinue) {
          $p = Start-Process winget -ArgumentList 'install -e --id Python.Python.3.12 --accept-package-agreements --accept-source-agreements' -PassThru
          Wait-Proc $p
        } else {
          [Windows.Forms.MessageBox]::Show("Your Windows can't install it automatically.`n`nThe Python download page will open. Download it, run it, and TICK 'Add python.exe to PATH' on the first screen. Then come back and press 'Check again'.", 'Install Python') | Out-Null
          Start-Process 'https://www.python.org/downloads/'
        }
        Check-Tools
      }
      $UI.NodeStat = Add-Status 'Checking Node.js...' $C.Dim
      $UI.NodeBtn  = Add-Btn 'Install Node.js (optional)' {
        Set-Status $UI.NodeStat 'Installing Node.js...' $C.Yellow
        if (Get-Command winget -ErrorAction SilentlyContinue) {
          $p = Start-Process winget -ArgumentList 'install -e --id OpenJS.NodeJS.LTS --accept-package-agreements --accept-source-agreements' -PassThru
          Wait-Proc $p
        } else { Start-Process 'https://nodejs.org/' }
        Check-Tools
      } $false
      Add-Btn 'Check again' { Check-Tools } $false 200 | Out-Null
    }; Auto = { Check-Tools } }

  @{ Name = 'Your phone'; Show = {
      Add-Title "Step 2 - Your phone's address"
      Add-Text "On your PHONE:" $C.Text $F.Bold
      Add-Text "1.  Install Lightning Launcher Revival and set it as your home screen app.`n2.  Connect to the same Wi-Fi (or your phone's Wi-Fi hotspot) as this PC.`n3.  Open  Settings  ->  Wi-Fi  ->  tap your network  ->  find 'IP address' (e.g. 192.168.1.23).`n     Using phone hotspot? Usually the PC's Wi-Fi gateway IP is your phone."
      Add-Text "Type that IP address here:" $C.Text $F.Bold
      $UI.IpBox = Add-Box (Cfg-Ip) 260
      $gw = Get-WifiGateway
      if ($gw) {
        $gwCap = $gw
        Add-Btn ("Use Wi-Fi gateway / hotspot IP ($gwCap)") { $UI.IpBox.Text = $gwCap } $false 340 -Always | Out-Null
      }
      $UI.IpStat = Add-Text '' $C.Dim
      $UI.IpBox.Add_TextChanged({ Update-Nav })
    }; Next = {
      $ip = $UI.IpBox.Text.Trim()
      if (-not (Valid-Ip $ip)) { Set-Status $UI.IpStat "That doesn't look like an IP address (example: 192.168.1.23)." $C.Red; return $false }
      $S.Ip = $ip; $S.Done[2] = $true; return $true
    } }

  @{ Name = 'Create key & files'; Show = {
      Add-Title 'Step 3 - Create your secret key and files'
      Add-Text "This creates:`n  -  a folder:  $($S.Base)`n  -  a secret key that allows clients to access the phone`n  -  the 'bridge' script for the phone, with your key inside"
      Add-Text "Never share the key or the bridge script with anyone." $C.Yellow
      $UI.MkStat = Add-Status '' $C.Dim
      Add-Btn 'Create my setup' { Do-Create } | Out-Null
      if ((Is-SetUp) -and -not ($S.Ip -and $S.Ip -ne (Cfg-Ip))) { Set-Status $UI.MkStat ('Already created  ✓  (phone: ' + (Get-Cfg).host + ')') $C.Green; $S.Done[3] = $true }
    }; Auto = { if ($S.Ip -and (($S.Ip -ne (Cfg-Ip)) -or -not (Is-SetUp))) { Do-Create } } }

  @{ Name = 'Put bridge on phone'; Show = {
      Add-Title 'Step 4 - Put the bridge script on your phone'
      Add-Text "The 'bridge' is a small script that runs inside LLR and lets this PC talk to it. Let's send it to the phone."
      Add-Btn 'Send the bridge to my phone' { Do-Share } | Out-Null
      $UI.ShStat = Add-Status '' $C.Dim
      $UI.QR = Add-Pic 260 260; $UI.QR.Visible = $false
      $UI.Url = Add-Box '' 620; $UI.Url.ReadOnly = $true; $UI.Url.Visible = $false
      Add-Text "Then on your PHONE:" $C.Text $F.Bold
      Add-Text "1.  Scan the QR code with the phone camera (or type the link into Chrome). A page full of code opens.`n2.  Long-press the text  ->  Select all  ->  Copy.`n3.  Open LLR's  Script manager  ->  make a NEW script named   LLR_Remote_Bridge`n4.  Paste  ->  Save.`n5.  Run the script. A message appears:  'Bridge v4 ON -> <ip>:8765'.`n6.  Settings -> Apps -> Lightning Launcher -> Battery -> Unrestricted  (so Android doesn't stop it)."
      Add-Text "Keep the configured script private. Use a trusted private network only. Never paste it into a chat." $C.Dim
      Add-Btn 'Copy the bridge script instead' {
        if (-not (Test-Path $S.Ready)) { Set-Status $UI.ShStat 'Do step 3 first.' $C.Red; return }
        $S.Cancel = $true
        [Windows.Forms.Clipboard]::SetText((Get-Content $S.Ready -Raw)); Set-Status $UI.ShStat 'Copied. Paste it on the phone, then clear your clipboard.' $C.Green
        if ($UI.QR) { $UI.QR.Visible = $false }; $S.Done[4] = $true
      } $false 300 -Always | Out-Null
      Add-Text "When the phone shows 'Bridge v4 ON', press Next." $C.Dim
    } }

  @{ Name = 'Test connection'; Show = {
      Add-Title 'Step 5 - Test the connection'
      Add-Text "Make sure the bridge script is running on the phone (you saw 'Bridge v4 ON'). Then press Test."
      $UI.TStat = Add-Status '' $C.Dim
      $UI.TInfo = Add-Text '' $C.Dim
      Add-Btn 'Test connection' { Do-Test } | Out-Null
    } }

  @{ Name = 'Copy scripts to PC'; Show = {
      Add-Title 'Step 6 - Copy your LLR scripts to the PC'
      Add-Text "This copies every LLR script from the phone into:`n$($S.Base)\scripts`n`nThe AI edits these copies and sends changes back to the phone. A backup copy is kept too. Scripts that contain your secret key are skipped."
      $UI.PStat = Add-Status '' $C.Dim
      Add-Text "First join and acknowledge in the control folder (see AGENTS.md). Enter that agent name below."
      $UI.PullAgent = Add-Box '' 260
      Add-Btn 'Copy my scripts to the PC' {
        Set-Status $UI.PStat 'Copying...' $C.Yellow
        $c = Get-Cfg; $r = Run-Py @($S.Setup, '--ip', $c.host, '--dir', $S.Base, '--yes', '--pull', '--agent', $UI.PullAgent.Text.Trim()) 300
        $lines = @("$($r.Out)" -split "`r?`n" | Where-Object { $_ -match 'Pulled|Skipped|failed|No answer|REJECTED' })
        $lines | ForEach-Object { Log $_.Trim() }
        if ("$($r.Out)" -match 'Pulled (\d+)') { Set-Status $UI.PStat ("Copied $($Matches[1]) scripts  ✓") $C.Green; $S.Done[6] = $true }
        else { Set-Status $UI.PStat "Check your agent name and session. See AGENTS.md." $C.Red }
      } | Out-Null
      Add-Text "You can skip this step and do it later from Tools." $C.Dim
    } }

  @{ Name = 'AI guide'; Show = {
      Add-Title 'Step 7 - Make the guide for your AI'
      Add-Text "This writes one file, AI_GUIDE.md, with everything an AI needs: how the connection works, the rules, the commands, and how to join HiveMind. Your secret key is never written into it."
      $UI.GStat = Add-Status '' $C.Dim
      Add-Btn 'Create the AI guide' { Do-Guide } | Out-Null
      Add-Btn 'Open the AI guide' { if (Test-Path $S.Guide) { Start-Process notepad.exe $S.Guide } } $false | Out-Null
      Add-Btn 'Open the folder' { if (Test-Path $S.Base) { Start-Process explorer.exe $S.Base } } $false | Out-Null
      Add-Text "Then: give the AI the file  AI_GUIDE.md  and tell it to work in the folder  $($S.Base)" $C.Text $F.Bold
    } }

  @{ Name = 'Tools'; Show = {
      Add-Title 'All done - Tools'
      Add-Text "Use these any time later." $C.Dim
      $UI.ToolStat = Add-Status '' $C.Dim
      Add-Btn 'Test connection' {
        $p = Ping-Detail
        if ($p.Ok) { Set-Status $UI.ToolStat 'Connected  ✓' $C.Green; Log $p.Msg }
        elseif ($p.Msg -match '10013') { Set-Status $UI.ToolStat 'Blocked locally (WinError 10013): Firewall or antivirus is blocking Python.' $C.Red; Log $p.Msg }
        elseif ($p.Msg -match 'bad token') { Set-Status $UI.ToolStat 'Key mismatch: re-send bridge script to phone (step 4).' $C.Red; Log $p.Msg }
        else { Set-Status $UI.ToolStat 'Not connected. Is the bridge running on the phone? Same Wi-Fi / IP?' $C.Red; Log $p.Msg }
      } | Out-Null
      Add-Text "Enter your acknowledged HiveMind agent name for screenshots."
      $UI.ShotAgent = Add-Box '' 260
      Add-Btn 'Take a screenshot of the launcher' {
        $out = Join-Path $S.Base ('shots\shot_' + (Get-Date -Format 'yyyyMMdd_HHmmss') + '.jpg')
        $r = Run-Py @($S.Llr, 'shot', $out, '0.5', '--agent', $UI.ShotAgent.Text.Trim()) 60
        if (Test-Path $out) { Set-Status $UI.ToolStat 'Screenshot saved  ✓' $C.Green; Start-Process $out } else { Set-Status $UI.ToolStat ("Screenshot failed: " + "$($r.Out)$($r.Err)".Trim()) $C.Red }
      } $false | Out-Null
      Add-Btn 'Refresh the AI guide' { $UI.GStat = $UI.ToolStat; Do-Guide } $false | Out-Null
      Add-Btn 'Copy scripts from the phone again' { Show-Page 6 } $false | Out-Null
      Add-Text "Phone got a new IP address? Type it and press Save:" $C.Text $F.Bold
      $UI.NewIp = Add-Box (Cfg-Ip) 260
      Add-Btn 'Save new IP' {
        $ip = $UI.NewIp.Text.Trim(); if (-not (Valid-Ip $ip)) { Set-Status $UI.ToolStat 'Not a valid IP address.' $C.Red; return }
        Run-Py @($S.Setup, '--ip', $ip, '--dir', $S.Base, '--yes') 60 | Out-Null
        if (Ping-Phone) { Set-Status $UI.ToolStat "Saved. Connected to $ip  ✓" $C.Green } else { Set-Status $UI.ToolStat "Saved $ip, but the phone isn't answering yet." $C.Yellow }
      } $false 200 | Out-Null
      Add-Btn 'Send the bridge to the phone again' { Show-Page 4 } $false | Out-Null
      Add-Btn 'Make a NEW secret key' {
        $a = [Windows.Forms.MessageBox]::Show("A new key means you must put the new bridge script on the phone again (step 4).`n`nContinue?", 'New key', 'YesNo')
        if ("$a" -ne 'Yes') { return }
        Run-Py @($S.Setup, '--ip', (Get-Cfg).host, '--dir', $S.Base, '--yes', '--new-token') 60 | Out-Null
        Log 'New key created. Put the new bridge on the phone.'; Show-Page 4
      } $false | Out-Null
      Add-Btn 'Open the folder' { if (Test-Path $S.Base) { Start-Process explorer.exe $S.Base } } $false | Out-Null
      Add-Text "After the phone restarts: open LLR and run  LLR_Remote_Bridge  again." $C.Dim
      $S.Done[8] = $true
    } }
)

# ---------------- actions ----------------
function Check-Tools {
  if (Find-Python) {
    Set-Status $UI.PyStat ('Python: installed  ✓') $C.Green; if ($UI.PyBtn) { $UI.PyBtn.Visible = $false }; $S.Done[1] = $true
    # QR code helper (small, optional)
    Ensure-Qr | Out-Null
  } else { Set-Status $UI.PyStat 'Python: not installed  ✗' $C.Red; if ($UI.PyBtn) { $UI.PyBtn.Visible = $true }; $S.Done[1] = $false }
  if (Have-Node) { Set-Status $UI.NodeStat 'Node.js: installed  ✓' $C.Green; if ($UI.NodeBtn) { $UI.NodeBtn.Visible = $false } }
  else { Set-Status $UI.NodeStat 'Node.js: not installed (optional)' $C.Yellow; if ($UI.NodeBtn) { $UI.NodeBtn.Visible = $true } }
  Update-Nav
}
function Do-Create {
  if (-not $S.Ip) { $S.Ip = Cfg-Ip }
  if (-not $S.Ip) { Set-Status $UI.MkStat 'Go back to step 2 and type the phone IP.' $C.Red; return }
  Set-Status $UI.MkStat 'Creating...' $C.Yellow
  $r = Run-Py @($S.Setup, '--ip', $S.Ip, '--dir', $S.Base, '--yes') 60
  if ((Test-Path $S.Ready) -and (Get-Cfg)) {
    $S.Done[3] = $true
    if ("$($r.Out)" -match 'OK  ->') { Set-Status $UI.MkStat 'Created  ✓   (the phone already answers!)' $C.Green }
    else { Set-Status $UI.MkStat 'Created  ✓   Next: put the bridge on the phone.' $C.Green }
  } else { Set-Status $UI.MkStat 'Failed to create. See the log below.' $C.Red; Log ("$($r.Out)$($r.Err)".Trim()) }
  Update-Nav
}
function Do-Share {
  if (-not (Test-Path $S.Ready)) { Set-Status $UI.ShStat 'Do step 3 first.' $C.Red; return }
  Ensure-Qr | Out-Null
  $rule = 'LLR_Control_OneTimeShare'
  if ($S.Admin) {
    try {
      Remove-NetFirewallRule -DisplayName $rule -ErrorAction SilentlyContinue
      New-NetFirewallRule -DisplayName $rule -Direction Inbound -Protocol TCP -LocalPort 8770 -Action Allow -Profile Any | Out-Null
    } catch { Log ('Firewall: ' + $_.Exception.Message) }
  }
  else { Log 'Not running as admin: Windows Firewall may block the phone. If it does, use "Copy the bridge script instead".' }
  $pre = @(); if ($S.Py.Count -gt 1) { $pre = $S.Py[1..($S.Py.Count-1)] }
  $psi = New-Object Diagnostics.ProcessStartInfo
  $psi.FileName = $S.Py[0]; $psi.Arguments = ((@($pre) + @('-u', $S.Setup, '--serve', '--dir', $S.Base)) | ForEach-Object { Quote-Arg $_ }) -join ' '
  $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
  $p = [Diagnostics.Process]::Start($psi)
  $S.Cancel = $false
  Set-Status $UI.ShStat 'Starting...' $C.Yellow
  try {
    $task = $p.StandardOutput.ReadLineAsync()
    while ($true) {
      Pump; Start-Sleep -Milliseconds 80
      if ($S.Cancel) { Log 'Wi-Fi link closed.'; break }
      if ($task.IsCompleted) {
        $line = $task.Result
        if ($line -eq $null) { break }
        if ($line -like 'URL *') {
          $url = $line.Substring(4).Trim(); $UI.Url.Text = $url; $UI.Url.Visible = $true
          $hasQr = Show-QR $UI.QR $url
          Set-Status $UI.ShStat $(if ($hasQr) { 'Scan this with your phone camera (works once, for 5 minutes):' } else { 'Type this link into Chrome on your phone (works once, for 5 minutes):' }) $C.Yellow
          Log "Waiting for the phone at $url"
        } elseif ($line -like 'SENT*') {
          Set-Status $UI.ShStat 'The phone downloaded the bridge  ✓   Now follow the phone steps below.' $C.Green
          $UI.QR.Visible = $false; $S.Done[4] = $true; Log 'Bridge sent to the phone.'
        } elseif ($line -like 'TIMEOUT*') {
          Set-Status $UI.ShStat 'Nothing was downloaded in 5 minutes. Press the button to try again.' $C.Red; $UI.QR.Visible = $false
        } elseif ($line -like 'ERROR*') {
          Set-Status $UI.ShStat $line $C.Red
        }
        $task = $p.StandardOutput.ReadLineAsync()
      }
      if ($p.HasExited -and $task.IsCompleted -and $task.Result -eq $null) { break }
    }
  } finally {
    try { if (-not $p.HasExited) { $p.Kill() } } catch {}
    if ($S.Admin) { Remove-NetFirewallRule -DisplayName $rule -ErrorAction SilentlyContinue }
  }
}
function Do-Test {
  Set-Status $UI.TStat 'Testing...' $C.Yellow; Set-Status $UI.TInfo '' $C.Dim
  $p = Ping-Detail
  if ($p.Ok) {
    Set-Status $UI.TStat 'Connected!  ✓  Bridge v4' $C.Green
    Set-Status $UI.TInfo 'Read AGENTS.md and join HiveMind for project access.' $C.Text
    Log ("Connected: " + $p.Msg)
    $S.Done[5] = $true
  } else {
    $msg = $p.Msg
    if ($msg) { Log ("Ping failed: " + $msg) }
    if ($msg -match 'bad token') {
      Set-Status $UI.TStat 'The phone answered, but the key does not match  ✗' $C.Red
      Set-Status $UI.TInfo "The bridge on the phone is not the one from this PC. Do step 4 again (paste the NEW script into LLR_Remote_Bridge, save, run it twice: once to stop, once to start)." $C.Text
    } elseif ($msg -match '10013') {
      Set-Status $UI.TStat 'Blocked on this PC (WinError 10013)  ✗' $C.Red
      Set-Status $UI.TInfo "Windows Firewall, an antivirus, or a sandbox blocked Python from opening a network socket. Allow Python on Private/Public networks in Windows Firewall, then click Test again." $C.Text
    } else {
      Set-Status $UI.TStat 'No answer from the phone  ✗' $C.Red
      Set-Status $UI.TInfo ("Check:`n  -  On the phone, run LLR_Remote_Bridge - you must see 'Bridge v4 ON'.`n  -  Phone and PC on the same Wi-Fi (or phone hotspot).`n  -  The IP in the toast matches step 2 (now: " + (Cfg-Ip) + "). If not, go to step 2 and fix it.`n  -  Details: " + $msg) $C.Text
    }
  }
}
function Do-Guide {
  Set-Status $UI.GStat 'Creating the guide...' $C.Yellow
  $c = Get-Cfg; if (-not $c) { Set-Status $UI.GStat 'Do step 3 first.' $C.Red; return }
  $r = Run-Py @($S.Setup, '--ip', $c.host, '--dir', $S.Base, '--yes', '--guide') 120
  if (Test-Path $S.Guide) {
    if ("$($r.Out)" -match 'OK  ->') { Set-Status $UI.GStat 'AI guide created  ✓' $C.Green } else { Set-Status $UI.GStat 'Guide created. Test the connection to the v4 bridge.' $C.Yellow }
    $S.Done[7] = $true; Log ("Guide: " + $S.Guide)
  } else { Set-Status $UI.GStat 'Could not create the guide.' $C.Red; Log ("$($r.Out)$($r.Err)".Trim()) }
}

# ---------------- navigation ----------------
function Update-Nav {
  if (-not $UI.Next) { return }
  $i = $S.Page
  $UI.Back.Enabled = ($i -gt 0) -and -not $S.Busy
  $UI.Next.Text = $(if ($i -ge $Pages.Count - 1) { 'Close' } else { 'Next  >' })
  $ok = $true
  if ($i -eq 1) { $ok = [bool]$S.Py }
  if ($i -eq 2 -and $UI.IpBox) { $ok = Valid-Ip $UI.IpBox.Text.Trim() }
  if ($i -eq 3) { $ok = [bool](Is-SetUp) }
  $UI.Next.Enabled = $ok -and -not $S.Busy
  for ($k = 0; $k -lt $Pages.Count; $k++) {
    $l = $UI.Steps[$k]; $mark = $(if ($S.Done[$k]) { '✓ ' } else { '   ' })
    $l.Text = $mark + $Pages[$k].Name
    if ($k -eq $i) { $l.BackColor = $C.Accent; $l.ForeColor = [Drawing.Color]::White }
    else { $l.BackColor = $C.Side; $l.ForeColor = $(if ($S.Done[$k]) { $C.Green } else { $C.Dim }) }
  }
}
function Show-Page([int]$i) {
  if ($i -gt 1 -and -not $S.Py) { Find-Python | Out-Null }
  if ($i -gt 1 -and -not $S.Py) { $i = 1 }
  $S.Page = $i
  $UI.Content.SuspendLayout(); $UI.Content.Controls.Clear()
  foreach ($k in @('IpBox','QR','Url','GStat','PyBtn','NodeBtn','PyStat','NodeStat')) { $UI[$k] = $null }
  & $Pages[$i].Show | Out-Null
  $UI.Content.ResumeLayout(); $UI.Content.AutoScrollPosition = New-Object Drawing.Point(0,0)
  Update-Nav
  if ($Pages[$i].Auto) {
    $S.Busy = $true; $UI.Form.Cursor = 'WaitCursor'; Update-Nav
    try { & $Pages[$i].Auto | Out-Null } catch { Log ("Error: " + $_.Exception.Message) }
    finally { $S.Busy = $false; $UI.Form.Cursor = 'Default'; Update-Nav }
  }
}

# ---------------- window ----------------
$form = New-Object Windows.Forms.Form
$form.Text = 'LLR Control  -  Setup'; $form.ClientSize = New-Object Drawing.Size(1020, 700)
$form.StartPosition = 'CenterScreen'; $form.BackColor = $C.Bg; $form.ForeColor = $C.Text
$form.FormBorderStyle = 'FixedSingle'; $form.MaximizeBox = $false; $form.Font = $F.Body
$UI.Form = $form

$side = New-Object Windows.Forms.Panel; $side.Dock = 'Left'; $side.Width = 240; $side.BackColor = $C.Side
$form.Controls.Add($side)
$logo = New-Object Windows.Forms.Label; $logo.Text = "LLR Control"; $logo.Font = $F.Big; $logo.ForeColor = $C.Text
$logo.Location = New-Object Drawing.Point(18, 18); $logo.AutoSize = $true; $side.Controls.Add($logo)
$sub = New-Object Windows.Forms.Label; $sub.Text = "control your launcher from this PC"; $sub.ForeColor = $C.Dim
$sub.Location = New-Object Drawing.Point(20, 48); $sub.AutoSize = $true; $sub.Font = New-Object Drawing.Font('Segoe UI', 8.5); $side.Controls.Add($sub)
$UI.Steps = @()
for ($k = 0; $k -lt $Pages.Count; $k++) {
  $l = New-Object Windows.Forms.Label; $l.Font = $F.Side; $l.AutoSize = $false; $l.Size = New-Object Drawing.Size(240, 40)
  $l.Location = New-Object Drawing.Point(0, (90 + $k * 44)); $l.TextAlign = 'MiddleLeft'; $l.Padding = New-Object Windows.Forms.Padding(18,0,0,0)
  $l.Cursor = 'Hand'; $l.Tag = $k
  $l.Add_Click({ param($s2, $e2) if (-not $S.Busy) { Show-Page ([int]$s2.Tag) } })
  $side.Controls.Add($l); $UI.Steps += $l
}

$content = New-Object Windows.Forms.FlowLayoutPanel
$content.FlowDirection = 'TopDown'; $content.WrapContents = $false; $content.AutoScroll = $true
$content.Location = New-Object Drawing.Point(270, 20); $content.Size = New-Object Drawing.Size(730, 500); $content.BackColor = $C.Bg
$form.Controls.Add($content); $UI.Content = $content

$log = New-Object Windows.Forms.TextBox; $log.Multiline = $true; $log.ReadOnly = $true; $log.ScrollBars = 'Vertical'
$log.Location = New-Object Drawing.Point(270, 530); $log.Size = New-Object Drawing.Size(730, 100)
$log.BackColor = $C.Card; $log.ForeColor = $C.Dim; $log.BorderStyle = 'None'; $log.Font = $F.Mono
$form.Controls.Add($log); $UI.Log = $log

$back = New-Object Windows.Forms.Button; $back.Text = '<  Back'; $back.Size = New-Object Drawing.Size(130, 42)
$back.Location = New-Object Drawing.Point(270, 645); $back.FlatStyle = 'Flat'; $back.FlatAppearance.BorderSize = 0
$back.BackColor = $C.Btn2; $back.ForeColor = [Drawing.Color]::White; $back.Font = $F.Bold
$back.Add_Click({ if ($S.Page -gt 0) { Show-Page ($S.Page - 1) } })
$form.Controls.Add($back); $UI.Back = $back

$next = New-Object Windows.Forms.Button; $next.Text = 'Next  >'; $next.Size = New-Object Drawing.Size(150, 42)
$next.Location = New-Object Drawing.Point(850, 645); $next.FlatStyle = 'Flat'; $next.FlatAppearance.BorderSize = 0
$next.BackColor = $C.Accent; $next.ForeColor = [Drawing.Color]::White; $next.Font = $F.Bold
$next.Add_Click({
  $i = $S.Page
  if ($i -ge $Pages.Count - 1) { $UI.Form.Close(); return }
  $pg = $Pages[$i]
  if ($pg.Next) { $ok = & $pg.Next; if (-not $ok) { return } }
  $S.Done[$i] = $true
  Show-Page ($i + 1)
})
$form.Controls.Add($next); $UI.Next = $next

Log ("Admin rights: " + $(if ($S.Admin) { 'yes' } else { 'no (sending the bridge over Wi-Fi may be blocked by the firewall)' }))
if (Is-SetUp) { $S.Done[3] = $true }
$form.Add_Shown({ Show-Page 0 })
[void][Windows.Forms.Application]::Run($form)
