/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 13-Deadlock-History.sql
Purpose : Deadlock History
Type    : Read-Only Monitoring Assessment
Impact  : Controlled - validate history and DMV overhead
Frequency: Daily / on demand (retained evidence)
============================================================
*/

USE master;
SET NOCOUNT ON;
DECLARE @DPrevLock int=@@LOCK_TIMEOUT, @DPrevPriority int;
SELECT @DPrevPriority=deadlock_priority FROM sys.dm_exec_sessions WHERE session_id=@@SPID;
SET LOCK_TIMEOUT 5000;
SET DEADLOCK_PRIORITY LOW;
DECLARE @RS34DStandalone TABLE (Check_ID int,Status varchar(12),Item nvarchar(512),Finding nvarchar(4000));
BEGIN TRY
DECLARE @D13Target xml, @D13Raw nvarchar(max), @D13Now datetimeoffset(7)=TODATETIMEOFFSET(SYSUTCDATETIME(),'+00:00');
DECLARE @D13Recent bigint=0,@D13Invalid bigint=0,@D13Oldest datetimeoffset(7),@D13Truncated int;
SELECT @D13Raw=t.target_data FROM sys.dm_xe_sessions x JOIN sys.dm_xe_session_targets t ON x.address=t.event_session_address WHERE x.name='system_health' AND t.target_name='ring_buffer';
IF DATALENGTH(@D13Raw)<=8388608 SET @D13Target=TRY_CONVERT(xml,@D13Raw);
IF @D13Target IS NULL
 INSERT @RS34DStandalone VALUES (13,'REVIEW','Coverage','system_health ring buffer unavailable, invalid or exceeds 8 MiB parse cap; use targeted XE investigation');
ELSE
BEGIN
 SET @D13Truncated=@D13Target.value('(/RingBufferTarget/@truncated)[1]','int');
 SELECT @D13Recent=COALESCE(SUM(CONVERT(bigint,CASE WHEN a.EventUTC>=DATEADD(hour,-24,@D13Now) AND a.EventUTC<=@D13Now THEN 1 ELSE 0 END)),0),
 @D13Invalid=COALESCE(SUM(CONVERT(bigint,CASE WHEN a.EventUTC IS NULL OR a.EventUTC>@D13Now THEN 1 ELSE 0 END)),0)
 FROM @D13Target.nodes('/RingBufferTarget/event[@name="xml_deadlock_report"]') e(n)
 CROSS APPLY (SELECT TRY_CONVERT(datetimeoffset(7),e.n.value('(@timestamp)[1]','nvarchar(50)'),127) AS EventUTC) a;
 SELECT @D13Oldest=MIN(TRY_CONVERT(datetimeoffset(7),e.n.value('(@timestamp)[1]','nvarchar(50)'),127)) FROM @D13Target.nodes('/RingBufferTarget/event') e(n);
 INSERT @RS34DStandalone VALUES (13,CASE WHEN @D13Recent>0 THEN 'WARNING' ELSE 'REVIEW' END,'Retained deadlocks',CONCAT('Observed last 24h=',@D13Recent,'; invalid or future deadlock timestamps=',@D13Invalid,'; oldest retained event UTC=',CONVERT(varchar(40),@D13Oldest,127),'; XML truncated=',@D13Truncated,'; retained ring buffer only; zero is not proof of no deadlocks'));
 IF @D13Invalid>0 OR @D13Truncated=1 OR @D13Oldest IS NULL OR @D13Oldest>DATEADD(hour,-24,@D13Now)
 INSERT @RS34DStandalone VALUES (13,'REVIEW','Coverage','Retained history is incomplete or uncertain; use targeted XE file investigation');
END;
END TRY
BEGIN CATCH
 INSERT @RS34DStandalone VALUES (13,'ERROR',CASE WHEN ERROR_NUMBER()=1222 THEN 'Lock timeout - collection incomplete' ELSE 'Check failed' END,CONCAT('Error ',ERROR_NUMBER(),'; line ',ERROR_LINE(),'; ',ERROR_MESSAGE()));
END CATCH;
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) AS Server_Name,SYSUTCDATETIME() AS Capture_Time_UTC,Check_ID,Status,Item,Finding FROM @RS34DStandalone;
DECLARE @RestoreLockSQL nvarchar(100);
SET @RestoreLockSQL = N'SET LOCK_TIMEOUT ' + CONVERT(nvarchar(12), @DPrevLock) + N';';
EXEC sys.sp_executesql @RestoreLockSQL;
IF @DPrevPriority IS NOT NULL SET DEADLOCK_PRIORITY @DPrevPriority;
