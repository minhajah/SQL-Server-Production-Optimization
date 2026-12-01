USE master;
SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
IF OBJECT_ID('tempdb..#RS31Findings') IS NOT NULL DROP TABLE #RS31Findings;
CREATE TABLE #RS31Findings (Check_ID int, Status varchar(12), Item nvarchar(512), Finding nvarchar(4000));
-- 05: Disk-Space
BEGIN TRY
INSERT #RS31Findings SELECT DISTINCT 5, CASE WHEN v.available_bytes*100.0/NULLIF(v.total_bytes,0)<10 THEN 'CRITICAL' WHEN v.available_bytes*100.0/NULLIF(v.total_bytes,0)<20 THEN 'WARNING' ELSE 'OK' END,v.volume_mount_point,CONCAT('Free GB=',CAST(v.available_bytes/1073741824.0 AS decimal(19,2)),'; free %=',CAST(v.available_bytes*100.0/NULLIF(v.total_bytes,0) AS decimal(9,2))) FROM sys.master_files f CROSS APPLY sys.dm_os_volume_stats(f.database_id,f.file_id) v WHERE v.total_bytes>0;
IF NOT EXISTS (SELECT 1 FROM #RS31Findings WHERE Check_ID=5) INSERT #RS31Findings VALUES (5,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
INSERT #RS31Findings VALUES (5,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;
SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name,
       SYSDATETIMEOFFSET() AS Capture_Time, Check_ID, Status, Item, Finding
FROM #RS31Findings
ORDER BY CASE Status WHEN 'ERROR' THEN 0 WHEN 'CRITICAL' THEN 1 WHEN 'WARNING' THEN 2 WHEN 'REVIEW' THEN 3 ELSE 4 END, Check_ID, Item;
DROP TABLE #RS31Findings;
SET LOCK_TIMEOUT -1;
