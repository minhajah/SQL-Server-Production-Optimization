/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 14-TempDB-Utilization.sql
Purpose : TempDB Utilization
Type    : Read-Only Monitoring Assessment
Impact  : Low - validation pending
Frequency: Daily (Proposed)
============================================================
*/

USE master;
GO

SET NOCOUNT ON;

------------------------------------------------------------
-- SECTION 1: TempDB Utilization
------------------------------------------------------------

;WITH T AS (
 SELECT CASE WHEN COUNT_BIG(*)=COUNT_BIG(total_page_count) THEN SUM(CONVERT(bigint,total_page_count)) END AS total_pages,
 CASE WHEN COUNT_BIG(*)=COUNT_BIG(unallocated_extent_page_count) THEN SUM(CONVERT(bigint,unallocated_extent_page_count)) END AS free_pages,
 CASE WHEN COUNT_BIG(*)=COUNT_BIG(version_store_reserved_page_count) THEN SUM(CONVERT(bigint,version_store_reserved_page_count)) END AS version_pages,
 CASE WHEN COUNT_BIG(*)=COUNT_BIG(internal_object_reserved_page_count) THEN SUM(CONVERT(bigint,internal_object_reserved_page_count)) END AS internal_pages,
 CASE WHEN COUNT_BIG(*)=COUNT_BIG(user_object_reserved_page_count) THEN SUM(CONVERT(bigint,user_object_reserved_page_count)) END AS user_pages
 FROM tempdb.sys.dm_db_file_space_usage
), U AS (
 SELECT *,100.0*(total_pages-free_pages)/NULLIF(total_pages,0) AS used_pct FROM T
), A AS (
 SELECT *,CASE WHEN total_pages IS NULL OR total_pages<=0 OR free_pages IS NULL OR free_pages<0 OR free_pages>total_pages THEN 'REVIEW'
 WHEN used_pct>=95 AND free_pages/128.0<512 THEN 'CRITICAL'
 WHEN used_pct>=90 AND free_pages/128.0<1024 THEN 'WARNING'
 WHEN version_pages IS NULL OR internal_pages IS NULL OR user_pages IS NULL THEN 'REVIEW'
 WHEN used_pct>=90 THEN 'REVIEW' ELSE 'INFO' END AS Status FROM U
)
SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name,SYSUTCDATETIME() AS Capture_Time_UTC,total_pages/128.0 AS Total_Data_MB,free_pages/128.0 AS Unallocated_MB,version_pages/128.0 AS Version_Store_MB,internal_pages/128.0 AS Internal_MB,user_pages/128.0 AS User_MB,CAST(used_pct AS decimal(9,2)) AS Allocated_Used_Pct,Status FROM A;
