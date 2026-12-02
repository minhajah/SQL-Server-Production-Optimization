/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 03-Database-Status.sql
Purpose : Database Status
Type    : Read-Only Monitoring Assessment
Impact  : Low - validation pending
Frequency: Daily (Proposed)
============================================================
*/

USE master;
GO

SET NOCOUNT ON;

------------------------------------------------------------
-- SECTION 1: Database Status
------------------------------------------------------------

SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC, name AS Database_Name, state_desc, recovery_model_desc, is_read_only, log_reuse_wait_desc,
 CASE WHEN state_desc='ONLINE' THEN 'OK' WHEN state_desc IN ('OFFLINE','RESTORING') THEN 'REVIEW' ELSE 'CRITICAL' END AS Status
FROM sys.databases;
