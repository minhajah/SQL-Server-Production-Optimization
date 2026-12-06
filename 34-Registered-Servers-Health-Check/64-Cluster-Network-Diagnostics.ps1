# Module 34 | On-demand diagnostics | Windows PowerShell 5.1
param()
Import-Module FailoverClusters -ErrorAction Stop
Get-ClusterNode | Format-Table Name,State,NodeWeight,DynamicWeight
Get-ClusterNetwork | Format-Table Name,State,Role,Address,AddressMask,Metric
Get-ClusterNetworkInterface | Format-Table Name,Node,Network,State
Get-ClusterQuorum
