/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 22-Configuration-Review.sql
Purpose : Configuration Review
Type    : Read-Only Monitoring Assessment
Impact  : Low - validation pending
Frequency: On Demand
============================================================
*/

USE master;
GO

SET NOCOUNT ON;

------------------------------------------------------------
-- SECTION 1: Configuration Review
------------------------------------------------------------

SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC, name AS Configuration_Name, CONVERT(nvarchar(128),value) AS Configured_Value,
 CONVERT(nvarchar(128),value_in_use) AS Effective_Value, is_dynamic, is_advanced
FROM sys.configurations WHERE name IN ('max server memory (MB)','min server memory (MB)','max degree of parallelism','cost threshold for parallelism','backup compression default','clr enabled','xp_cmdshell','optimize for ad hoc workloads');
