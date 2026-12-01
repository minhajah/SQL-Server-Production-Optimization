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
-- SECTION 2: Critical SQL Server Errors
------------------------------------------------------------

BEGIN TRY
    DECLARE @RS34LogInventory TABLE (ArchiveNumber INT, LogDate DATETIME, LogSizeBytes BIGINT);
    DECLARE @RS34Errors TABLE (LogDate DATETIME, ProcessInfo NVARCHAR(128), LogText NVARCHAR(MAX));
    DECLARE @RS34LogBytes BIGINT, @RS34Since DATETIME = DATEADD(HOUR,-24,GETDATE());
    INSERT @RS34LogInventory EXEC master.sys.sp_enumerrorlogs @p1 = 1;
    SELECT @RS34LogBytes = LogSizeBytes FROM @RS34LogInventory WHERE ArchiveNumber = 0;
    IF @RS34LogBytes IS NULL OR @RS34LogBytes < 0 OR @RS34LogBytes > 52428800
        INSERT #RS34Findings VALUES (15, 'REVIEW', 'Current error log', CONCAT('Skipped: size unavailable or exceeds 50 MB; bytes=', @RS34LogBytes));
    ELSE
    BEGIN
        INSERT @RS34Errors EXEC master.dbo.xp_readerrorlog 0, 1, N'Severity:', NULL, @RS34Since, NULL, N'desc';
        INSERT #RS34Findings
        SELECT TOP (100) 15, 'REVIEW', CONVERT(NVARCHAR(30),LogDate,121), LEFT(LogText,1000)
        FROM @RS34Errors ORDER BY LogDate DESC;
        IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID = 15)
            INSERT #RS34Findings VALUES (15, 'INFO', 'Current error log', 'No severity lines found in current log; archives not scanned');
    END;
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (15, 'ERROR', 'Check failed', ERROR_MESSAGE());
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
