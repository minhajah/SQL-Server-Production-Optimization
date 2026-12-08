-- Module 34 | 71-TLS-Connection-Assessment.sql | Read-only | dedicated SSMS session
USE master;
SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
SET DEADLOCK_PRIORITY LOW;
DECLARE @FResults TABLE (Check_ID int,Status varchar(12),Item nvarchar(512),Finding nvarchar(4000));
-- CHECK 71: Group F
BEGIN TRY
INSERT @FResults
SELECT 71,CASE WHEN COUNT_BIG(*)=0 THEN 'REVIEW'
 WHEN SUM(CASE WHEN c.encrypt_option='FALSE' THEN CONVERT(bigint,1) ELSE CONVERT(bigint,0) END)>0 THEN 'REVIEW' ELSE 'INFO' END,
 'User TCP connections',CONCAT('Observed=',COUNT_BIG(*),'; encrypted=',COALESCE(SUM(CONVERT(bigint,CASE WHEN c.encrypt_option='TRUE' THEN 1 ELSE 0 END)),0),'; unencrypted=',COALESCE(SUM(CONVERT(bigint,CASE WHEN c.encrypt_option='FALSE' THEN 1 ELSE 0 END)),0),'; unknown=',COALESCE(SUM(CONVERT(bigint,CASE WHEN c.encrypt_option IS NULL OR c.encrypt_option NOT IN ('TRUE','FALSE') THEN 1 ELSE 0 END)),0),'; snapshot only; TLS protocol, certificate trust, expiry and Force Encryption not proven')
FROM sys.dm_exec_connections c JOIN sys.dm_exec_sessions ses ON ses.session_id=c.session_id
WHERE ses.is_user_process=1 AND c.net_transport='TCP' AND c.parent_connection_id IS NULL AND c.session_id<>@@SPID;
IF NOT EXISTS (SELECT 1 FROM @FResults WHERE Check_ID=71) INSERT @FResults VALUES (71,'REVIEW','Coverage','No rows returned; verify visibility and applicability');
END TRY
BEGIN CATCH
 INSERT @FResults VALUES (71,'ERROR','Check failed',CONCAT('Error ',ERROR_NUMBER(),'; line ',ERROR_LINE(),'; ',ERROR_MESSAGE()));
END CATCH;

SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) Server_Name,SYSUTCDATETIME() Capture_Time_UTC,Check_ID,Status,Item,Finding FROM @FResults ORDER BY Status,Item;
-- Dedicated session: monitoring settings remain in effect; close window after use.
