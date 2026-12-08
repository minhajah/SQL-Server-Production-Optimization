-- Module 34 | 69-TDE-Certificate-Assessment.sql | Read-only | dedicated SSMS session
USE master;
SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
SET DEADLOCK_PRIORITY LOW;
DECLARE @FResults TABLE (Check_ID int,Status varchar(12),Item nvarchar(512),Finding nvarchar(4000));
-- CHECK 69: Group F
BEGIN TRY
INSERT @FResults
SELECT 69,CASE WHEN k.database_id IS NULL OR k.encryptor_type IS NULL THEN 'REVIEW'
 WHEN k.encryptor_type<>'CERTIFICATE' THEN 'REVIEW'
 WHEN c.certificate_id IS NULL THEN 'REVIEW'
 WHEN c.pvt_key_encryption_type='NA' THEN 'WARNING'
 WHEN c.pvt_key_last_backup_date IS NULL THEN 'WARNING'
 WHEN c.expiry_date<=DATEADD(day,30,GETUTCDATE()) THEN 'REVIEW' ELSE 'INFO' END,
 d.name,CONCAT('Protector type=',COALESCE(k.encryptor_type,'UNKNOWN'),'; thumbprint=',COALESCE(CONVERT(varchar(42),k.encryptor_thumbprint,1),'UNKNOWN'),'; certificate=',COALESCE(c.name,'NOT VISIBLE'),'; expiry UTC=',COALESCE(CONVERT(varchar(30),c.expiry_date,121),'UNKNOWN'),'; private key export=',COALESCE(CONVERT(varchar(30),c.pvt_key_last_backup_date,121),'UNKNOWN'),'; private key type=',COALESCE(c.pvt_key_encryption_type,'UNKNOWN'),'; expiry alone does not stop TDE; verify secure backup and each replica')
FROM sys.databases d LEFT JOIN sys.dm_database_encryption_keys k ON k.database_id=d.database_id
LEFT JOIN master.sys.certificates c ON k.encryptor_type='CERTIFICATE' AND c.thumbprint=k.encryptor_thumbprint
WHERE d.database_id>4 AND (d.is_encrypted=1 OR k.encryption_state IN (2,3,4,5,6));
IF NOT EXISTS(SELECT 1 FROM @FResults WHERE Check_ID=69)
 INSERT @FResults VALUES (69,'REVIEW','Coverage','No active TDE protectors observed; verify Check 67 and metadata visibility');
IF NOT EXISTS (SELECT 1 FROM @FResults WHERE Check_ID=69) INSERT @FResults VALUES (69,'REVIEW','Coverage','No rows returned; verify visibility and applicability');
END TRY
BEGIN CATCH
 INSERT @FResults VALUES (69,'ERROR','Check failed',CONCAT('Error ',ERROR_NUMBER(),'; line ',ERROR_LINE(),'; ',ERROR_MESSAGE()));
END CATCH;

SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) Server_Name,SYSUTCDATETIME() Capture_Time_UTC,Check_ID,Status,Item,Finding FROM @FResults ORDER BY Status,Item;
-- Dedicated session: monitoring settings remain in effect; close window after use.
