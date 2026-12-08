/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 05-Disk-Space.sql
Purpose : Disk Space
Type    : Read-Only Monitoring Assessment
Impact  : Low - validation pending
Frequency: Daily (Proposed)
============================================================
*/

USE master;
GO

SET NOCOUNT ON;

------------------------------------------------------------
-- SECTION 1: Disk Space
------------------------------------------------------------

SELECT DISTINCT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC, COALESCE(NULLIF(v.volume_mount_point,''),CONCAT(DB_NAME(f.database_id),' / ',f.name)) AS volume_mount_point, CAST(v.total_bytes/1073741824.0 AS decimal(19,2)) AS Total_GB,
 CAST(v.available_bytes/1073741824.0 AS decimal(19,2)) AS Free_GB,
 CAST(100.0*v.available_bytes/NULLIF(v.total_bytes,0) AS decimal(9,2)) AS Free_Pct,
 CASE WHEN v.available_bytes IS NULL OR v.total_bytes IS NULL OR v.total_bytes<=0 OR v.available_bytes<0 OR v.available_bytes>v.total_bytes THEN 'REVIEW' WHEN 100.0*v.available_bytes/NULLIF(v.total_bytes,0)<10 THEN 'CRITICAL' WHEN 100.0*v.available_bytes/NULLIF(v.total_bytes,0)<20 OR v.available_bytes<1073741824 THEN 'WARNING' ELSE 'OK' END AS Status
FROM sys.master_files f OUTER APPLY sys.dm_os_volume_stats(f.database_id,f.file_id) v WHERE f.state=0 AND f.type IN (0,1);
-- Only volumes hosting SQL files.
