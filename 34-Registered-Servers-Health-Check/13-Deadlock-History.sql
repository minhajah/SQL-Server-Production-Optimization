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
SET LOCK_TIMEOUT 5000;
SET DEADLOCK_PRIORITY LOW;

------------------------------------------------------------
-- SECTION 1: Assessment Data Structure
------------------------------------------------------------

IF OBJECT_ID('tempdb..#RS34Findings') IS NOT NULL
    DROP TABLE #RS34Findings;

CREATE TABLE #RS34Findings
(
    Check_ID INT,
    Status VARCHAR(12),
    Item NVARCHAR(512),
    Finding NVARCHAR(4000)
);

------------------------------------------------------------
-- SECTION 2: Deadlock History
------------------------------------------------------------

BEGIN TRY
    DECLARE @DeadlockTarget XML, @DeadlockCount INT, @Truncated INT;
    SELECT @DeadlockTarget = TRY_CAST(t.target_data AS XML)
    FROM sys.dm_xe_sessions AS s
    JOIN sys.dm_xe_session_targets AS t ON s.address = t.event_session_address
    WHERE s.name = 'system_health' AND t.target_name = 'ring_buffer';
    IF @DeadlockTarget IS NULL
        INSERT #RS34Findings VALUES (13, 'REVIEW', 'system_health', 'Ring buffer unavailable');
    ELSE
    BEGIN
        SET @DeadlockCount = @DeadlockTarget.value('count(/RingBufferTarget/event[@name="xml_deadlock_report"])', 'int');
        SET @Truncated = @DeadlockTarget.value('(/RingBufferTarget/@truncated)[1]', 'int');
        INSERT #RS34Findings VALUES (13, CASE WHEN @DeadlockCount > 0 THEN 'WARNING' ELSE 'REVIEW' END,
            'system_health', CONCAT('Retained ring-buffer deadlocks=', @DeadlockCount,
            '; truncated=', @Truncated, '; retention limited; not a complete 24-hour history'));
    END;
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (13, 'ERROR', 'Check failed', ERROR_MESSAGE());
END CATCH;

------------------------------------------------------------
-- SECTION 3: Final Result
------------------------------------------------------------

SELECT CAST(SERVERPROPERTY('ServerName') AS NVARCHAR(128)) AS Server_Name,
       SYSUTCDATETIME() AS Capture_Time_UTC, Check_ID, Status, Item, Finding
FROM #RS34Findings
ORDER BY CASE Status WHEN 'ERROR' THEN 0 WHEN 'CRITICAL' THEN 1 WHEN 'WARNING' THEN 2 WHEN 'REVIEW' THEN 3 ELSE 4 END, Check_ID, Item;

DROP TABLE #RS34Findings;
SET LOCK_TIMEOUT -1;
SET DEADLOCK_PRIORITY NORMAL;
