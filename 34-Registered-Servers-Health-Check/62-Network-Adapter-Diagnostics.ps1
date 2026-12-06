# Module 34 | On-demand diagnostics | Windows PowerShell 5.1
param([ValidateRange(1,60)][int]$SampleSeconds=10)
Get-NetAdapter | Select-Object Name,InterfaceDescription,Status,LinkSpeed,MacAddress
$before=@{}; Get-NetAdapterStatistics | ForEach-Object {$before[$_.Name]=$_}
Start-Sleep -Seconds $SampleSeconds
Get-NetAdapterStatistics | ForEach-Object {
 $old=$before[$_.Name]; if ($null -ne $old) {
  $r=[ordered]@{Name=$_.Name;SampleSeconds=$SampleSeconds}
  foreach ($n in @('ReceivedPacketErrors','OutboundPacketErrors','ReceivedDiscardedPackets','OutboundDiscardedPackets')) { $r[$n]=$_.$n; $r["${n}Delta"]=if ($null -ne $_.$n -and $null -ne $old.$n -and $_.$n -ge $old.$n) { [decimal]$_.$n-[decimal]$old.$n } else {$null} }
  [pscustomobject]$r
 }
}
