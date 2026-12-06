/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 67-TDE-Status-Assessment.sql
Type    : Read-Only Monitoring Assessment
Impact  : Controlled - UAT validation pending
Frequency: Daily via 55; targeted standalone
============================================================
*/
USE master;
GO
SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
SET DEADLOCK_PRIORITY LOW;

SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) Server_Name, SYSUTCDATETIME() Capture_Time_UTC, q.*
FROM (
SELECT 67, CASE WHEN d.state<>0 OR d.source_database_id IS NOT NULL THEN 'REVIEW'
 WHEN k.encryption_state=3 AND d.is_encrypted=1 THEN 'OK'
 ELSE 'REVIEW' END,
 d.name,
 CONCAT(N'Database state=',d.state_desc,N'; TDE flag=',d.is_encrypted,
 N'; encryption state=',CASE k.encryption_state WHEN 0 THEN 'NO KEY' WHEN 1 THEN 'UNENCRYPTED' WHEN 2 THEN 'ENCRYPTING' WHEN 3 THEN 'ENCRYPTED' WHEN 4 THEN 'KEY CHANGE' WHEN 5 THEN 'DECRYPTING' WHEN 6 THEN 'PROTECTION CHANGE' ELSE CASE WHEN d.is_encrypted=0 AND d.state=0 THEN 'NO VISIBLE KEY' ELSE 'UNKNOWN' END END,
 N'; progress percent=',COALESCE(CONVERT(varchar(30),k.percent_complete),'N/A'),
 N'; algorithm=',COALESCE(k.key_algorithm,'N/A'),N'; key bits=',COALESCE(CONVERT(varchar(12),k.key_length),'N/A'),
 N'; verify approved TDE policy and replica evidence')
FROM sys.databases d LEFT JOIN sys.dm_database_encryption_keys k ON k.database_id=d.database_id
WHERE d.database_id>4
) q(Check_ID,Status,Item,Finding);

SET LOCK_TIMEOUT -1;
SET DEADLOCK_PRIORITY NORMAL;
