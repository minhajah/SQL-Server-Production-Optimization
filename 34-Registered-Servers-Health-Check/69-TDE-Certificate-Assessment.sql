/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 69-TDE-Certificate-Assessment.sql
Type    : Read-Only Monitoring Assessment
Impact  : Controlled - UAT validation pending
Frequency: Weekly / after key rotation; every replica separately
============================================================
*/
USE master;
GO
SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
SET DEADLOCK_PRIORITY LOW;

-- Expiry is a governance review, not proof of TDE failure. Local private-key export date is not restore proof.
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) Server_Name,SYSUTCDATETIME() Capture_Time_UTC,69 Check_ID,
 d.name Database_Name,k.encryptor_type,c.name Certificate_Name,c.expiry_date,c.pvt_key_last_backup_date,
 CASE WHEN k.database_id IS NULL OR k.encryptor_type IS NULL THEN 'REVIEW'
      WHEN k.encryptor_type<>'CERTIFICATE' THEN 'REVIEW'
      WHEN c.certificate_id IS NULL OR c.pvt_key_encryption_type='NA' OR c.pvt_key_last_backup_date IS NULL OR c.expiry_date<=DATEADD(day,30,GETUTCDATE()) THEN 'REVIEW' ELSE 'INFO' END Status,
 CASE WHEN k.database_id IS NULL OR k.encryptor_type IS NULL THEN 'No visible protector; verify applicability and permissions'
      WHEN k.encryptor_type<>'CERTIFICATE' THEN 'Non-certificate protector; verify EKM/asymmetric key separately'
      WHEN c.certificate_id IS NULL THEN 'Certificate not visible locally; verify permissions and replica protector'
      WHEN c.pvt_key_encryption_type='NA' THEN 'No visible private key; investigate'
      WHEN c.pvt_key_last_backup_date IS NULL THEN 'No local private-key export evidence; verify secure backup'
      WHEN c.expiry_date<=DATEADD(day,30,GETUTCDATE()) THEN 'Expiry within 30 days or past; review policy; expiry alone does not stop TDE'
      ELSE 'Local metadata only; verify secure backup and recoverability' END Finding
FROM sys.databases d LEFT JOIN sys.dm_database_encryption_keys k ON k.database_id=d.database_id
LEFT JOIN master.sys.certificates c ON k.encryptor_type='CERTIFICATE' AND c.thumbprint=k.encryptor_thumbprint
WHERE d.database_id>4 AND (d.is_encrypted=1 OR k.encryption_state IN(2,3,4,5,6))
ORDER BY d.name;
-- Empty output is not evidence of complete coverage; compare with 67.

SET LOCK_TIMEOUT -1;
SET DEADLOCK_PRIORITY NORMAL;
