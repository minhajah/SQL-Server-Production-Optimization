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
DECLARE @EAgentNow datetime2(0)=SYSDATETIME();
;WITH H AS (
 SELECT j.name, h.run_status,h.run_date,h.run_time,h.message,
 TRY_CONVERT(datetime2(0), CONCAT(STUFF(STUFF(CONVERT(char(8),h.run_date),5,0,'-'),8,0,'-'),' ',
 STUFF(STUFF(RIGHT('000000'+CONVERT(varchar(6),h.run_time),6),3,0,':'),6,0,':'))) AS RunAt
 FROM msdb.dbo.sysjobhistory h JOIN msdb.dbo.sysjobs j ON j.job_id=h.job_id
 WHERE h.step_id=0 AND h.run_status IN (0,3)
 AND h.run_date>=CONVERT(int,CONVERT(char(8),DATEADD(day,-1,@EAgentNow),112))
), S AS (
 SELECT j.name, MIN(x.NextAt) AS NextAt
 FROM msdb.dbo.sysjobs j JOIN msdb.dbo.sysjobschedules js ON j.job_id=js.job_id
 JOIN msdb.dbo.sysschedules sc ON sc.schedule_id=js.schedule_id
 CROSS APPLY (SELECT TRY_CONVERT(datetime2(0), CONCAT(STUFF(STUFF(CONVERT(char(8),js.next_run_date),5,0,'-'),8,0,'-'),' ',
 STUFF(STUFF(RIGHT('000000'+CONVERT(varchar(6),js.next_run_time),6),3,0,':'),6,0,':'))) AS NextAt) x
 WHERE j.enabled=1 AND sc.enabled=1 AND sc.freq_type IN (4,8,16,32)
 AND sc.active_start_date<=CONVERT(int,CONVERT(char(8),@EAgentNow,112))
 AND sc.active_end_date>=CONVERT(int,CONVERT(char(8),@EAgentNow,112))
 GROUP BY j.name
), F AS (
 SELECT 'WARNING' AS Status, name AS Item, CONCAT(CASE run_status WHEN 0 THEN 'Failed' ELSE 'Canceled' END,
 '; run local=',CONVERT(varchar(30),RunAt,121),'; message=',LEFT(message,1500)) AS Finding
 FROM H WHERE RunAt BETWEEN DATEADD(hour,-24,@EAgentNow) AND @EAgentNow
 UNION ALL
 SELECT 'REVIEW',name,CONCAT('Cached next run local=',CONVERT(varchar(30),NextAt,121),'; more than 60 minutes past; verify Agent, schedule refresh, history and running activity; not proof of missed run')
 FROM S WHERE NextAt<DATEADD(minute,-60,@EAgentNow)
 UNION ALL SELECT 'REVIEW','Job metadata visibility','Non-sysadmin: verify visibility of all jobs, schedules and history' WHERE ISNULL(IS_SRVROLEMEMBER('sysadmin'),0)<>1
 UNION ALL SELECT 'INFO','Coverage','Only retained failure/cancel outcomes and stale cached recurring schedules assessed; no guarantee all expected runs occurred'
)
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) AS Server_Name,SYSUTCDATETIME() AS Capture_Time_UTC,9 AS Check_ID,Status,Item,Finding FROM F;
