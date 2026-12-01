USE master;
SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
IF OBJECT_ID('tempdb..#RS31Findings') IS NOT NULL DROP TABLE #RS31Findings;
CREATE TABLE #RS31Findings (Check_ID int, Status varchar(12), Item nvarchar(512), Finding nvarchar(4000));
-- 19: Database-Growth-Baseline
BEGIN TRY
INSERT #RS31Findings SELECT 19, 'INFO',DB_NAME(database_id),CONCAT('Data MB=',SUM(CASE WHEN type=0 THEN CONVERT(bigint,size) ELSE 0 END)/128.0,'; log MB=',SUM(CASE WHEN type=1 THEN CONVERT(bigint,size) ELSE 0 END)/128.0,'; export and compare snapshots') FROM sys.master_files GROUP BY database_id;
IF NOT EXISTS (SELECT 1 FROM #RS31Findings WHERE Check_ID=19) INSERT #RS31Findings VALUES (19,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
INSERT #RS31Findings VALUES (19,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;
SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name,
       SYSDATETIMEOFFSET() AS Capture_Time, Check_ID, Status, Item, Finding
FROM #RS31Findings
ORDER BY CASE Status WHEN 'ERROR' THEN 0 WHEN 'CRITICAL' THEN 1 WHEN 'WARNING' THEN 2 WHEN 'REVIEW' THEN 3 ELSE 4 END, Check_ID, Item;
DROP TABLE #RS31Findings;
SET LOCK_TIMEOUT -1;
