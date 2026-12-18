# dev-run.ps1 -- started by YOU (the user). Starts flutter run --machine and opens a control pipe.
# Double-click tool\dev-run.cmd to start.
$ErrorActionPreference = 'Stop'
$pipeName = 'dsh-flutter-ctl'
$appDir   = 'D:\FrontEnd\Program\flutter\app'
$logFile  = 'D:\FrontEnd\Program\flutter\tool\flutter-run.log'
$rawLog   = 'D:\FrontEnd\Program\flutter\tool\flutter-stdout.log'

$env:JAVA_HOME        = 'D:\JAVA\JDK\jdk-17'
$env:GRADLE_USER_HOME = 'D:\FrontEnd\Program\flutter\.gradle-home'
$env:ANDROID_HOME     = 'D:\AndroidVirtualDevice'
$env:ANDROID_SDK_ROOT = 'D:\AndroidVirtualDevice'

$device = if ($env:DSH_DEVICE) { $env:DSH_DEVICE } else { 'emulator-5554' }
Remove-Item $logFile -ErrorAction SilentlyContinue
Remove-Item $rawLog -ErrorAction SilentlyContinue

function Log([string]$text) {
    $line = (Get-Date -Format 'HH:mm:ss') + ' ' + $text
    Write-Host $line
    Add-Content -Path $logFile -Value $line -Encoding utf8
}

Log "== start: flutter run -d $device --machine =="

$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName               = 'cmd.exe'
$psi.Arguments              = '/c flutter run -d ' + $device + ' --machine > "' + $rawLog + '" 2>&1'
$psi.WorkingDirectory       = $appDir
$psi.RedirectStandardInput  = $true
$psi.RedirectStandardOutput = $false
$psi.RedirectStandardError  = $false
$psi.UseShellExecute        = $false
try {
    $proc = [System.Diagnostics.Process]::Start($psi)
    Log "== spawned pid=$($proc.Id) =="
} catch {
    Log "!! spawn failed: $($_.Exception.Message)"
    Read-Host 'press enter to exit'
    exit 1
}

function Get-AppId {
    if (-not (Test-Path $logFile)) { return $null }
    $hit = Select-String -Path $rawLog -Pattern '"appId"\s*:\s*"([^"]+)"' -ErrorAction SilentlyContinue | Select-Object -Last 1
    if ($hit -and $hit.Matches.Count -gt 0) { return $hit.Matches[0].Groups[1].Value }
    return $null
}

$pipe = New-Object System.IO.Pipes.NamedPipeServerStream(
    $pipeName,
    [System.IO.Pipes.PipeDirection]::In,
    4,
    [System.IO.Pipes.PipeTransmissionMode]::Byte,
    [System.IO.Pipes.PipeOptions]::None)

Log "== control channel ready: \\.\pipe\$pipeName (no more key presses needed) =="

$reqId = 0
$lastRestart = [DateTime]::MinValue
$lastBeat = [DateTime]::Now
$lastSize = 0

try {
    while (-not $proc.HasExited) {
        if ((([DateTime]::Now) - $lastBeat).TotalSeconds -ge 10) {
            $lastBeat = [DateTime]::Now
            $size = if (Test-Path $logFile) { (Get-Item $logFile).Length } else { 0 }
            Log ".. alive pid=$($proc.Id) logBytes=$size (no new flutter output)"
        }
        if (-not $pipe.IsConnected) {
            $pipe.WaitForConnection()
            Log "== controller connected =="
        }
        $reader = New-Object System.IO.StreamReader($pipe)
        while ($pipe.IsConnected) {
            $line = $reader.ReadLine()
            if ($null -eq $line) { break }
            $cmd = $line.Trim()
            if ($cmd -ne 'reload' -and $cmd -ne 'restart') { continue }
            if ((([DateTime]::Now) - $lastRestart).TotalMilliseconds -lt 800) { continue }
            $lastRestart = [DateTime]::Now
            $reqId++
            $id = Get-AppId
            if (-not $id) { Log "!! appId not found yet, skip"; continue }
            $json = '[{"method":"app.restart","id":' + $reqId + ',"params":{"appId":"' + $id + '","fullRestart":false}}]'
            $proc.StandardInput.WriteLine($json)
            $proc.StandardInput.Flush()
            Log "==> restart sent (id=$reqId, appId=$id)"
        }
        $reader.Dispose()
        try { $pipe.Disconnect() } catch {}
    }
}
finally {
    Log "== flutter run exited =="
    try { $pipe.Dispose() } catch {}
}
