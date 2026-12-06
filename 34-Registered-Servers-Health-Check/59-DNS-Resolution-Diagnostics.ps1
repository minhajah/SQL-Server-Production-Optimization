# Module 34 | On-demand diagnostics | Windows PowerShell 5.1
param([Parameter(Mandatory=$true)][string]$PeerName,[Parameter(Mandatory=$true)][string]$PeerIP)
Get-DnsClientServerAddress
Resolve-DnsName -Name $PeerName -Type A -DnsOnly -ErrorAction Continue
Resolve-DnsName -Name $PeerName -Type AAAA -DnsOnly -ErrorAction Continue
Resolve-DnsName -Name $PeerIP -Type PTR -DnsOnly -ErrorAction Continue
