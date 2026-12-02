/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 41-Database-File-Growth-Assessment.sql
Purpose : Database File Growth Assessment
Type    : Read-Only Monitoring Assessment
Impact  : Controlled - validation pending
Frequency: Daily / on demand
============================================================
*/

USE master;
GO
SET NOCOUNT ON;
------------------------------------------------------------
-- SECTION 1: Database File Growth Assessment
------------------------------------------------------------
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) AS Server_Name,SYSUTCDATETIME() AS Capture_Time_UTC, 41 AS Check_ID, q.* FROM (
SELECT CASE WHEN f.growth=0 OR (f.max_size>0 AND f.size>=f.max_size) THEN 'REVIEW' WHEN v.available_bytes IS NULL THEN 'REVIEW' WHEN v.available_bytes<1073741824 THEN 'WARNING' ELSE 'INFO' END AS Status,
 CONCAT(DB_NAME(f.database_id),' / ',f.name) AS Item,
 CONCAT('Type=',f.type_desc,'; allocated MB=',f.size/128.0,'; max pages=',f.max_size,'; growth=',f.growth,'; percent growth=',f.is_percent_growth,'; volume free MB=',v.available_bytes/1048576.0,'; restrictions may be intentional') AS Finding
FROM sys.master_files f JOIN sys.databases d ON d.database_id=f.database_id
OUTER APPLY sys.dm_os_volume_stats(f.database_id,f.file_id) v
WHERE f.type IN (0,1) AND d.state=0 AND d.is_read_only=0 AND d.source_database_id IS NULL
) q;
