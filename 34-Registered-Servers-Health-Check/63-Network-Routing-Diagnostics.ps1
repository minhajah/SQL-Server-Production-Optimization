# Module 34 | On-demand diagnostics | Windows PowerShell 5.1
param([Parameter(Mandatory=$true)][string]$RemoteIP)
Get-NetIPConfiguration
Find-NetRoute -RemoteIPAddress $RemoteIP -ErrorAction Continue
Get-NetNeighbor -ErrorAction Continue | Where-Object IPAddress -eq $RemoteIP
Test-NetConnection -ComputerName $RemoteIP -DiagnoseRouting -InformationLevel Detailed
