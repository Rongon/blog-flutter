$since = (Get-Date).AddMinutes(-40)
$out = @()

foreach ($log in @('Application', 'System')) {
  $out += "=== $log ==="
  try {
    $evts = Get-WinEvent -FilterHashtable @{ LogName = $log; StartTime = $since } -MaxEvents 80 -ErrorAction Stop |
      Where-Object { $_.Level -le 3 }
    if (-not $evts) { $out += '(无 错误/警告 事件)' }
    foreach ($e in $evts) {
      $first = ($e.Message -split "`r?`n")[0]
      $out += ("{0} | {1} | Id={2} | Level={3} | {4}" -f $e.TimeCreated.ToString('HH:mm:ss'), $e.ProviderName, $e.Id, $e.Level, $first)
    }
  } catch { $out += "读取失败: $($_.Exception.Message)" }
  $out += ""
}

$out | Out-File -FilePath 'D:\FrontEnd\Program\flutter\docs\evt.txt' -Encoding utf8
'done, lines=' + $out.Count
