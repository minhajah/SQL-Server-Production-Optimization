-- Module 34 | 21-Integrity-Check-Status.sql | Group G | read-only; dedicated SSMS window
USE master;
SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
SET DEADLOCK_PRIORITY LOW;
DECLARE @GFindings TABLE (Check_ID int, Status varchar(12), Item nvarchar(512), Finding nvarchar(4000));
-- GROUP G: Check 21
BEGIN TRY
INSERT @GFindings
SELECT 21, CASE WHEN p.LastGood IS NULL OR p.LastGood<=CONVERT(datetime,'19000101',112) OR p.LastGood>GETDATE() THEN 'REVIEW' WHEN p.LastGood<DATEADD(day,-8,GETDATE()) THEN 'WARNING' ELSE 'INFO' END,
 d.name, CONCAT('Last successful CHECKDB=',COALESCE(CONVERT(varchar(30),p.LastGood,121),'Unknown'),'; example threshold=8 days; AG evidence may reflect primary; not proof of local replica integrity')
FROM sys.databases d CROSS APPLY (SELECT TRY_CONVERT(datetime,DATABASEPROPERTYEX(d.name,'LastGoodCheckDbTime')) AS LastGood) p
WHERE d.state=0 AND d.database_id<>2 AND d.source_database_id IS NULL;
IF NOT EXISTS (SELECT 1 FROM @GFindings WHERE Check_ID=21) INSERT @GFindings VALUES (21,'REVIEW','Coverage','No rows returned; verify applicability and permissions');
END TRY
BEGIN CATCH
 INSERT @GFindings VALUES (21,'ERROR','Check failed',CONCAT('Error ',ERROR_NUMBER(),'; line=',ERROR_LINE(),'; ',ERROR_MESSAGE()));
END CATCH;

SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) AS Server_Name,SYSUTCDATETIME() AS Capture_Time_UTC, Check_ID,Status,Item,Finding FROM @GFindings;
