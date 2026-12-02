/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 17-Wait-Statistics.sql
Purpose : Wait Statistics
Type    : Read-Only Monitoring Assessment
Impact  : Low - validation pending
Frequency: On Demand
============================================================
*/

USE master;
GO

SET NOCOUNT ON;

------------------------------------------------------------
-- SECTION 1: Wait Statistics
------------------------------------------------------------

SELECT TOP (20) CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC, wait_type, waiting_tasks_count, wait_time_ms, signal_wait_time_ms,
 wait_time_ms-signal_wait_time_ms AS Resource_Wait_MS
FROM sys.dm_os_wait_stats WHERE waiting_tasks_count>0 ORDER BY wait_time_ms DESC;
-- Cumulative since restart/reset; includes benign waits.
