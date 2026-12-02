/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 01-Server-Connectivity.sql
Purpose : Server Connectivity and Instance Information
Type    : Read-Only Monitoring Assessment
Impact  : Low
Frequency: Daily
============================================================
*/

USE master;
GO

SET NOCOUNT ON;

------------------------------------------------------------
-- SECTION 1: Server Connectivity and Instance Information
------------------------------------------------------------

SELECT
    CAST(SERVERPROPERTY('ServerName')
        AS NVARCHAR(128)) AS Server_Name,

    CAST(SERVERPROPERTY('ComputerNamePhysicalNetBIOS')
        AS NVARCHAR(128)) AS Host_Name,

    SYSDATETIME() AS Capture_Time,

    CAST(SERVERPROPERTY('ProductVersion')
        AS NVARCHAR(128)) AS SQL_Version,

    CAST(SERVERPROPERTY('ProductLevel')
        AS NVARCHAR(128)) AS Product_Level,

    CAST(SERVERPROPERTY('Edition')
        AS NVARCHAR(128)) AS SQL_Edition,

    cpu_count AS Logical_CPU,

    CAST(physical_memory_kb / 1048576.0
        AS DECIMAL(18,2)) AS RAM_GB,

    sqlserver_start_time AS SQL_Start_Time,

    DATEDIFF(HOUR, sqlserver_start_time, GETDATE())
        AS Uptime_Hours,

    DATEDIFF(DAY, sqlserver_start_time, GETDATE())
        AS Uptime_Days,

    CASE CAST(SERVERPROPERTY('IsClustered') AS INT)
        WHEN 1 THEN 'YES'
        WHEN 0 THEN 'NO'
        ELSE 'UNKNOWN'
    END AS Is_Clustered,

    CASE CAST(SERVERPROPERTY('IsHadrEnabled') AS INT)
        WHEN 1 THEN 'YES'
        WHEN 0 THEN 'NO'
        ELSE 'UNKNOWN'
    END AS Always_On_Enabled,

    'ONLINE' AS Status

FROM sys.dm_os_sys_info;
