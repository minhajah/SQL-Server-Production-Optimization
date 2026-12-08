-- Module 34 | 43-SQL-Agent-Alert-Assessment.sql | Group G | read-only; dedicated SSMS window
USE master;
SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
SET DEADLOCK_PRIORITY LOW;
DECLARE @GFindings TABLE (Check_ID int, Status varchar(12), Item nvarchar(512), Finding nvarchar(4000));
-- GROUP G: Check 43
BEGIN TRY
INSERT @GFindings
SELECT 43, CASE WHEN EXISTS (SELECT 1 FROM msdb.dbo.sysalerts a JOIN msdb.dbo.sysnotifications n ON n.alert_id=a.id JOIN msdb.dbo.sysoperators o ON o.id=n.operator_id WHERE a.message_id=v.ErrorNumber AND a.enabled=1 AND o.enabled=1 AND (n.notification_method & 1)=1 AND NULLIF(LTRIM(RTRIM(o.email_address)),'') IS NOT NULL) THEN 'INFO' ELSE 'REVIEW' END,
 CONCAT('Error ',v.ErrorNumber), 'Exact-error enabled email alert coverage assessment; INFO means matching configuration only; severity alerts or external monitoring may cover gaps; verify filters, Agent and delivery separately'
FROM (VALUES(823),(824),(825)) v(ErrorNumber);
IF NOT EXISTS (SELECT 1 FROM @GFindings WHERE Check_ID=43) INSERT @GFindings VALUES (43,'REVIEW','Coverage','No rows returned; verify applicability and permissions');
END TRY
BEGIN CATCH
 INSERT @GFindings VALUES (43,'ERROR','Check failed',CONCAT('Error ',ERROR_NUMBER(),'; line=',ERROR_LINE(),'; ',ERROR_MESSAGE()));
END CATCH;

SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) AS Server_Name,SYSUTCDATETIME() AS Capture_Time_UTC, Check_ID,Status,Item,Finding FROM @GFindings;
