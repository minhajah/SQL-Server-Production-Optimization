-- Module 34 | 67-TDE-Status-Assessment.sql | Read-only | dedicated SSMS session
USE master;
SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
SET DEADLOCK_PRIORITY LOW;
DECLARE @FResults TABLE (Check_ID int,Status varchar(12),Item nvarchar(512),Finding nvarchar(4000));
-- CHECK 67: Group F
BEGIN TRY
INSERT @FResults (Check_ID,Status,Item,Finding)
 SELECT 67, CASE WHEN d.state<>0 OR d.source_database_id IS NOT NULL THEN 'REVIEW'
 WHEN k.encryption_state=3 AND d.is_encrypted=1 THEN 'OK'
 WHEN d.is_encrypted=1 AND (k.encryption_state IS NULL OR k.encryption_state IN (0,1)) THEN 'WARNING'
 ELSE 'REVIEW' END,
 d.name,
 CONCAT(N'Database state=',d.state_desc,N'; TDE flag=',d.is_encrypted,
 N'; encryption state=',CASE k.encryption_state WHEN 0 THEN 'NO KEY' WHEN 1 THEN 'UNENCRYPTED' WHEN 2 THEN 'ENCRYPTING' WHEN 3 THEN 'ENCRYPTED' WHEN 4 THEN 'KEY CHANGE' WHEN 5 THEN 'DECRYPTING' WHEN 6 THEN 'PROTECTION CHANGE' ELSE CASE WHEN d.is_encrypted=0 AND d.state=0 THEN 'NO VISIBLE KEY' ELSE 'UNKNOWN' END END,
 N'; progress percent=',COALESCE(CONVERT(varchar(30),k.percent_complete),'N/A'),
 N'; algorithm=',COALESCE(k.key_algorithm,'N/A'),N'; key bits=',COALESCE(CONVERT(varchar(12),k.key_length),'N/A'),
 N'; verify approved TDE policy and replica evidence')
FROM sys.databases d LEFT JOIN sys.dm_database_encryption_keys k ON k.database_id=d.database_id
WHERE d.database_id>4;
IF NOT EXISTS (SELECT 1 FROM @FResults WHERE Check_ID=67) INSERT @FResults VALUES (67,'REVIEW','Coverage','No rows returned; verify visibility and applicability');
END TRY
BEGIN CATCH
 INSERT @FResults VALUES (67,'ERROR','Check failed',CONCAT('Error ',ERROR_NUMBER(),'; line ',ERROR_LINE(),'; ',ERROR_MESSAGE()));
END CATCH;

SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) Server_Name,SYSUTCDATETIME() Capture_Time_UTC,Check_ID,Status,Item,Finding FROM @FResults ORDER BY Status,Item;
-- Dedicated session: monitoring settings remain in effect; close window after use.
