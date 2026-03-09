# setup.ps1 - Setup script for FFmpeg screen recording

# Prompt for storage directory
$directory = Read-Host "Enter the directory to store videos (e.g., C:\Recordings)"
if (-not (Test-Path $directory)) {
    try {
        New-Item -ItemType Directory -Path $directory -Force | Out-Null
        Write-Host "Directory created: $directory"
    } catch {
        Write-Host "Error creating directory: $_"
        exit 1
    }
} else {
    Write-Host "Directory exists: $directory"
}

# Detect monitors
Add-Type -AssemblyName System.Windows.Forms
$screens = [System.Windows.Forms.Screen]::AllScreens
Write-Host "Available screens/monitors:"
Write-Host "Choose the screen you want to record. This will capture the entire selected monitor at its native resolution."
for ($i = 0; $i -lt $screens.Count; $i++) {
    $screen = $screens[$i]
    Write-Host "$($i+1). $($screen.DeviceName) - Resolution: $($screen.Bounds.Width)x$($screen.Bounds.Height), Position: ($($screen.Bounds.X), $($screen.Bounds.Y))"
}

$screenChoice = Read-Host "Enter the screen number to record (1-$($screens.Count))"
if ($screenChoice -lt 1 -or $screenChoice -gt $screens.Count) {
    Write-Host "Invalid choice"
    exit 1
}
$selectedScreen = $screens[$screenChoice - 1]
$offsetX = $selectedScreen.Bounds.X
$offsetY = $selectedScreen.Bounds.Y
$width = $selectedScreen.Bounds.Width
$height = $selectedScreen.Bounds.Height

# List audio devices
Write-Host ""
Write-Host "Listing audio devices..."
$ffmpegOutput = & ffmpeg -list_devices true -f dshow -i dummy 2>&1
$audioDevices = @()
foreach ($line in $ffmpegOutput) {
    if ($line -match '"([^"]+)" \(audio\)') {
        $audioDevices += $matches[1]
    }
}

$hasStereoMix = $audioDevices | Where-Object { $_ -match "Stereo Mix|What U Hear|Wave Out|Loopback|CABLE Output" }

Write-Host ""
Write-Host "Available audio devices:"
for ($i = 0; $i -lt $audioDevices.Count; $i++) {
    $label = $audioDevices[$i]
    if ($label -match "Stereo Mix|What U Hear|Wave Out|Loopback|CABLE Output") {
        Write-Host "$($i+1). $label  <-- SYSTEM AUDIO (captures YouTube, browser, etc.)"
    } else {
        Write-Host "$($i+1). $label"
    }
}

if (-not $hasStereoMix) {
    Write-Host ""
    Write-Host "WARNING: No system audio device (Stereo Mix) detected!"
    Write-Host "To capture desktop/system audio (YouTube, browser, games):"
    Write-Host "  1. Right-click the speaker icon in taskbar -> Sounds -> Recording tab"
    Write-Host "  2. Right-click empty area -> check 'Show Disabled Devices'"
    Write-Host "  3. Right-click 'Stereo Mix' -> Enable"
    Write-Host "  4. Re-run this setup after enabling it"
    Write-Host ""
    Write-Host "Alternatively, install VB-Audio Virtual Cable (free):"
    Write-Host "  https://vb-audio.com/Cable/"
    Write-Host ""
}

Write-Host ""
Write-Host "Choose an audio device:"
Write-Host "  - For system audio (YouTube, browser): select Stereo Mix / CABLE Output"
Write-Host "  - For microphone only: select your microphone"
$audioChoice = Read-Host "Enter the audio device number (1-$($audioDevices.Count))"
if ($audioChoice -lt 1 -or $audioChoice -gt $audioDevices.Count) {
    Write-Host "Invalid choice"
    exit 1
}
$audioDevice = $audioDevices[$audioChoice - 1]

# Save config
$config = @{
    directory = $directory
    offsetX = $offsetX
    offsetY = $offsetY
    width = $width
    height = $height
    audioDevice = $audioDevice
    format = "mp4"
}
$config | ConvertTo-Json | Out-File -FilePath "config.json" -Encoding UTF8
Write-Host "Configuration saved to config.json"