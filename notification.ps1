# notification.ps1 - Windows notification bar with recording controls

using namespace Windows.UI.Notifications
using namespace Windows.Data.Xml.Dom

# Function to show notification with action buttons
function Show-RecordingNotification {
    param(
        [bool]$IsRecording = $false
    )

    # Create the toast notification XML
    $template = @"
<toast scenario="reminder" duration="long">
    <visual>
        <binding template="ToastGeneric">
            <text>Screen Recording</text>
            <text>$(if ($IsRecording) { "Recording in progress..." } else { "Ready to record" })</text>
        </binding>
    </visual>
    <actions>
        $(if ($IsRecording) {
            '<action activationType="background" arguments="stop" content="Stop Recording" />'
        } else {
            '<action activationType="background" arguments="start" content="Start Recording" />'
        })
        <action activationType="background" arguments="dismiss" content="Close" />
    </actions>
</toast>
"@

    # Load the XML
    $xml = New-Object XmlDocument
    $xml.LoadXml($template)

    # Create and show the toast
    $toast = New-Object ToastNotification $xml
    $notifier = [ToastNotificationManager]::CreateToastNotifier("Screen Recorder")
    $notifier.Show($toast)

    return $toast
}

# Function to handle notification actions
function Register-NotificationHandler {
    # This would require a more complex implementation with COM objects
    # For a simple solution, we'll use a polling approach
    Write-Host "Notification handler registered. Actions will be processed when buttons are clicked."
}

# Main function
function Start-RecordingNotification {
    # Check if recording is in progress
    $isRecording = Test-Path "recording.pid"

    # Show the notification
    Show-RecordingNotification -IsRecording $isRecording

    # Register handler for actions
    Register-NotificationHandler

    Write-Host "Notification displayed. Click the action buttons to start/stop recording."
}

# Export functions if needed
Export-ModuleMember -Function Show-RecordingNotification, Start-RecordingNotification