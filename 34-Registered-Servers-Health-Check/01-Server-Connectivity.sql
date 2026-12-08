/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 01-Server-Connectivity.sql
Purpose : Server Connectivity
Type    : Read-Only Monitoring Assessment
Impact  : Low - validation pending
Frequency: Daily (Proposed)
============================================================
*/

USE master;
GO

SET NOCOUNT ON;

------------------------------------------------------------
-- SECTION 1: Server Connectivity
------------------------------------------------------------

DECLARE @RSUptimeCaptureUTC datetime2(7) = SYSUTCDATETIME();

SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name, @RSUptimeCaptureUTC AS Capture_Time_UTC, CAST(SERVERPROPERTY('ComputerNamePhysicalNetBIOS') AS nvarchar(128)) AS Host_Name,
 CAST(SERVERPROPERTY('ProductVersion') AS nvarchar(128)) AS SQL_Version,
 CAST(SERVERPROPERTY('ProductLevel') AS nvarchar(128)) AS Product_Level,
 CAST(SERVERPROPERTY('Edition') AS nvarchar(128)) AS SQL_Edition,
 cpu_count AS Logical_CPU, CAST(physical_memory_kb/1048576.0 AS decimal(18,2)) AS RAM_GB,
 sqlserver_start_time AS SQL_Start_Time, DATEDIFF_BIG(SECOND,sqlserver_start_time,GETDATE())/3600.0 AS Uptime_Hours,
 CAST(SERVERPROPERTY('IsClustered') AS int) AS Is_Clustered,
 CAST(SERVERPROPERTY('IsHadrEnabled') AS int) AS Always_On_Enabled, 'ONLINE' AS Status,
 DATEADD(SECOND, -CONVERT(int, (ms_ticks / 1000) % 86400),
        DATEADD(DAY, -CONVERT(int, ms_ticks / 86400000), @RSUptimeCaptureUTC)) AS Estimated_Windows_Start_Time_UTC,
 CAST(ms_ticks / 86400000.0 AS decimal(19,2)) AS Windows_Uptime_Days,
 CAST((ms_ticks - sqlserver_start_time_ms_ticks) / 86400000.0 AS decimal(19,2)) AS SQL_Uptime_Days,
 CONVERT(nvarchar(128),SERVERPROPERTY('ProductUpdateLevel')) AS CU_Level,
 CONVERT(nvarchar(128),SERVERPROPERTY('ProductUpdateReference')) AS KB_Reference
FROM sys.dm_os_sys_info;
