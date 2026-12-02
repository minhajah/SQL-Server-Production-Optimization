/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 16-High-Resource-Queries.sql
Purpose : High Resource Queries
Type    : Read-Only Monitoring Assessment
Impact  : Controlled - validate history and DMV overhead
Frequency: On Demand
============================================================
*/

USE master;
GO

SET NOCOUNT ON;

------------------------------------------------------------
-- SECTION 1: High Resource Queries
------------------------------------------------------------

SELECT TOP (20) CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC, CONVERT(varchar(18),query_hash,1) AS Query_Hash, execution_count,
 total_worker_time/1000.0 AS Total_CPU_MS, total_worker_time/1000.0/NULLIF(execution_count,0) AS Avg_CPU_MS,
 total_logical_reads, total_logical_reads*1.0/NULLIF(execution_count,0) AS Avg_Logical_Reads,
 total_elapsed_time/1000.0/NULLIF(execution_count,0) AS Avg_Elapsed_MS, last_execution_time
FROM sys.dm_exec_query_stats ORDER BY total_worker_time DESC;
-- Plan-cache lifetime totals, not daily deltas; query text omitted by default.
