/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 34-TempDB-Diagnostics.sql
Purpose : Inspect tempdb space, file configuration and active allocation waits
Type    : Read-Only Monitoring Assessment
Impact  : Low to moderate - validation pending
Frequency: On demand (single affected instance)
============================================================
*/

USE tempdb;
GO
SET NOCOUNT ON;

-- Run independently, not across a Registered Servers group.
-- Result sets are diagnostic evidence, not automatic remediation.
------------------------------------------------------------
-- SECTION 1: File sizes and growth
------------------------------------------------------------

SELECT @@SERVERNAME AS Server_Name, file_id,name,type_desc,physical_name,
 size/128.0 AS Size_MB,max_size AS Max_Size_Pages,growth AS Growth_Raw,is_percent_growth
FROM sys.database_files ORDER BY file_id;

------------------------------------------------------------
-- SECTION 2: Data and log utilization
------------------------------------------------------------

SELECT file_id,total_page_count/128.0 AS Data_MB,unallocated_extent_page_count/128.0 AS Free_MB,
 user_object_reserved_page_count/128.0 AS User_MB,internal_object_reserved_page_count/128.0 AS Internal_MB,
 version_store_reserved_page_count/128.0 AS Version_Store_MB
FROM sys.dm_db_file_space_usage;
SELECT total_log_size_in_bytes/1048576.0 AS Log_MB,used_log_space_in_percent FROM sys.dm_db_log_space_usage;

------------------------------------------------------------
-- SECTION 3: Active tempdb waits and task allocations
------------------------------------------------------------

SELECT TOP (30) session_id,wait_type,wait_duration_ms,resource_description,blocking_session_id
FROM sys.dm_os_waiting_tasks WHERE (wait_type LIKE 'PAGELATCH%' OR wait_type LIKE 'PAGEIOLATCH%')
 AND resource_description LIKE '2:%' ORDER BY wait_duration_ms DESC;
SELECT TOP (30) session_id,request_id,exec_context_id,
 (user_objects_alloc_page_count-user_objects_dealloc_page_count)/128.0 AS Net_User_MB,
 (internal_objects_alloc_page_count-internal_objects_dealloc_page_count)/128.0 AS Net_Internal_MB
FROM sys.dm_db_task_space_usage WHERE session_id<>@@SPID
ORDER BY (internal_objects_alloc_page_count-internal_objects_dealloc_page_count) DESC;
-- PAGELATCH is not physical I/O; verify page type and repeated contention before file changes.
