USE master;
SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
IF OBJECT_ID('tempdb..#RS31Findings') IS NOT NULL DROP TABLE #RS31Findings;
CREATE TABLE #RS31Findings (Check_ID int, Status varchar(12), Item nvarchar(512), Finding nvarchar(4000));
-- 12: Blocking-Long-Running-Queries
BEGIN TRY
INSERT #RS31Findings SELECT TOP (50) 12, CASE WHEN blocking_session_id<>0 THEN 'WARNING' ELSE 'REVIEW' END,CONCAT('Session ',session_id),CONCAT('DB=',DB_NAME(database_id),'; blocker=',blocking_session_id,'; elapsed ms=',total_elapsed_time,'; wait=',wait_type,'; command=',command,'; query hash=',CONVERT(varchar(18),query_hash,1)) FROM sys.dm_exec_requests WHERE session_id<>@@SPID AND session_id>50 AND (blocking_session_id<>0 OR total_elapsed_time>300000) ORDER BY total_elapsed_time DESC;
IF NOT EXISTS (SELECT 1 FROM #RS31Findings WHERE Check_ID=12) INSERT #RS31Findings VALUES (12,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
INSERT #RS31Findings VALUES (12,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;
SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name,
       SYSDATETIMEOFFSET() AS Capture_Time, Check_ID, Status, Item, Finding
FROM #RS31Findings
ORDER BY CASE Status WHEN 'ERROR' THEN 0 WHEN 'CRITICAL' THEN 1 WHEN 'WARNING' THEN 2 WHEN 'REVIEW' THEN 3 ELSE 4 END, Check_ID, Item;
DROP TABLE #RS31Findings;
SET LOCK_TIMEOUT -1;
