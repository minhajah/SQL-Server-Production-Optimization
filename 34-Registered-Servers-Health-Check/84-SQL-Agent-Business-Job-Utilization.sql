/*
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 84-SQL-Agent-Business-Job-Utilization.sql
Type    : Read-Only Monitoring Assessment
Impact  : Low expected; runtime validation pending
Frequency: Weekly
*/
USE master;
GO
SET NOCOUNT ON;
DECLARE @CaptureUTC datetime2(7) = SYSUTCDATETIME();
DECLARE @HistoryDays int=90;
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) Server_Name,@CaptureUTC Capture_Time_UTC,
 j.job_id,j.name Job_Name,j.enabled,c.name Job_Category,
 (SELECT COUNT(*) FROM msdb.dbo.sysjobschedules js JOIN msdb.dbo.sysschedules sc ON sc.schedule_id=js.schedule_id WHERE js.job_id=j.job_id AND sc.enabled=1) Enabled_Schedules,
 h.Last_Run_Date_Key,h.Runs_In_Window,h.Successes_In_Window,h.Failures_In_Window,
 CASE WHEN h.Last_Run_Date_Key IS NULL THEN 'NO_RETAINED_JOB_HISTORY' ELSE 'JOB_HISTORY_PRESENT' END Assessment
FROM msdb.dbo.sysjobs j LEFT JOIN msdb.dbo.syscategories c ON c.category_id=j.category_id
OUTER APPLY(SELECT MAX(run_date) Last_Run_Date_Key,
 COUNT(CASE WHEN run_date>=CONVERT(int,CONVERT(char(8),DATEADD(DAY,-@HistoryDays,GETDATE()),112)) THEN 1 END) Runs_In_Window,
 COUNT(CASE WHEN run_status=1 AND run_date>=CONVERT(int,CONVERT(char(8),DATEADD(DAY,-@HistoryDays,GETDATE()),112)) THEN 1 END) Successes_In_Window,
 COUNT(CASE WHEN run_status=0 AND run_date>=CONVERT(int,CONVERT(char(8),DATEADD(DAY,-@HistoryDays,GETDATE()),112)) THEN 1 END) Failures_In_Window
 FROM msdb.dbo.sysjobhistory h WHERE h.job_id=j.job_id AND h.step_id=0) h
ORDER BY j.name;
