# 开启 SQL Server Express 实例（SQLEXPRESS）的 TCP/IP 并监听 1433，然后重启服务
# 需要管理员权限。由 enable-sql-tcp.cmd 自动提权调用。

$ErrorActionPreference = 'Stop'
$log = Join-Path $PSScriptRoot 'enable-sql-tcp.log'
function Log($msg) {
    $line = ('[' + (Get-Date -Format 'HH:mm:ss') + '] ' + $msg)
    Write-Host $line
    Add-Content -Path $log -Value $line -Encoding UTF8
}

try {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $pr = New-Object Security.Principal.WindowsPrincipal($id)
    if (-not $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Log 'ERROR: not running as administrator'
        Read-Host 'Press Enter to exit'
        exit 1
    }

    $base = 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\MSSQL16.SQLEXPRESS\MSSQLServer\SuperSocketNetLib'
    if (-not (Test-Path $base)) { throw "instance registry key not found: $base" }

    Log 'enabling TCP protocol'
    Set-ItemProperty -Path "$base\Tcp" -Name 'Enabled' -Value 1 -Type DWord

    Log 'enabling every IP entry'
    Get-ChildItem "$base\Tcp" | Where-Object { $_.PSChildName -like 'IP*' -and $_.PSChildName -ne 'IPAll' } | ForEach-Object {
        Set-ItemProperty -Path $_.PSPath -Name 'Enabled' -Value 1 -Type DWord
    }

    Log 'setting IPAll port 1433'
    Set-ItemProperty -Path "$base\Tcp\IPAll" -Name 'TcpPort' -Value '1433' -Type String
    Set-ItemProperty -Path "$base\Tcp\IPAll" -Name 'TcpDynamicPorts' -Value '' -Type String

    Log 'restarting service MSSQL$SQLEXPRESS'
    Restart-Service -Name 'MSSQL$SQLEXPRESS' -Force
    Start-Sleep -Seconds 6

    $svc = Get-Service 'MSSQL$SQLEXPRESS'
    Log ('service status: ' + $svc.Status)

    $listen = netstat -ano | Select-String ':1433'
    if ($listen) {
        foreach ($l in $listen) { Log ('listen: ' + $l.Line.Trim()) }
        Log 'RESULT: SUCCESS - TCP 1433 is listening'
    } else {
        Log 'RESULT: FAILED - no listener on 1433'
    }
} catch {
    Log ('RESULT: ERROR - ' + $_.Exception.Message)
}

Read-Host 'Press Enter to close'
