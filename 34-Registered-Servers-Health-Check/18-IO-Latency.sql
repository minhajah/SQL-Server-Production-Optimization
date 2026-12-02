/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 18-IO-Latency.sql
Purpose : IO Latency
Type    : Read-Only Monitoring Assessment
Impact  : Low - validation pending
Frequency: Daily (Proposed)
============================================================
*/

USE master;
GO

SET NOCOUNT ON;

------------------------------------------------------------
-- SECTION 1: IO Latency
------------------------------------------------------------

SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC, DB_NAME(v.database_id) AS Database_Name, f.name AS Logical_File, v.num_of_reads, v.num_of_writes,
 CAST(v.io_stall_read_ms*1.0/NULLIF(v.num_of_reads,0) AS decimal(19,2)) AS Avg_Read_MS,
 CAST(v.io_stall_write_ms*1.0/NULLIF(v.num_of_writes,0) AS decimal(19,2)) AS Avg_Write_MS,
 CASE WHEN (v.num_of_reads>=100 AND v.io_stall_read_ms*1.0/NULLIF(v.num_of_reads,0)>30) OR (v.num_of_writes>=100 AND v.io_stall_write_ms*1.0/NULLIF(v.num_of_writes,0)>30) THEN 'WARNING' ELSE 'INFO' END AS Status
FROM sys.dm_io_virtual_file_stats(NULL,NULL) v JOIN sys.master_files f ON f.database_id=v.database_id AND f.file_id=v.file_id;
-- Cumulative averages, not interval latency.
