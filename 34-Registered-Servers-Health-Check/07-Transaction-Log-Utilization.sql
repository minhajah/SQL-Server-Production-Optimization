/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 07-Transaction-Log-Utilization.sql
Purpose : Transaction Log Utilization
Type    : Read-Only Monitoring Assessment
Impact  : Low - validation pending
Frequency: Daily (Proposed)
============================================================
*/

USE master;
GO

SET NOCOUNT ON;

------------------------------------------------------------
-- SECTION 1: Transaction Log Utilization
------------------------------------------------------------

-- DBCC SQLPERF is a read-only diagnostic; no temporary storage is needed.
-- SSMS adds the server name to each result. Log reuse waits: script 03.
DBCC SQLPERF(LOGSPACE) WITH NO_INFOMSGS;
