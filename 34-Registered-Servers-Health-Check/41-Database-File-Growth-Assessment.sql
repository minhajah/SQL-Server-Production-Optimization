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
SELECT CASE WHEN f.growth=0 OR f.max_size=0 OR h.RemainingBytes<=0 THEN 'REVIEW'
 WHEN v.available_bytes IS NULL OR v.available_bytes<0 OR h.RemainingBytes IS NULL THEN 'REVIEW'
 WHEN v.available_bytes<1073741824 OR v.available_bytes<x.NextGrowthBytes OR h.RemainingBytes<x.NextGrowthBytes THEN 'WARNING'
 WHEN h.RemainingBytes<1073741824 THEN 'REVIEW' ELSE 'INFO' END AS Status,
 CONCAT(DB_NAME(f.database_id),' / ',f.name) AS Item,
 CONCAT('Type=',f.type_desc,'; allocated MB=',f.size/128.0,'; max pages=',f.max_size,'; growth=',f.growth,'; percent growth=',f.is_percent_growth,'; volume free MB=',v.available_bytes/1048576.0,'; restrictions may be intentional; remaining configured or engine growth MB=',h.RemainingBytes/1048576.0,'; estimated next growth MB=',x.NextGrowthBytes/1048576.0,'; shared volume capacity not additive; internal free space not measured') AS Finding
FROM (
 SELECT database_id,file_id,name,type,type_desc,size,max_size,growth,is_percent_growth,state FROM sys.master_files WHERE database_id<>2
 UNION ALL
 SELECT 2,file_id,name,type,type_desc,size,max_size,growth,is_percent_growth,state FROM tempdb.sys.database_files
) f JOIN sys.databases d ON d.database_id=f.database_id
OUTER APPLY sys.dm_os_volume_stats(f.database_id,f.file_id) v
CROSS APPLY (SELECT CASE WHEN f.is_percent_growth=1 THEN CEILING(CONVERT(decimal(28,4),f.size)*f.growth/100.0/8)*65536 ELSE CONVERT(bigint,f.growth)*8192 END AS NextGrowthBytes) x
CROSS APPLY (SELECT (CASE WHEN f.max_size=0 OR f.growth=0 THEN CONVERT(bigint,f.size) WHEN f.max_size=-1 AND f.type=1 THEN CONVERT(bigint,268435456) WHEN f.max_size=-1 AND f.type=0 THEN CONVERT(bigint,2147483647) ELSE CONVERT(bigint,f.max_size) END-CONVERT(bigint,f.size))*8192 AS RemainingBytes) h
WHERE f.type IN (0,1) AND f.state=0 AND d.state=0 AND d.is_read_only=0 AND d.source_database_id IS NULL
) q;
