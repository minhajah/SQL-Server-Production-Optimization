# Module 34 | On-demand diagnostics | Windows PowerShell 5.1
param([ValidateRange(1,65535)][int]$Port=5022)
Get-NetTCPConnection -ErrorAction Stop | Where-Object {$_.LocalPort -eq $Port -or $_.RemotePort -eq $Port} | ForEach-Object {
 $proc=Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue
 [pscustomobject]@{LocalAddress=$_.LocalAddress;LocalPort=$_.LocalPort;RemoteAddress=$_.RemoteAddress;RemotePort=$_.RemotePort;State=$_.State;ProcessId=$_.OwningProcess;ProcessName=$proc.ProcessName}
}
