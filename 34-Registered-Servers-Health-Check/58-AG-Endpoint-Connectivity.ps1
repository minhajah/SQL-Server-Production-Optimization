# Module 34 | On-demand diagnostics | Windows PowerShell 5.1
param([Parameter(Mandatory=$true)][string]$RemoteHost,[Parameter(Mandatory=$true)][string]$LocalIP,[ValidateRange(1,65535)][int]$Port=5022)
foreach ($target in @('localhost',$LocalIP,$RemoteHost)) {
 Test-NetConnection -ComputerName $target -Port $Port -InformationLevel Detailed | Select-Object @{n='Server';e={$env:COMPUTERNAME}},ComputerName,RemoteAddress,RemotePort,SourceAddress,InterfaceAlias,PingSucceeded,TcpTestSucceeded
}
