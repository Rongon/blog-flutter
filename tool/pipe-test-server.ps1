$ErrorActionPreference = 'Stop'
$pipeName = 'dsh-flutter-ctl'
$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = 'powershell.exe'
$psi.Arguments = '-NoProfile -Command "while($true){$l=[Console]::ReadLine(); if($l -eq $null){break}; Write-Output (\"GOT:\" + $l)}"'
$psi.RedirectStandardInput = $true
$psi.RedirectStandardOutput = $true
$psi.UseShellExecute = $false
$proc = [System.Diagnostics.Process]::Start($psi)
$log = 'D:\FrontEnd\Program\flutter\tool\pipe-test.log'
Remove-Item $log -ErrorAction SilentlyContinue
$pipe = New-Object System.IO.Pipes.NamedPipeServerStream($pipeName, [System.IO.Pipes.PipeDirection]::In, 1, [System.IO.Pipes.PipeTransmissionMode]::Byte, [System.IO.Pipes.PipeOptions]::Asynchronous)
"LISTENING" | Set-Content $log -Encoding utf8
$pipe.WaitForConnection()
$reader = New-Object System.IO.StreamReader($pipe)
while (-not $reader.EndOfStream) {
  $line = $reader.ReadLine()
  if ($null -eq $line) { break }
  Add-Content $log "PIPE:$line" -Encoding utf8
  $proc.StandardInput.WriteLine($line)
  $proc.StandardInput.Flush()
  Start-Sleep -Milliseconds 150
  while ($proc.StandardOutput.Peek() -ge 0) { Add-Content $log ("OUT:" + $proc.StandardOutput.ReadLine()) -Encoding utf8 }
}
$proc.StandardInput.Close()
