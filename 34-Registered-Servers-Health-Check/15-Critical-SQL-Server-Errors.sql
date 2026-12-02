/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 15-Critical-SQL-Server-Errors.sql
Purpose : Critical SQL Server Errors
Type    : Read-Only Monitoring Assessment
Impact  : Controlled - validate history and DMV overhead
Frequency: On Demand
============================================================
*/

USE master;
GO
SET NOCOUNT ON;

------------------------------------------------------------
-- SECTION 1: Bounded current error log review (on demand)
------------------------------------------------------------
-- Table variable is required to capture the procedure output for size validation.
DECLARE @Inventory TABLE (ArchiveNumber int, LogDate datetime, LogSizeBytes bigint);
DECLARE @Bytes bigint;
INSERT @Inventory EXEC master.sys.sp_enumerrorlogs @p1=1;
SELECT @Bytes=LogSizeBytes FROM @Inventory WHERE ArchiveNumber=0;
IF @Bytes IS NULL OR @Bytes<0 OR @Bytes>52428800
BEGIN
    SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name,
           SYSUTCDATETIME() AS Capture_Time_UTC, @Bytes AS Log_Size_Bytes,
           'REVIEW: current log skipped; unknown size or greater than 50 MB' AS Finding;
    RETURN;
END;
-- Run individually; output schema differs for skipped logs. Log can grow after check.
-- Current log only, severity lines only, no archive scan.
EXEC master.sys.sp_readerrorlog 0,1,N'Severity:';
