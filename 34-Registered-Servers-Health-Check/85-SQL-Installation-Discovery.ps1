# Module 34 - read-only Windows Database Engine service discovery
# Windows PowerShell 5.1; execute locally by default, or against approved host names via CIM.
[CmdletBinding()]
param([string[]]$ComputerName = @($env:COMPUTERNAME))
foreach ($computer in $ComputerName) {
    $session = $null
    $capture = [DateTime]::UtcNow.ToString('o')
    try {
        $argsCim = @{ ClassName='Win32_Service'; Filter="Name = 'MSSQLSERVER' OR Name LIKE 'MSSQL$%'"; ErrorAction='Stop' }
        if ($computer -ne $env:COMPUTERNAME -and $computer -ne 'localhost' -and $computer -ne '.') {
            $session = New-CimSession -ComputerName $computer -ErrorAction Stop
            $argsCim.CimSession = $session
        }
        $services = @(Get-CimInstance @argsCim)
        if ($services.Count -eq 0) {
            [pscustomobject]@{ComputerName=$computer;Capture_Time_UTC=$capture;InstanceName=$null;ServiceName=$null;State=$null;StartMode=$null;Assessment='NO_ENGINE_SERVICE_FOUND';Error=$null}
        }
        foreach ($svc in $services) {
            $instance = if ($svc.Name -eq 'MSSQLSERVER') {'MSSQLSERVER'} else {$svc.Name.Substring(6)}
            [pscustomobject]@{ComputerName=$computer;Capture_Time_UTC=$capture;InstanceName=$instance;ServiceName=$svc.Name;State=$svc.State;StartMode=$svc.StartMode;Assessment='ENGINE_SERVICE_FOUND';Error=$null}
        }
    } catch {
        [pscustomobject]@{ComputerName=$computer;Capture_Time_UTC=$capture;InstanceName=$null;ServiceName=$null;State=$null;StartMode=$null;Assessment='DISCOVERY_FAILED';Error=$_.Exception.Message}
    } finally { if ($null -ne $session) { Remove-CimSession -CimSession $session -ErrorAction SilentlyContinue } }
}
