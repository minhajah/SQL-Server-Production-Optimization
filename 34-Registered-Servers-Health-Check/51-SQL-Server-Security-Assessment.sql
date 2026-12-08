-- Module 34 | 51-SQL-Server-Security-Assessment.sql | Read-only | dedicated SSMS session
USE master;
SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
SET DEADLOCK_PRIORITY LOW;
DECLARE @FResults TABLE (Check_ID int,Status varchar(12),Item nvarchar(512),Finding nvarchar(4000));
-- CHECK 51: Group F
BEGIN TRY
INSERT @FResults
SELECT 51,CASE WHEN CONVERT(int,value_in_use)=1 THEN 'REVIEW' ELSE 'INFO' END,name,
 CONCAT('Enabled=',CONVERT(int,value_in_use),'; verify approved security baseline')
FROM sys.configurations WHERE name IN ('xp_cmdshell','Ole Automation Procedures','clr enabled','Ad Hoc Distributed Queries','cross db ownership chaining','remote admin connections');
IF ISNULL(IS_SRVROLEMEMBER('sysadmin'),0)<>1
 INSERT @FResults VALUES (51,'REVIEW','Coverage','Full privileged login visibility not established');
ELSE
BEGIN
 INSERT @FResults
 SELECT 51,CASE WHEN p.is_disabled=0 THEN 'REVIEW' ELSE 'INFO' END,p.name,
 CONCAT('Direct role=',r.name,'; disabled=',p.is_disabled,'; type=',p.type_desc,'; verify authorization; nested and effective permissions not assessed')
 FROM sys.server_role_members m JOIN sys.server_principals r ON r.principal_id=m.role_principal_id JOIN sys.server_principals p ON p.principal_id=m.member_principal_id
 WHERE r.name IN ('sysadmin','securityadmin','serveradmin','setupadmin','processadmin','diskadmin','dbcreator','bulkadmin');
 INSERT @FResults
 SELECT 51,CASE WHEN is_disabled=0 THEN 'REVIEW' ELSE 'INFO' END,name,CONCAT('Built-in administrator SID 0x01; disabled=',is_disabled,'; verify policy') FROM sys.server_principals WHERE sid=0x01;
END;
IF NOT EXISTS (SELECT 1 FROM @FResults WHERE Check_ID=51) INSERT @FResults VALUES (51,'REVIEW','Coverage','No rows returned; verify visibility and applicability');
END TRY
BEGIN CATCH
 INSERT @FResults VALUES (51,'ERROR','Check failed',CONCAT('Error ',ERROR_NUMBER(),'; line ',ERROR_LINE(),'; ',ERROR_MESSAGE()));
END CATCH;

SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) Server_Name,SYSUTCDATETIME() Capture_Time_UTC,Check_ID,Status,Item,Finding FROM @FResults ORDER BY Status,Item;
-- Dedicated session: monitoring settings remain in effect; close window after use.
