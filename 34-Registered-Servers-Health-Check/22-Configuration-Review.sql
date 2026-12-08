-- Module 34 | 22-Configuration-Review.sql | Group G | read-only; dedicated SSMS window
USE master;
SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
SET DEADLOCK_PRIORITY LOW;
DECLARE @GFindings TABLE (Check_ID int, Status varchar(12), Item nvarchar(512), Finding nvarchar(4000));
-- GROUP G: Check 22
BEGIN TRY
INSERT @GFindings
SELECT 22, CASE WHEN value<>value_in_use THEN 'REVIEW' ELSE 'INFO' END, name,
 CONCAT('Configured=',CONVERT(nvarchar(128),value),'; effective=',CONVERT(nvarchar(128),value_in_use),'; dynamic=',is_dynamic,'; difference may be intentional; compare approved baseline')
FROM sys.configurations WHERE name IN ('max server memory (MB)','min server memory (MB)','max degree of parallelism','cost threshold for parallelism','backup compression default','optimize for ad hoc workloads','max worker threads');
IF NOT EXISTS (SELECT 1 FROM @GFindings WHERE Check_ID=22) INSERT @GFindings VALUES (22,'REVIEW','Coverage','No rows returned; verify applicability and permissions');
END TRY
BEGIN CATCH
 INSERT @GFindings VALUES (22,'ERROR','Check failed',CONCAT('Error ',ERROR_NUMBER(),'; line=',ERROR_LINE(),'; ',ERROR_MESSAGE()));
END CATCH;

SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) AS Server_Name,SYSUTCDATETIME() AS Capture_Time_UTC, Check_ID,Status,Item,Finding FROM @GFindings;
