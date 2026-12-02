/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 13-Deadlock-History.sql
Purpose : Deadlock History
Type    : Read-Only Monitoring Assessment
Impact  : Controlled - validate history and DMV overhead
Frequency: On Demand
============================================================
*/

USE master;
GO

SET NOCOUNT ON;

------------------------------------------------------------
-- SECTION 1: Deadlock History
------------------------------------------------------------

DECLARE @Target xml;
SELECT @Target=TRY_CAST(t.target_data AS xml) FROM sys.dm_xe_sessions s JOIN sys.dm_xe_session_targets t ON s.address=t.event_session_address
WHERE s.name='system_health' AND t.target_name='ring_buffer';
SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC, @Target.value('count(/RingBufferTarget/event[@name="xml_deadlock_report"])','int') AS Retained_Deadlocks,
 @Target.value('(/RingBufferTarget/@truncated)[1]','int') AS Truncated,
 CASE WHEN @Target IS NULL THEN 'REVIEW' WHEN @Target.exist('/RingBufferTarget/event[@name="xml_deadlock_report"]')=1 THEN 'WARNING' ELSE 'REVIEW' END AS Status;
-- Retained ring buffer only; not complete 24-hour history.
