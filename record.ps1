# record.ps1 - Screen recording script with start/stop commands

param(
    [Parameter(Mandatory=$true)]
    [ValidateSet("start", "stop")]
    [string]$Action
)

if ($Action -eq "start") {
    if (-not (Test-Path "config.json")) {
        Write-Host "config.json not found. Run setup.ps1 first."
        exit 1
    }

    if (Test-Path "recording.pid") {
        Write-Host "Recording already in progress."
        exit 1
    }

    $config = Get-Content "config.json" | ConvertFrom-Json

    $directory = $config.directory
    $offsetX = $config.offsetX
    $offsetY = $config.offsetY
    $width = $config.width
    $height = $config.height
    $audioDevice = $config.audioDevice

    # Generate timestamp
    $timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
    $baseName = "recording_$timestamp"

    # Find next number
    $num = 1
    while (Test-Path "$directory\$baseName`_$("{0:D3}" -f $num).mp4") {
        $num++
    }
    $filename = "$baseName`_$("{0:D3}" -f $num).mp4"
    $fullPath = "$directory\$filename"

    # FFmpeg command
    $args = @(
        "-f", "gdigrab",
        "-offset_x", $offsetX,
        "-offset_y", $offsetY,
        "-video_size", "${width}x${height}",
        "-framerate", "30",
        "-i", "desktop",
        "-f", "dshow",
        "-i", "audio=`"$audioDevice`"",
        "-c:v", "libx264",
        "-preset", "slow",
        "-crf", "18",
        "-c:a", "aac",
        "-movflags", "frag_keyframe+empty_moov",
        $fullPath
    )

    Write-Host "Starting recording to $fullPath"
    $process = Start-Process -FilePath "ffmpeg" -ArgumentList $args -NoNewWindow -PassThru
    $process.Id | Out-File -FilePath "recording.pid" -Encoding UTF8
    # Ensure PID file is writable
    $pidFile = Get-Item "recording.pid"
    $pidFile.Attributes = $pidFile.Attributes -band (-bnot [System.IO.FileAttributes]::ReadOnly)
    Write-Host "Recording started. PID: $($process.Id). Use '.\record.ps1 stop' to stop."

} elseif ($Action -eq "stop") {
    if (-not (Test-Path "recording.pid")) {
        Write-Host "No recording in progress (recording.pid not found)."
        exit 1
    }

    $processId = [int](Get-Content "recording.pid")
    Write-Host "Stopping recording with PID: $processId"
    try {
        Stop-Process -Id $processId -Force -ErrorAction Stop
        Start-Sleep -Milliseconds 500
        # Clean up PID file
        $pidFile = Get-Item "recording.pid" -ErrorAction SilentlyContinue
        if ($pidFile) {
            $pidFile.Attributes = $pidFile.Attributes -band (-bnot [System.IO.FileAttributes]::ReadOnly)
            Remove-Item "recording.pid" -Force
        }
        Write-Host "Recording stopped."
    } catch {
        Write-Host "Error stopping recording: $_"
        if (-not (Get-Process -Id $processId -ErrorAction SilentlyContinue)) {
            $pidFile = Get-Item "recording.pid" -ErrorAction SilentlyContinue
            if ($pidFile) {
                $pidFile.Attributes = $pidFile.Attributes -band (-bnot [System.IO.FileAttributes]::ReadOnly)
                Remove-Item "recording.pid" -Force
            }
            Write-Host "PID file cleaned up (process was already stopped)."
        }
    }
}