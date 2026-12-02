/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 02-SQL-Service-Status.sql
Purpose : SQL Service Status
Type    : Read-Only Monitoring Assessment
Impact  : Low - validation pending
Frequency: Daily (Proposed)
============================================================
*/

USE master;
GO

SET NOCOUNT ON;

------------------------------------------------------------
-- SECTION 1: SQL Service Status
------------------------------------------------------------

SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC, servicename, status_desc, startup_type_desc, last_startup_time, service_account,
 CASE WHEN status_desc='Running' THEN 'OK' WHEN startup_type_desc='Disabled' THEN 'REVIEW' ELSE 'WARNING' END AS Status
FROM sys.dm_server_services;
