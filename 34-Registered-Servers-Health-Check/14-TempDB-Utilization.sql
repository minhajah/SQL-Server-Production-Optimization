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

SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC, SUM(CONVERT(bigint,total_page_count))/128.0 AS Total_Data_MB,
 SUM(CONVERT(bigint,unallocated_extent_page_count))/128.0 AS Unallocated_MB,
 SUM(CONVERT(bigint,version_store_reserved_page_count))/128.0 AS Version_Store_MB,
 SUM(CONVERT(bigint,internal_object_reserved_page_count))/128.0 AS Internal_MB,
 SUM(CONVERT(bigint,user_object_reserved_page_count))/128.0 AS User_MB,
 CAST(100.0*(SUM(CONVERT(bigint,total_page_count))-SUM(CONVERT(bigint,unallocated_extent_page_count)))/NULLIF(SUM(CONVERT(bigint,total_page_count)),0) AS decimal(9,2)) AS Allocated_Used_Pct
FROM tempdb.sys.dm_db_file_space_usage;
