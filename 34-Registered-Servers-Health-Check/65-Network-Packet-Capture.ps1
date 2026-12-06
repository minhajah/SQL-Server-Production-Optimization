# Module 34 | On-demand diagnostics | Windows PowerShell 5.1
[CmdletBinding(SupportsShouldProcess=$true,ConfirmImpact='High')]
param([Parameter(Mandatory=$true)][string]$OutputDirectory,[ValidateRange(5,60)][int]$Seconds=15,[switch]$Approved)
# Broad host capture; no filters; coordinate with Security. Run from elevated PowerShell.
if (-not $Approved) { throw 'Obtain change/security approval, coordinate both nodes, then pass -Approved.' }
$identity=[Security.Principal.WindowsIdentity]::GetCurrent(); $principal=New-Object Security.Principal.WindowsPrincipal($identity)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {throw 'Administrator required.'}
if (-not (Test-Path -LiteralPath $OutputDirectory -PathType Container)) {throw 'Specify an existing approved local folder.'}
$file=Join-Path $OutputDirectory ("AG5022_{0}_{1}.etl" -f $env:COMPUTERNAME,(Get-Date -Format yyyyMMdd_HHmmss_fff))
if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME,"Start broad network capture for $Seconds seconds, max 64 MB, at $file")) {
 & netsh trace show status
 $answer=Read-Host 'Confirm no other netsh trace is active; type START to proceed'
 if ($answer -cne 'START') {return}
 $started=$false
 try {
  & netsh trace start capture=yes report=no persistent=no maxsize=64 filemode=circular "tracefile=$file"
  if ($LASTEXITCODE -ne 0) {throw 'Trace start failed; existing traces were not stopped.'}
  $started=$true
  Write-Host 'Run the remote TCP test from a separate console now.'
  Start-Sleep -Seconds $Seconds
 } finally {if ($started) { & netsh trace stop; if ($LASTEXITCODE -ne 0) {Write-Warning 'Stop failed. Contact administrator immediately.'} }}
 Write-Host "Capture path: $file. Restrict access and transfer only through approved channels."
}
