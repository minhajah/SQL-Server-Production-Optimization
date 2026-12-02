/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 20-Maintenance-Job-Status.sql
Purpose : Maintenance Job Status
Type    : Read-Only Monitoring Assessment
Impact  : Low - validation pending
Frequency: Daily (Proposed)
============================================================
*/

USE master;
GO

SET NOCOUNT ON;

------------------------------------------------------------
-- SECTION 1: Maintenance Job Status
------------------------------------------------------------

SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC, j.name AS Job_Name, j.enabled, h.run_status, h.run_date, h.run_time, h.run_duration,
 CASE WHEN h.run_status=0 THEN 'WARNING' ELSE 'REVIEW' END AS Status
FROM msdb.dbo.sysjobs j OUTER APPLY (SELECT TOP (1) run_status,run_date,run_time,run_duration FROM msdb.dbo.sysjobhistory h WHERE h.job_id=j.job_id AND h.step_id=0 ORDER BY instance_id DESC) h
WHERE j.name LIKE '%Index%' OR j.name LIKE '%Integrity%' OR j.name LIKE '%CHECKDB%' OR j.name LIKE '%Maintenance%';
-- Name-based candidates only; verify actual jobs and schedule.
