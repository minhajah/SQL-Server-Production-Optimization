USE master;
SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
IF OBJECT_ID('tempdb..#RS31Findings') IS NOT NULL DROP TABLE #RS31Findings;
CREATE TABLE #RS31Findings (Check_ID int, Status varchar(12), Item nvarchar(512), Finding nvarchar(4000));
-- 23: Security-Review
BEGIN TRY
INSERT #RS31Findings SELECT 23, 'REVIEW',p.name,CONCAT('Type=',p.type_desc,'; disabled=',p.is_disabled,'; modified=',CONVERT(varchar(30),p.modify_date,121),'; current sysadmin membership=',CASE WHEN r.member_principal_id IS NULL THEN 'No direct membership' ELSE 'Yes' END) FROM sys.server_principals p LEFT JOIN (SELECT m.member_principal_id FROM sys.server_role_members m JOIN sys.server_principals s ON s.principal_id=m.role_principal_id WHERE s.name='sysadmin') r ON r.member_principal_id=p.principal_id WHERE p.type IN ('S','U','G') AND (r.member_principal_id IS NOT NULL OR p.sid=0x01 OR p.modify_date>=DATEADD(day,-7,GETDATE()));
IF NOT EXISTS (SELECT 1 FROM #RS31Findings WHERE Check_ID=23) INSERT #RS31Findings VALUES (23,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
INSERT #RS31Findings VALUES (23,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;
SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name,
       SYSDATETIMEOFFSET() AS Capture_Time, Check_ID, Status, Item, Finding
FROM #RS31Findings
ORDER BY CASE Status WHEN 'ERROR' THEN 0 WHEN 'CRITICAL' THEN 1 WHEN 'WARNING' THEN 2 WHEN 'REVIEW' THEN 3 ELSE 4 END, Check_ID, Item;
DROP TABLE #RS31Findings;
SET LOCK_TIMEOUT -1;
