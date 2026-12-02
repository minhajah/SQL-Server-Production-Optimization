/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 19-Database-Growth-Baseline.sql
Purpose : Database Growth Baseline
Type    : Read-Only Monitoring Assessment
Impact  : Low - validation pending
Frequency: On Demand
============================================================
*/

USE master;
GO

SET NOCOUNT ON;

------------------------------------------------------------
-- SECTION 1: Database Growth Baseline
------------------------------------------------------------

SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC, DB_NAME(database_id) AS Database_Name,
 SUM(CASE WHEN type=0 THEN CONVERT(bigint,size) ELSE 0 END)/128.0 AS Data_MB,
 SUM(CASE WHEN type=1 THEN CONVERT(bigint,size) ELSE 0 END)/128.0 AS Log_MB
FROM sys.master_files GROUP BY database_id;
-- Export snapshots for growth comparison.
