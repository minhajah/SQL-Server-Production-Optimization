# Module 34 | On-demand diagnostics | Windows PowerShell 5.1
param([ValidateRange(1,65535)][int]$Port=5022)
Get-NetFirewallProfile -PolicyStore ActiveStore | Select-Object Name,Enabled,DefaultInboundAction,DefaultOutboundAction
Get-NetConnectionProfile
Get-NetFirewallRule -PolicyStore ActiveStore -Enabled True | ForEach-Object {
 $rule=$_; $filters=@($rule | Get-NetFirewallPortFilter)
 foreach ($f in $filters) {
  if ($f.Protocol -notin @('TCP','6','Any','256')) { continue }
  $ports=@($f.LocalPort)+@($f.RemotePort)
  $match=$false
  foreach ($v in $ports) { if ($v -eq 'Any' -or $v -eq "$Port" -or ($v -match '^(\d+)-(\d+)$' -and $Port -ge [int]$Matches[1] -and $Port -le [int]$Matches[2])) {$match=$true} }
  if ($match) { $a=$rule | Get-NetFirewallAddressFilter; [pscustomobject]@{Rule=$rule.DisplayName;Direction=$rule.Direction;Action=$rule.Action;Profile=$rule.Profile;LocalPort=($f.LocalPort -join ',');RemotePort=($f.RemotePort -join ',');LocalAddress=($a.LocalAddress -join ',');RemoteAddress=($a.RemoteAddress -join ',')} }
 }
}
