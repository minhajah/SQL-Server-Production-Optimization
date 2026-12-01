USE master;
SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
IF OBJECT_ID('tempdb..#RS31Findings') IS NOT NULL DROP TABLE #RS31Findings;
CREATE TABLE #RS31Findings (Check_ID int, Status varchar(12), Item nvarchar(512), Finding nvarchar(4000));
-- 16: High-Resource-Queries
BEGIN TRY
INSERT #RS31Findings SELECT TOP (20) 16, 'REVIEW',CONVERT(varchar(18),query_hash,1),CONCAT('Executions=',execution_count,'; total CPU ms=',total_worker_time/1000,'; avg CPU ms=',total_worker_time/NULLIF(execution_count,0)/1000,'; total reads=',total_logical_reads,'; last execution=',CONVERT(varchar(30),last_execution_time,121)) FROM sys.dm_exec_query_stats ORDER BY total_worker_time DESC;
IF NOT EXISTS (SELECT 1 FROM #RS31Findings WHERE Check_ID=16) INSERT #RS31Findings VALUES (16,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
INSERT #RS31Findings VALUES (16,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;
SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name,
       SYSDATETIMEOFFSET() AS Capture_Time, Check_ID, Status, Item, Finding
FROM #RS31Findings
ORDER BY CASE Status WHEN 'ERROR' THEN 0 WHEN 'CRITICAL' THEN 1 WHEN 'WARNING' THEN 2 WHEN 'REVIEW' THEN 3 ELSE 4 END, Check_ID, Item;
DROP TABLE #RS31Findings;
SET LOCK_TIMEOUT -1;
