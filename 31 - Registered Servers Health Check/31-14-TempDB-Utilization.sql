USE master;
SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
IF OBJECT_ID('tempdb..#RS31Findings') IS NOT NULL DROP TABLE #RS31Findings;
CREATE TABLE #RS31Findings (Check_ID int, Status varchar(12), Item nvarchar(512), Finding nvarchar(4000));
-- 14: TempDB-Utilization
BEGIN TRY
INSERT #RS31Findings SELECT 14, 'INFO','tempdb',CONCAT('Data MB=',SUM(CONVERT(bigint,total_page_count))/128.0,'; unallocated MB=',SUM(CONVERT(bigint,unallocated_extent_page_count))/128.0,'; version store MB=',SUM(CONVERT(bigint,version_store_reserved_page_count))/128.0,'; internal MB=',SUM(CONVERT(bigint,internal_object_reserved_page_count))/128.0) FROM tempdb.sys.dm_db_file_space_usage;
IF NOT EXISTS (SELECT 1 FROM #RS31Findings WHERE Check_ID=14) INSERT #RS31Findings VALUES (14,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
INSERT #RS31Findings VALUES (14,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;
SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name,
       SYSDATETIMEOFFSET() AS Capture_Time, Check_ID, Status, Item, Finding
FROM #RS31Findings
ORDER BY CASE Status WHEN 'ERROR' THEN 0 WHEN 'CRITICAL' THEN 1 WHEN 'WARNING' THEN 2 WHEN 'REVIEW' THEN 3 ELSE 4 END, Check_ID, Item;
DROP TABLE #RS31Findings;
SET LOCK_TIMEOUT -1;
