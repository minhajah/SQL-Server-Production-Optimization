USE master;
SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
IF OBJECT_ID('tempdb..#RS31Findings') IS NOT NULL DROP TABLE #RS31Findings;
CREATE TABLE #RS31Findings (Check_ID int, Status varchar(12), Item nvarchar(512), Finding nvarchar(4000));
-- 21: Integrity-Check-Status
BEGIN TRY
INSERT #RS31Findings SELECT 21, CASE WHEN DATABASEPROPERTYEX(name,'LastGoodCheckDbTime') IS NULL THEN 'REVIEW' WHEN TRY_CONVERT(datetime,DATABASEPROPERTYEX(name,'LastGoodCheckDbTime'))<DATEADD(day,-8,GETDATE()) THEN 'WARNING' ELSE 'INFO' END,name,CONCAT('Last good CHECKDB=',CONVERT(varchar(40),DATABASEPROPERTYEX(name,'LastGoodCheckDbTime')),'; version/replica dependent') FROM sys.databases WHERE state=0 AND database_id<>2;
IF NOT EXISTS (SELECT 1 FROM #RS31Findings WHERE Check_ID=21) INSERT #RS31Findings VALUES (21,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
INSERT #RS31Findings VALUES (21,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;
SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name,
       SYSDATETIMEOFFSET() AS Capture_Time, Check_ID, Status, Item, Finding
FROM #RS31Findings
ORDER BY CASE Status WHEN 'ERROR' THEN 0 WHEN 'CRITICAL' THEN 1 WHEN 'WARNING' THEN 2 WHEN 'REVIEW' THEN 3 ELSE 4 END, Check_ID, Item;
DROP TABLE #RS31Findings;
SET LOCK_TIMEOUT -1;
