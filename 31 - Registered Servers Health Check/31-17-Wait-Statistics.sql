USE master;
SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
IF OBJECT_ID('tempdb..#RS31Findings') IS NOT NULL DROP TABLE #RS31Findings;
CREATE TABLE #RS31Findings (Check_ID int, Status varchar(12), Item nvarchar(512), Finding nvarchar(4000));
-- 17: Wait-Statistics
BEGIN TRY
INSERT #RS31Findings SELECT TOP (20) 17, 'INFO',wait_type,CONCAT('Wait ms=',wait_time_ms,'; tasks=',waiting_tasks_count,'; signal ms=',signal_wait_time_ms,'; cumulative since reset') FROM sys.dm_os_wait_stats WHERE waiting_tasks_count>0 ORDER BY wait_time_ms DESC;
IF NOT EXISTS (SELECT 1 FROM #RS31Findings WHERE Check_ID=17) INSERT #RS31Findings VALUES (17,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
INSERT #RS31Findings VALUES (17,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;
SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name,
       SYSDATETIMEOFFSET() AS Capture_Time, Check_ID, Status, Item, Finding
FROM #RS31Findings
ORDER BY CASE Status WHEN 'ERROR' THEN 0 WHEN 'CRITICAL' THEN 1 WHEN 'WARNING' THEN 2 WHEN 'REVIEW' THEN 3 ELSE 4 END, Check_ID, Item;
DROP TABLE #RS31Findings;
SET LOCK_TIMEOUT -1;
