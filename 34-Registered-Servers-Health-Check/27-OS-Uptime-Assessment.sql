/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 27-OS-Uptime-Assessment.sql
Purpose : Windows uptime and maintenance review (Check ID 27)
Type    : Read-Only Monitoring Assessment
Impact  : Low - validation pending
Frequency: Daily (Proposed)
============================================================
*/

USE master;
GO

SET NOCOUNT ON;

------------------------------------------------------------
-- SECTION 1: Configurable Maintenance Thresholds
------------------------------------------------------------

DECLARE @RSUptimeInfoDays int = 35;
DECLARE @RSUptimeWarningDays int = 45;
DECLARE @RSUptimeCriticalDays int = 90;
DECLARE @RSUptimeCaptureUTC datetime2(7) = SYSUTCDATETIME();

IF NOT (@RSUptimeInfoDays > 0 AND @RSUptimeInfoDays < @RSUptimeWarningDays
    AND @RSUptimeWarningDays < @RSUptimeCriticalDays)
    THROW 50027, 'Invalid OS uptime thresholds: require 0 < INFO < WARNING < CRITICAL.', 1;

------------------------------------------------------------
-- SECTION 2: OS Uptime Assessment
------------------------------------------------------------
-- ms_ticks is OS uptime, not proof of a pending reboot.
-- Boot time is an estimate from the UTC clock and elapsed ticks.
-- Verify actual patch/reboot status with Infrastructure.

SELECT
    CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name,
    @RSUptimeCaptureUTC AS Capture_Time_UTC,
    27 AS Check_ID,
    CAST(SERVERPROPERTY('ComputerNamePhysicalNetBIOS') AS nvarchar(128)) AS Host_Name,
    DATEADD(SECOND, -CONVERT(int, (ms_ticks / 1000) % 86400),
        DATEADD(DAY, -CONVERT(int, ms_ticks / 86400000), @RSUptimeCaptureUTC)) AS Estimated_Windows_Start_Time_UTC,
    CAST(ms_ticks / 86400000.0 AS decimal(19,2)) AS Windows_Uptime_Days,
    sqlserver_start_time AS SQL_Start_Time_Local,
    CAST((ms_ticks - sqlserver_start_time_ms_ticks) / 86400000.0 AS decimal(19,2)) AS SQL_Uptime_Days,
    @RSUptimeInfoDays AS Info_Threshold_Days,
    @RSUptimeWarningDays AS Warning_Threshold_Days,
    @RSUptimeCriticalDays AS Critical_Threshold_Days,
    CASE
        WHEN ms_ticks IS NULL OR ms_ticks < 0 THEN 'REVIEW'
        WHEN ms_ticks >= CONVERT(bigint, @RSUptimeCriticalDays) * 86400000 THEN 'CRITICAL'
        WHEN ms_ticks >= CONVERT(bigint, @RSUptimeWarningDays) * 86400000 THEN 'WARNING'
        WHEN ms_ticks >= CONVERT(bigint, @RSUptimeInfoDays) * 86400000 THEN 'INFO'
        ELSE 'OK'
    END AS Status,
    CAST('NOT CHECKED - verify with Infrastructure' AS varchar(64)) AS Pending_Reboot_Status
FROM sys.dm_os_sys_info;
