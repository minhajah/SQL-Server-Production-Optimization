/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 37-Query-Performance-Diagnostics.sql
Purpose : Find resource-heavy cached statements and optionally inspect one chosen plan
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
-- SECTION 1: Rank recent cached statements by CPU, reads and duration
------------------------------------------------------------

DECLARE @LookbackHours int=24, @Top int=30;
;WITH Q AS (
 SELECT q.query_hash,q.plan_handle,q.sql_handle,q.statement_start_offset,q.statement_end_offset,
 q.execution_count,q.last_execution_time,q.total_worker_time,q.total_logical_reads,q.total_elapsed_time,
 ROW_NUMBER() OVER(ORDER BY q.total_worker_time DESC) AS CPU_Rank,
 ROW_NUMBER() OVER(ORDER BY q.total_logical_reads DESC) AS Reads_Rank,
 ROW_NUMBER() OVER(ORDER BY q.total_elapsed_time DESC) AS Duration_Rank
 FROM sys.dm_exec_query_stats q WHERE q.last_execution_time>=DATEADD(hour,-@LookbackHours,GETDATE())
)
SELECT @@SERVERNAME AS Server_Name, q.query_hash,q.plan_handle,q.execution_count,q.last_execution_time,
 q.total_worker_time/1000.0 AS Total_CPU_ms,q.total_logical_reads,q.total_elapsed_time/1000.0 AS Total_Elapsed_ms,
 q.total_worker_time/1000.0/NULLIF(q.execution_count,0) AS Avg_CPU_ms,
 q.CPU_Rank,q.Reads_Rank,q.Duration_Rank,
 LEFT(SUBSTRING(t.text,(q.statement_start_offset/2)+1,
 ((CASE WHEN q.statement_end_offset=-1 THEN DATALENGTH(t.text) ELSE q.statement_end_offset END-q.statement_start_offset)/2)+1),4000) AS Statement_Text
FROM Q q OUTER APPLY sys.dm_exec_sql_text(q.sql_handle) t
WHERE q.CPU_Rank<=@Top OR q.Reads_Rank<=@Top OR q.Duration_Rank<=@Top ORDER BY q.CPU_Rank;
-- Totals are since compilation, not last 24h; recent execution filter only. Text may contain sensitive data.

------------------------------------------------------------
-- SECTION 2: Optional selected cached plan (disabled by default)
------------------------------------------------------------

DECLARE @PlanHandle varbinary(64)=NULL; -- Paste one verified plan handle only when needed.
IF @PlanHandle IS NOT NULL
 SELECT query_plan FROM sys.dm_exec_query_plan(@PlanHandle);
-- Cached plans may disappear; inspect estimates, scans, spills and existing indexes. No automatic index creation.
