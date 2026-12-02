/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 09-SQL-Agent-Job-Failures.sql
Purpose : SQL Agent Job Failures
Type    : Read-Only Monitoring Assessment
Impact  : Low - validation pending
Frequency: Daily (Proposed)
============================================================
*/

USE master;
GO

SET NOCOUNT ON;

------------------------------------------------------------
-- SECTION 1: SQL Agent Job Failures
------------------------------------------------------------

SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC, j.name AS Job_Name, h.run_date, h.run_time, h.run_duration, h.message, 'WARNING' AS Status
FROM msdb.dbo.sysjobhistory h JOIN msdb.dbo.sysjobs j ON j.job_id=h.job_id
WHERE h.step_id=0 AND h.run_status=0 AND h.run_date>=CONVERT(int,CONVERT(char(8),DATEADD(DAY,-1,GETDATE()),112))
AND msdb.dbo.agent_datetime(h.run_date,h.run_time)>=DATEADD(HOUR,-24,GETDATE());
-- No rows means no visible failed job outcomes in retained history; verify msdb visibility.
