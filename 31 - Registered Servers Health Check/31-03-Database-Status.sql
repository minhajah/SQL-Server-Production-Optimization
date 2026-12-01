USE master;
SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
IF OBJECT_ID('tempdb..#RS31Findings') IS NOT NULL DROP TABLE #RS31Findings;
CREATE TABLE #RS31Findings (Check_ID int, Status varchar(12), Item nvarchar(512), Finding nvarchar(4000));
-- 03: Database-Status
BEGIN TRY
INSERT #RS31Findings SELECT 3, CASE WHEN state_desc='ONLINE' THEN 'OK' WHEN state_desc IN ('OFFLINE','RESTORING') THEN 'REVIEW' ELSE 'CRITICAL' END,name,CONCAT(state_desc,'; recovery=',recovery_model_desc,'; read only=',is_read_only) FROM sys.databases;
IF NOT EXISTS (SELECT 1 FROM #RS31Findings WHERE Check_ID=3) INSERT #RS31Findings VALUES (3,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
INSERT #RS31Findings VALUES (3,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;
SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name,
       SYSDATETIMEOFFSET() AS Capture_Time, Check_ID, Status, Item, Finding
FROM #RS31Findings
ORDER BY CASE Status WHEN 'ERROR' THEN 0 WHEN 'CRITICAL' THEN 1 WHEN 'WARNING' THEN 2 WHEN 'REVIEW' THEN 3 ELSE 4 END, Check_ID, Item;
DROP TABLE #RS31Findings;
SET LOCK_TIMEOUT -1;
