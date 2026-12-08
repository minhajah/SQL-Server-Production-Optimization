/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 39-Maintenance-Coverage-Assessment.sql
Purpose : Detect missing or unverified maintenance coverage
Type    : Read-Only Monitoring Assessment
Impact  : Low - validation pending
Frequency: On Demand (Check ID 39)
============================================================
*/
USE master;
GO
SET NOCOUNT ON;

-- SECTION 1: Example policy thresholds (adjust to approved policy)
DECLARE @RSIndexDays int=8, @RSStatsDays int=8, @RSIntegrityDays int=8,
        @RSCleanupDays int=35, @RSLogCycleDays int=35;

-- SECTION 2: Maintenance evidence
;WITH Categories AS
(
    SELECT Category, MaxAgeDays FROM (VALUES
        ('Index maintenance', @RSIndexDays),
        ('Statistics maintenance', @RSStatsDays),
        ('Integrity check', @RSIntegrityDays),
        ('History cleanup', @RSCleanupDays),
        ('Error log cycling', @RSLogCycleDays)
    ) v(Category, MaxAgeDays)
), Candidates AS
(
    SELECT c.Category, c.MaxAgeDays, j.job_id, j.name, j.enabled,
           CASE WHEN EXISTS
           (SELECT 1 FROM msdb.dbo.sysjobschedules js
            JOIN msdb.dbo.sysschedules sc ON sc.schedule_id=js.schedule_id
            WHERE js.job_id=j.job_id AND sc.enabled=1
              AND sc.active_start_date <= CONVERT(int,CONVERT(char(8),GETDATE(),112))
              AND sc.active_end_date >= CONVERT(int,CONVERT(char(8),GETDATE(),112)))
           THEN 1 ELSE 0 END AS HasEnabledSchedule,
           h.run_status AS LastOutcome,
           ok.LastSuccess
    FROM Categories c CROSS JOIN msdb.dbo.sysjobs j
    OUTER APPLY (SELECT TOP (1) run_status FROM msdb.dbo.sysjobhistory h
                 WHERE h.job_id=j.job_id AND h.step_id=0 ORDER BY h.instance_id DESC) h
    OUTER APPLY (SELECT TOP (1)
        TRY_CONVERT(datetime2(0), CONCAT(STUFF(STUFF(CONVERT(char(8),run_date),5,0,'-'),8,0,'-'),' ',
          STUFF(STUFF(RIGHT('000000'+CONVERT(varchar(6),run_time),6),3,0,':'),6,0,':'))) AS LastSuccess
        FROM msdb.dbo.sysjobhistory h WHERE h.job_id=j.job_id AND h.step_id=0 AND h.run_status=1
        ORDER BY h.instance_id DESC) ok
    WHERE EXISTS (SELECT 1 FROM msdb.dbo.sysjobsteps s WHERE s.job_id=j.job_id AND
        ((c.Category='Index maintenance' AND (s.command LIKE '%IndexOptimize%' OR s.command LIKE '%ALTER%INDEX%' OR s.command LIKE '%DBCC%DBREINDEX%'))
        OR (c.Category='Statistics maintenance' AND (s.command LIKE '%UPDATE%STATISTICS%' OR s.command LIKE '%sp_updatestats%' OR (s.command LIKE '%IndexOptimize%' AND s.command LIKE '%UpdateStatistics%')))
        OR (c.Category='Integrity check' AND (s.command LIKE '%DatabaseIntegrityCheck%' OR s.command LIKE '%DBCC%CHECKDB%'))
        OR (c.Category='History cleanup' AND (s.command LIKE '%sp_delete_backuphistory%' OR s.command LIKE '%sp_purge_jobhistory%' OR s.command LIKE '%CommandLog%DELETE%'))
        OR (c.Category='Error log cycling' AND (s.command LIKE '%sp_cycle_errorlog%' OR s.command LIKE '%sp_cycle_agent_errorlog%'))))
), Coverage AS
(
    SELECT c.Category, c.MaxAgeDays, COUNT(j.job_id) AS CandidateCount,
           SUM(CASE WHEN j.enabled=1 THEN 1 ELSE 0 END) AS EnabledCount,
           SUM(CASE WHEN j.enabled=1 AND j.HasEnabledSchedule=1 THEN 1 ELSE 0 END) AS ScheduledCount,
           SUM(CASE WHEN j.enabled=1 AND j.LastSuccess>=DATEADD(day,-c.MaxAgeDays,GETDATE()) THEN 1 ELSE 0 END) AS RecentCount,
           SUM(CASE WHEN j.enabled=1 AND j.LastOutcome=0 THEN 1 ELSE 0 END) AS FailedCount
    FROM Categories c LEFT JOIN Candidates j ON j.Category=c.Category
    GROUP BY c.Category,c.MaxAgeDays
), Findings AS
(
    SELECT CASE WHEN CandidateCount=0 OR EnabledCount=0 OR ScheduledCount=0 OR RecentCount=0 OR FailedCount>0 OR RecentCount<EnabledCount THEN 'REVIEW' ELSE 'INFO' END AS Status,
           CONVERT(nvarchar(512),Category) AS Item,
           CONVERT(nvarchar(4000),CONCAT('Candidate jobs=',CandidateCount,'; enabled=',EnabledCount,
                '; enabled schedule=',ScheduledCount,'; recent successful job outcomes=',RecentCount,
                '; latest failed outcomes=',FailedCount,'; example age limit days=',MaxAgeDays,
                '; job-step text heuristic only; verify actual scope, schedule, external maintenance and AG role')) AS Finding
    FROM Coverage
    UNION ALL
    SELECT 'REVIEW', N'Job metadata visibility', N'Non-sysadmin monitoring login: confirm visibility of all jobs, steps, schedules and history.'
    WHERE ISNULL(IS_SRVROLEMEMBER('sysadmin'),0)<>1
    UNION ALL
    SELECT CASE WHEN x.LastGood IS NULL OR x.LastGood<=CONVERT(datetime2,'19000101',112) OR x.LastGood<DATEADD(day,-@RSIntegrityDays,GETDATE()) THEN 'REVIEW' ELSE 'INFO' END,
           CONVERT(nvarchar(512),CONCAT('CHECKDB / ',d.name)),
           CONVERT(nvarchar(4000),CONCAT('Last good CHECKDB=',COALESCE(CONVERT(varchar(30),x.LastGood,121),'unknown'),
              '; example age limit days=',@RSIntegrityDays,'; AG property reflects primary; verify offloaded checks and required coverage'))
    FROM sys.databases d CROSS APPLY (SELECT TRY_CONVERT(datetime2(0),DATABASEPROPERTYEX(d.name,'LastGoodCheckDbTime')) AS LastGood) x
    WHERE d.state=0 AND d.database_id<>2 AND d.source_database_id IS NULL
)
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) AS Server_Name,
       SYSUTCDATETIME() AS Capture_Time_UTC, 39 AS Check_ID, Status, Item, Finding
FROM Findings ORDER BY Status DESC, Item;
-- REVIEW means evidence is missing or incomplete, not confirmed maintenance failure.
-- Backup coverage is assessed separately by Check ID 08; follow up with 38.
