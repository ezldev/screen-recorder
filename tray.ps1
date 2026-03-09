# tray.ps1 - System tray application for recording controls
# Manages FFmpeg directly — no external script dependency for start/stop.

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$script:ffmpegProcess = $null
$script:currentFile = $null
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $scriptDir

function Test-RecordingActive {
    return ($null -ne $script:ffmpegProcess -and -not $script:ffmpegProcess.HasExited)
}

function Start-Recording {
    if (Test-RecordingActive) {
        $trayIcon.ShowBalloonTip(3000, "Screen Recorder", "Recording is already in progress.", [System.Windows.Forms.ToolTipIcon]::Warning)
        return
    }

    $configPath = Join-Path $scriptDir "config.json"
    if (-not (Test-Path $configPath)) {
        [System.Windows.Forms.MessageBox]::Show("config.json not found. Use Configure to run setup first.", "Configuration Missing", [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Warning)
        return
    }

    $config = Get-Content $configPath | ConvertFrom-Json

    $directory = $config.directory
    if (-not (Test-Path $directory)) {
        New-Item -ItemType Directory -Path $directory -Force | Out-Null
    }

    $timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
    $baseName = "recording_$timestamp"
    $num = 1
    while (Test-Path "$directory\$baseName`_$("{0:D3}" -f $num).mp4") { $num++ }
    $filename = "$baseName`_$("{0:D3}" -f $num).mp4"
    $script:currentFile = Join-Path $directory $filename

    $ffmpegArgs = "-f gdigrab -offset_x $($config.offsetX) -offset_y $($config.offsetY) -video_size $($config.width)x$($config.height) -framerate 30 -i desktop -f dshow -i `"audio=$($config.audioDevice)`" -c:v libx264 -preset slow -crf 18 -c:a aac -movflags frag_keyframe+empty_moov `"$($script:currentFile)`""

    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = "ffmpeg"
    $psi.Arguments = $ffmpegArgs
    $psi.UseShellExecute = $false
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardError = $false
    $psi.RedirectStandardOutput = $false
    $psi.CreateNoWindow = $true

    try {
        $script:ffmpegProcess = [System.Diagnostics.Process]::Start($psi)
        Update-TrayIcon
        $trayIcon.ShowBalloonTip(3000, "Screen Recorder", "Recording started: $filename", [System.Windows.Forms.ToolTipIcon]::Info)
    } catch {
        [System.Windows.Forms.MessageBox]::Show("Failed to start FFmpeg: $_", "Recording Error", [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Error)
    }
}

function Stop-Recording {
    if (-not (Test-RecordingActive)) {
        $trayIcon.ShowBalloonTip(3000, "Screen Recorder", "No recording in progress.", [System.Windows.Forms.ToolTipIcon]::Warning)
        return
    }

    try {
        # Send 'q' to FFmpeg stdin for graceful shutdown (finalizes MP4)
        $script:ffmpegProcess.StandardInput.WriteLine("q")
        $script:ffmpegProcess.StandardInput.Flush()

        # Wait up to 10 seconds for FFmpeg to finalize
        $exited = $script:ffmpegProcess.WaitForExit(10000)
        if (-not $exited) {
            $script:ffmpegProcess.Kill()
        }

        $script:ffmpegProcess = $null
        Update-TrayIcon
        $trayIcon.ShowBalloonTip(3000, "Screen Recorder", "Recording stopped.", [System.Windows.Forms.ToolTipIcon]::Info)
    } catch {
        # Force kill as fallback
        try { $script:ffmpegProcess.Kill() } catch {}
        $script:ffmpegProcess = $null
        Update-TrayIcon
        $trayIcon.ShowBalloonTip(3000, "Screen Recorder", "Recording stopped (forced).", [System.Windows.Forms.ToolTipIcon]::Warning)
    }
}

function Open-Configure {
    Start-Process powershell -ArgumentList "-ExecutionPolicy Bypass -File `"$(Join-Path $scriptDir 'setup.ps1')`"" -Wait
    $trayIcon.ShowBalloonTip(3000, "Screen Recorder", "Configuration updated.", [System.Windows.Forms.ToolTipIcon]::Info)
}

function Update-TrayIcon {
    $isRecording = Test-RecordingActive
    if ($isRecording) {
        $trayIcon.Icon = [System.Drawing.SystemIcons]::Warning
        $trayIcon.Text = "Screen Recording - ACTIVE"
        $startMenuItem.Enabled = $false
        $stopMenuItem.Enabled = $true
    } else {
        $trayIcon.Icon = [System.Drawing.SystemIcons]::Information
        $trayIcon.Text = "Screen Recording - Ready"
        $startMenuItem.Enabled = $true
        $stopMenuItem.Enabled = $false
    }
}

# Create context menu
$contextMenu = New-Object System.Windows.Forms.ContextMenuStrip

$startMenuItem = New-Object System.Windows.Forms.ToolStripMenuItem
$startMenuItem.Text = "Start Recording"
$startMenuItem.Add_Click({ Start-Recording })
$contextMenu.Items.Add($startMenuItem) | Out-Null

$stopMenuItem = New-Object System.Windows.Forms.ToolStripMenuItem
$stopMenuItem.Text = "Stop Recording"
$stopMenuItem.Add_Click({ Stop-Recording })
$contextMenu.Items.Add($stopMenuItem) | Out-Null

$contextMenu.Items.Add("-") | Out-Null

$configMenuItem = New-Object System.Windows.Forms.ToolStripMenuItem
$configMenuItem.Text = "Configure..."
$configMenuItem.Add_Click({ Open-Configure })
$contextMenu.Items.Add($configMenuItem) | Out-Null

$contextMenu.Items.Add("-") | Out-Null

$exitMenuItem = New-Object System.Windows.Forms.ToolStripMenuItem
$exitMenuItem.Text = "Exit"
$exitMenuItem.Add_Click({
    if (Test-RecordingActive) { Stop-Recording }
    $trayIcon.Visible = $false
    [System.Windows.Forms.Application]::Exit()
})
$contextMenu.Items.Add($exitMenuItem) | Out-Null

# Create tray icon
$trayIcon = New-Object System.Windows.Forms.NotifyIcon
$trayIcon.ContextMenuStrip = $contextMenu
$trayIcon.Text = "Screen Recording"

Update-TrayIcon
$trayIcon.Visible = $true
$trayIcon.ShowBalloonTip(3000, "Screen Recorder", "Recording controls available in system tray.", [System.Windows.Forms.ToolTipIcon]::Info)

[System.Windows.Forms.Application]::Run()
[System.Windows.Forms.Application]::Run()