/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 53-Scheduled-Job-Duration-Assessment.sql
Purpose : Scheduled Job Duration Assessment
Type    : Read-Only Monitoring Assessment
Impact  : Controlled - validation pending
Frequency: Daily / on demand
============================================================
*/

USE master;
GO
SET NOCOUNT ON;
------------------------------------------------------------
-- SECTION 1: Scheduled Job Duration Assessment
------------------------------------------------------------
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) AS Server_Name,SYSUTCDATETIME() AS Capture_Time_UTC, 53 AS Check_ID, q.* FROM (
SELECT CASE WHEN DATEDIFF_BIG(minute,a.start_execution_date,GETDATE())>=120 THEN 'REVIEW' ELSE 'INFO' END AS Status,
 j.name AS Item,CONCAT('Running minutes=',DATEDIFF_BIG(minute,a.start_execution_date,GETDATE()),'; example review threshold=120; verify normal duration and overlap') AS Finding
FROM msdb.dbo.sysjobactivity a JOIN msdb.dbo.sysjobs j ON j.job_id=a.job_id
WHERE a.session_id=(SELECT MAX(session_id) FROM msdb.dbo.syssessions) AND a.start_execution_date IS NOT NULL AND a.stop_execution_date IS NULL
UNION ALL SELECT 'INFO','Running jobs','No active jobs in latest visible Agent session; verify Agent running and visibility' WHERE NOT EXISTS(SELECT 1 FROM msdb.dbo.sysjobactivity a WHERE a.session_id=(SELECT MAX(session_id) FROM msdb.dbo.syssessions) AND a.start_execution_date IS NOT NULL AND a.stop_execution_date IS NULL)
) q;
