<#
.SYNOPSIS
  Registers (or removes) a logon task that starts NoMoreBorder elevated, in the tray.

.DESCRIPTION
  NoMoreBorder has to run as administrator to resize games that run elevated, and
  its own "Start with Windows" option uses the Run key, which can't elevate. This
  task runs with highest privileges at logon, so there is no UAC prompt.

  The exe lives on a VeraCrypt drive that is mounted at logon, possibly after the
  task fires, so the task waits up to -WaitSeconds for the exe to appear first.

.EXAMPLE
  logon-task.ps1                 # install (run elevated)
  logon-task.ps1 -Uninstall      # remove (run elevated)
  logon-task.ps1 -DryRun         # show what would be registered; no admin needed
#>
param(
    [string]$ExePath = 'P:\Programs\NoMoreBorder\NoMoreBorder.exe',
    [int]$WaitSeconds = 300,
    [switch]$Uninstall,
    [switch]$DryRun
)
$ErrorActionPreference = 'Stop'
$TaskName = 'NoMoreBorder (elevated, tray)'

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    (New-Object Security.Principal.WindowsPrincipal $id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# PowerShell command the task runs: wait for the drive, then run NoMoreBorder in the tray.
# NoMoreBorder is a GUI exe, so '&' returns once it starts: the task then shows Ready while the app keeps running.
function Get-LaunchCommand([string]$exe, [int]$wait) {
    $q = $exe -replace "'", "''"
    "`$e='$q'; for(`$i=0; `$i -lt $wait -and -not (Test-Path -LiteralPath `$e); `$i++){ Start-Sleep -Seconds 1 }; " +
    "if(Test-Path -LiteralPath `$e){ Set-Location -LiteralPath (Split-Path -LiteralPath `$e); & `$e --tray } else { exit 2 }"
}

if ($Uninstall) {
    if ($DryRun) { "Would remove task '$TaskName'"; return }
    if (-not (Test-Admin)) { throw 'Run this elevated (use remove-logon-task.bat).' }
    if (Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue) {
        Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false
        "Removed task '$TaskName'. A running NoMoreBorder keeps running until you quit it."
    } else { "Task '$TaskName' is not installed." }
    return
}

$user = "$env:USERDOMAIN\$env:USERNAME"
$command = Get-LaunchCommand $ExePath $WaitSeconds
$action = New-ScheduledTaskAction -Execute "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" `
    -Argument "-NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -Command `"$command`""
$trigger = New-ScheduledTaskTrigger -AtLogOn -User $user
$principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Highest
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
    -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew

if ($DryRun) {
    "Task:     $TaskName"
    "User:     $user (highest privileges, at logon)"
    "Execute:  $($action.Execute)"
    "Args:     $($action.Arguments)"
    "Limit:    none; one instance"
    return
}
if (-not (Test-Admin)) { throw 'Run this elevated (use install-logon-task.bat).' }
if (-not (Test-Path -LiteralPath $ExePath)) { Write-Warning "$ExePath is not there right now; the task will wait for it at logon." }

Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Principal $principal -Settings $settings `
    -Description 'Starts NoMoreBorder as administrator in the tray at logon (waits for the VeraCrypt drive).' -Force | Out-Null
"Registered task '$TaskName' for $user."

# Start it now too, unless NoMoreBorder is already running (two copies would fight over the same windows).
if (Get-Process -Name NoMoreBorder -ErrorAction SilentlyContinue) {
    'NoMoreBorder is already running, so the task was not started now. Quit that copy and the task takes over at your next logon,'
    "or start it now with: Start-ScheduledTask -TaskName '$TaskName'"
} else {
    Start-ScheduledTask -TaskName $TaskName
    'Started it now; NoMoreBorder is in the tray.'
}
