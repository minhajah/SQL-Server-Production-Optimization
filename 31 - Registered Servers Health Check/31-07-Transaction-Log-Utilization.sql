USE master;
SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
IF OBJECT_ID('tempdb..#RS31Findings') IS NOT NULL DROP TABLE #RS31Findings;
CREATE TABLE #RS31Findings (Check_ID int, Status varchar(12), Item nvarchar(512), Finding nvarchar(4000));
-- 07: Transaction-Log-Utilization
BEGIN TRY
CREATE TABLE #RS31Log (DatabaseName nvarchar(128), LogSizeMB float, UsedPct float, LogStatus int);
    INSERT #RS31Log EXEC ('DBCC SQLPERF(LOGSPACE) WITH NO_INFOMSGS');
    INSERT #RS31Findings SELECT 7, CASE WHEN UsedPct>=90 THEN 'WARNING' ELSE 'INFO' END,DatabaseName,CONCAT('Log MB=',LogSizeMB,'; used %=',UsedPct) FROM #RS31Log;
    DROP TABLE #RS31Log;
IF NOT EXISTS (SELECT 1 FROM #RS31Findings WHERE Check_ID=7) INSERT #RS31Findings VALUES (7,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
INSERT #RS31Findings VALUES (7,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;
SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name,
       SYSDATETIMEOFFSET() AS Capture_Time, Check_ID, Status, Item, Finding
FROM #RS31Findings
ORDER BY CASE Status WHEN 'ERROR' THEN 0 WHEN 'CRITICAL' THEN 1 WHEN 'WARNING' THEN 2 WHEN 'REVIEW' THEN 3 ELSE 4 END, Check_ID, Item;
DROP TABLE #RS31Findings;
SET LOCK_TIMEOUT -1;
