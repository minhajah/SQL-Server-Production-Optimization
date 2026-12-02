/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 33-Storage-Performance-Diagnostics.sql
Purpose : Compare current file latency with historical values and volume capacity
Type    : Read-Only Monitoring Assessment
Impact  : Low to moderate - validation pending
Frequency: On demand (single affected instance)
============================================================
*/

USE master;
GO
SET NOCOUNT ON;

-- Run independently, not across a Registered Servers group.
-- Result sets are diagnostic evidence, not automatic remediation.
------------------------------------------------------------
-- SECTION 1: SQL file volumes
------------------------------------------------------------

SELECT DISTINCT f.database_id,DB_NAME(f.database_id) AS Database_Name,f.type_desc,f.physical_name,
 v.volume_mount_point,v.logical_volume_name,v.total_bytes/1073741824.0 AS Total_GB,
 v.available_bytes/1073741824.0 AS Free_GB
FROM sys.master_files f CROSS APPLY sys.dm_os_volume_stats(f.database_id,f.file_id) v;

------------------------------------------------------------
-- SECTION 2: Thirty-second interval and cumulative latency
------------------------------------------------------------

-- Two metadata snapshots; no workload generation. Default interval is 30 seconds.
DECLARE @RSIO TABLE (database_id int,file_id int,file_guid uniqueidentifier,physical_name nvarchar(260),sample_ms bigint,reads bigint,writes bigint,read_stall bigint,write_stall bigint,PRIMARY KEY(database_id,file_id));
DECLARE @RSIOStart datetime2(7)=SYSUTCDATETIME();
INSERT @RSIO SELECT v.database_id,v.file_id,f.file_guid,f.physical_name,v.sample_ms,v.num_of_reads,v.num_of_writes,v.io_stall_read_ms,v.io_stall_write_ms
FROM sys.dm_io_virtual_file_stats(NULL,NULL) v JOIN sys.master_files f ON f.database_id=v.database_id AND f.file_id=v.file_id;
WAITFOR DELAY '00:00:30';
;WITH D AS (
    SELECT DB_NAME(v.database_id) AS Database_Name,f.name AS Logical_File,f.type_desc AS File_Type,f.physical_name,
           v.num_of_reads AS Total_Reads,v.num_of_writes AS Total_Writes,
           CAST(v.io_stall_read_ms*1.0/NULLIF(v.num_of_reads,0) AS decimal(19,2)) AS Historical_Read_MS,
           CAST(v.io_stall_write_ms*1.0/NULLIF(v.num_of_writes,0) AS decimal(19,2)) AS Historical_Write_MS,
           CASE WHEN b.database_id IS NOT NULL AND v.sample_ms>b.sample_ms AND f.physical_name=b.physical_name
                     AND (f.file_guid=b.file_guid OR (f.file_guid IS NULL AND b.file_guid IS NULL))
                     AND v.num_of_reads>=b.reads AND v.num_of_writes>=b.writes AND v.io_stall_read_ms>=b.read_stall AND v.io_stall_write_ms>=b.write_stall THEN 1 ELSE 0 END AS ValidSample,
           v.num_of_reads-b.reads AS DeltaReads,v.num_of_writes-b.writes AS DeltaWrites,
           v.io_stall_read_ms-b.read_stall AS DeltaReadStall,v.io_stall_write_ms-b.write_stall AS DeltaWriteStall
    FROM sys.dm_io_virtual_file_stats(NULL,NULL) v JOIN sys.master_files f ON f.database_id=v.database_id AND f.file_id=v.file_id
    LEFT JOIN @RSIO b ON b.database_id=v.database_id AND b.file_id=v.file_id
), M AS (
    SELECT *, CASE WHEN ValidSample=1 THEN CAST(DeltaReadStall*1.0/NULLIF(DeltaReads,0) AS decimal(19,2)) END AS Current_Read_MS,
              CASE WHEN ValidSample=1 THEN CAST(DeltaWriteStall*1.0/NULLIF(DeltaWrites,0) AS decimal(19,2)) END AS Current_Write_MS FROM D
), I AS (
    SELECT *, CASE WHEN ValidSample=0 THEN 'REVIEW'
         WHEN (DeltaReads>=10 AND Current_Read_MS>30) OR (DeltaWrites>=10 AND Current_Write_MS>30) THEN 'WARNING'
         WHEN (Total_Reads>=100 AND Historical_Read_MS>30 AND DeltaReads<10) OR (Total_Writes>=100 AND Historical_Write_MS>30 AND DeltaWrites<10) THEN 'REVIEW'
         WHEN DeltaReads<10 AND DeltaWrites<10 THEN 'INFO' ELSE 'OK' END AS Status FROM M
)
SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC, Database_Name,Logical_File,File_Type,physical_name,ValidSample,CASE WHEN ValidSample=1 THEN DeltaReads END AS Interval_Reads,CASE WHEN ValidSample=1 THEN DeltaWrites END AS Interval_Writes,Current_Read_MS,Current_Write_MS,Historical_Read_MS,Historical_Write_MS,DATEDIFF(second,@RSIOStart,SYSUTCDATETIME()) AS Approx_Interval_Seconds,Status FROM I ORDER BY CASE Status WHEN 'WARNING' THEN 0 WHEN 'REVIEW' THEN 1 ELSE 2 END,Current_Write_MS DESC;

------------------------------------------------------------
-- SECTION 3: Current I/O related requests
------------------------------------------------------------

SELECT TOP (30) session_id,DB_NAME(database_id) AS Database_Name,wait_type,wait_time,wait_resource,command
FROM sys.dm_exec_requests WHERE session_id<>@@SPID AND
 (wait_type LIKE 'PAGEIOLATCH%' OR wait_type IN ('WRITELOG','IO_COMPLETION','ASYNC_IO_COMPLETION'))
ORDER BY wait_time DESC;
-- Correlate repeat samples with storage telemetry; no activity is not zero latency.
