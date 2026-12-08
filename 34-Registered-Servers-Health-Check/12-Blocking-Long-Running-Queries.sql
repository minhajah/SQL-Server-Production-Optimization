/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 12-Blocking-Long-Running-Queries.sql
Purpose : Blocking Long Running Queries
Type    : Read-Only Monitoring Assessment
Impact  : Low - validation pending
Frequency: Daily (Proposed)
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
DECLARE @D12MaxRows int=50, @D12AgeMinutes int=30;
DECLARE @D12Results TABLE (Check_ID int,Status varchar(12),Item nvarchar(512),Finding nvarchar(4000),CandidateRows bigint);
;WITH B AS (
 SELECT blocking_session_id AS session_id,COUNT_BIG(*) AS BlockedRequests
 FROM sys.dm_exec_requests WHERE blocking_session_id>0 AND session_id<>@@SPID GROUP BY blocking_session_id
), T AS (
 SELECT st.session_id,MIN(a.transaction_begin_time) AS OldestTran
 FROM sys.dm_tran_session_transactions st JOIN sys.dm_tran_active_transactions a ON a.transaction_id=st.transaction_id
 WHERE st.is_user_transaction=1 AND a.transaction_state IN (2,4,5) GROUP BY st.session_id
), Q AS (
 SELECT s.session_id,DB_NAME(COALESCE(r.database_id,s.database_id)) AS Database_Name,s.program_name,
 COALESCE(r.blocking_session_id,0) AS blocking_session_id,r.total_elapsed_time,r.wait_type,r.command,
 s.open_transaction_count,CONVERT(varchar(18),r.query_hash,1) AS Query_Hash,
 CASE WHEN b.session_id IS NOT NULL THEN 1 ELSE 0 END AS Is_Blocker,
 COALESCE(b.BlockedRequests,0) AS BlockedRequests,s.status AS SessionState,t.OldestTran,
 CASE WHEN r.command='WAITFOR' AND r.wait_type='WAITFOR' AND s.program_name LIKE N'SQLAgent - TSQL JobStep (Job %'
 AND EXISTS (SELECT 1 FROM sys.databases d WHERE d.database_id=r.database_id AND d.is_cdc_enabled=1) THEN 1 ELSE 0 END AS CDC_Candidate
 FROM sys.dm_exec_sessions s LEFT JOIN sys.dm_exec_requests r ON r.session_id=s.session_id
 LEFT JOIN B b ON b.session_id=s.session_id LEFT JOIN T t ON t.session_id=s.session_id
 WHERE s.is_user_process=1 AND s.session_id<>@@SPID AND (b.session_id IS NOT NULL OR r.blocking_session_id<>0 OR r.total_elapsed_time>300000 OR t.OldestTran<=DATEADD(minute,-@D12AgeMinutes,GETDATE()))
), C AS (
 SELECT *,CASE WHEN Is_Blocker=1 OR blocking_session_id<>0 THEN 'WARNING' ELSE 'REVIEW' END AS Status,
 COUNT_BIG(*) OVER() AS CandidateRows FROM Q
)
INSERT @D12Results SELECT TOP (@D12MaxRows) 12,Status,CONCAT('Session ',session_id),CONCAT('DB=',Database_Name,'; blocker=',blocking_session_id,'; is blocker=',Is_Blocker,'; elapsed ms=',total_elapsed_time,'; wait=',wait_type,'; command=',command,'; open transactions=',open_transaction_count,'; Possible CDC capture (verify job)=',CDC_Candidate,'; program=',program_name,'; query hash=',Query_Hash,'; session state=',SessionState,'; blocked requests=',BlockedRequests,'; oldest user transaction local=',CONVERT(varchar(30),OldestTran,121),'; candidate rows=',CandidateRows,'; output cap=',@D12MaxRows,'; snapshot only'),CandidateRows FROM C
ORDER BY Is_Blocker DESC,CASE Status WHEN 'WARNING' THEN 0 ELSE 1 END,total_elapsed_time DESC,session_id;
INSERT @RS34DStandalone SELECT Check_ID,Status,Item,Finding FROM @D12Results;
IF EXISTS (SELECT 1 FROM @D12Results WHERE CandidateRows>@D12MaxRows)
 INSERT @RS34DStandalone VALUES (12,'REVIEW','Coverage','Candidate rows exceed output cap; run diagnostic 36 for details');
IF ISNULL(HAS_PERMS_BY_NAME(NULL,NULL,'VIEW SERVER STATE'),0)=0 AND ISNULL(HAS_PERMS_BY_NAME(NULL,NULL,'VIEW SERVER PERFORMANCE STATE'),0)=0 AND ISNULL(IS_SRVROLEMEMBER('sysadmin'),0)=0
 INSERT @RS34DStandalone VALUES (12,'REVIEW','Coverage','Full server visibility not established');
IF NOT EXISTS (SELECT 1 FROM @RS34DStandalone WHERE Check_ID=12) INSERT @RS34DStandalone VALUES (12,'OK','Coverage','No matching requests or long user transactions at sample time');
END TRY
BEGIN CATCH
 INSERT @RS34DStandalone VALUES (12,'ERROR',CASE WHEN ERROR_NUMBER()=1222 THEN 'Lock timeout - collection incomplete' ELSE 'Check failed' END,CONCAT('Error ',ERROR_NUMBER(),'; line ',ERROR_LINE(),'; ',ERROR_MESSAGE()));
END CATCH;
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) AS Server_Name,SYSUTCDATETIME() AS Capture_Time_UTC,Check_ID,Status,Item,Finding FROM @RS34DStandalone;
DECLARE @RestoreLockSQL nvarchar(100);
SET @RestoreLockSQL = N'SET LOCK_TIMEOUT ' + CONVERT(nvarchar(12), @DPrevLock) + N';';
EXEC sys.sp_executesql @RestoreLockSQL;
IF @DPrevPriority IS NOT NULL SET DEADLOCK_PRIORITY @DPrevPriority;
