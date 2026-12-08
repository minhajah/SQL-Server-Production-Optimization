-- Module 34 | 45-Database-Configuration-Assessment.sql | Group G | read-only; dedicated SSMS window
USE master;
SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
SET DEADLOCK_PRIORITY LOW;
DECLARE @GFindings TABLE (Check_ID int, Status varchar(12), Item nvarchar(512), Finding nvarchar(4000));
-- GROUP G: Check 45
BEGIN TRY
INSERT @GFindings
SELECT 45, CASE WHEN is_auto_close_on=1 OR is_auto_shrink_on=1 OR page_verify_option_desc<>'CHECKSUM' OR is_auto_update_stats_on=0 OR is_auto_create_stats_on=0 THEN 'REVIEW' ELSE 'INFO' END,
 name, CONCAT('Auto close=',is_auto_close_on,'; auto shrink=',is_auto_shrink_on,'; page verify=',page_verify_option_desc,'; auto update stats=',is_auto_update_stats_on,'; auto create stats=',is_auto_create_stats_on,'; compatibility=',compatibility_level,'; review approved application exceptions')
FROM sys.databases WHERE database_id>4 AND state=0 AND source_database_id IS NULL;
IF NOT EXISTS (SELECT 1 FROM @GFindings WHERE Check_ID=45) INSERT @GFindings VALUES (45,'REVIEW','Coverage','No rows returned; verify applicability and permissions');
END TRY
BEGIN CATCH
 INSERT @GFindings VALUES (45,'ERROR','Check failed',CONCAT('Error ',ERROR_NUMBER(),'; line=',ERROR_LINE(),'; ',ERROR_MESSAGE()));
END CATCH;

SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) AS Server_Name,SYSUTCDATETIME() AS Capture_Time_UTC, Check_ID,Status,Item,Finding FROM @GFindings;
