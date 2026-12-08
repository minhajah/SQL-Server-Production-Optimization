/*
Module 34 - Registered Servers Health Check
52-SQL-Server-Patch-Compliance.sql
Revision 3.0-A - read-only Windows build assessment; SQL Server 2016+
Edit approved targets in the same block in both 52 and 55.
*/
USE master;
SET NOCOUNT ON;
DECLARE @PatchCaptureUTC datetime2(7)=SYSUTCDATETIME();
IF OBJECT_ID('tempdb..#RS34Findings') IS NOT NULL DROP TABLE #RS34Findings;
CREATE TABLE #RS34Findings (Check_ID int, Status varchar(12), Item nvarchar(512), Finding nvarchar(4000));
BEGIN TRY
    DECLARE @P52ReferenceDate date = CONVERT(date,'20261208',112);
    DECLARE @P52MaxReferenceAge int = 90;
    DECLARE @P52Targets TABLE
    (
        MajorVersion int NOT NULL,
        Branch varchar(8) NOT NULL,
        ReferenceBuild int NOT NULL,
        ReferenceRevision int NOT NULL,
        ReferenceLabel varchar(40) NOT NULL,
        ApprovedBuild int NULL,
        ApprovedRevision int NULL,
        DeadlineUTC date NULL,
        PRIMARY KEY (MajorVersion, Branch)
    );
    INSERT @P52Targets VALUES
        (14,'CU',  3570,2,'CU31 + GDR',NULL,NULL,NULL),
        (14,'GDR', 2150,2,'GDR',       NULL,NULL,NULL),
        (15,'CU',  4510,2,'CU32 + GDR',NULL,NULL,NULL),
        (15,'GDR', 2210,4,'GDR',       NULL,NULL,NULL),
        (16,'CU',  4325,4,'CU28',      NULL,NULL,NULL),
        (16,'GDR', 1220,3,'GDR',       NULL,NULL,NULL),
        (17,'CU',  5065,9,'CU11',      NULL,NULL,NULL),
        (17,'GDR', 1155,3,'GDR',       NULL,NULL,NULL);

    DECLARE @P52Version nvarchar(128) = CONVERT(nvarchar(128),SERVERPROPERTY('ProductVersion'));
    DECLARE @P52CU nvarchar(128) = CONVERT(nvarchar(128),SERVERPROPERTY('ProductUpdateLevel'));
    DECLARE @P52Major int = TRY_CONVERT(int,PARSENAME(@P52Version,4));
    DECLARE @P52Minor int = TRY_CONVERT(int,PARSENAME(@P52Version,3));
    DECLARE @P52Build int = TRY_CONVERT(int,PARSENAME(@P52Version,2));
    DECLARE @P52Revision int = TRY_CONVERT(int,PARSENAME(@P52Version,1));
    DECLARE @P52Branch varchar(8), @P52Status varchar(12), @P52Reason nvarchar(512);
    DECLARE @P52RefBuild int, @P52RefRevision int, @P52Label varchar(40),
        @P52ApprovedBuild int, @P52ApprovedRevision int, @P52Deadline date,
        @P52TargetBuild int, @P52TargetRevision int;
    -- Conservative branch identification for supported Windows build families.
    -- RTM is not presumed to be an approved GDR servicing policy.
    SET @P52Branch = CASE
        WHEN @P52Major=14 AND @P52Build BETWEEN 3000 AND 3999 THEN 'CU'
        WHEN @P52Major IN (15,16,17) AND @P52Build BETWEEN 4000 AND 5999 THEN 'CU'
        WHEN @P52Major IN (14,15) AND @P52Build BETWEEN 2000 AND 2999 THEN 'GDR'
        WHEN @P52Major IN (16,17) AND @P52Build BETWEEN 1001 AND 1999 THEN 'GDR'
        ELSE 'UNKNOWN' END;
    -- A CU label inconsistent with the inferred build family is not trusted.
    IF @P52CU LIKE 'CU%' AND @P52Branch <> 'CU' SET @P52Branch='UNKNOWN';

    SELECT @P52RefBuild=ReferenceBuild,@P52RefRevision=ReferenceRevision,@P52Label=ReferenceLabel,
        @P52ApprovedBuild=ApprovedBuild,@P52ApprovedRevision=ApprovedRevision,@P52Deadline=DeadlineUTC
    FROM @P52Targets WHERE MajorVersion=@P52Major AND Branch=@P52Branch;
    SET @P52TargetBuild=COALESCE(@P52ApprovedBuild,@P52RefBuild);
    SET @P52TargetRevision=COALESCE(@P52ApprovedRevision,@P52RefRevision);

    IF @P52Major IS NULL OR @P52Minor IS NULL OR @P52Build IS NULL OR @P52Revision IS NULL
        SELECT @P52Status='ERROR',@P52Reason=N'Invalid or missing installed build';
    ELSE IF @P52Major<=13
        SELECT @P52Status='REVIEW',@P52Reason=N'Legacy SQL version; verify service pack, lifecycle, ESU eligibility and applicable security build';
    ELSE IF @P52Minor<>0 OR @P52RefBuild IS NULL
        SELECT @P52Status='REVIEW',@P52Reason=N'Unknown or RTM servicing branch; verify applicable CU/GDR target';
    ELSE IF (@P52ApprovedBuild IS NULL AND @P52ApprovedRevision IS NOT NULL)
         OR (@P52ApprovedBuild IS NOT NULL AND @P52ApprovedRevision IS NULL)
         OR (@P52Deadline IS NOT NULL AND @P52ApprovedBuild IS NULL)
         OR @P52ApprovedRevision<0
         OR (@P52ApprovedBuild IS NOT NULL AND NOT (
             (@P52Branch='CU' AND ((@P52Major=14 AND @P52ApprovedBuild BETWEEN 3000 AND 3999)
                 OR (@P52Major IN (15,16,17) AND @P52ApprovedBuild BETWEEN 4000 AND 5999)))
             OR (@P52Branch='GDR' AND ((@P52Major IN (14,15) AND @P52ApprovedBuild BETWEEN 2000 AND 2999)
                 OR (@P52Major IN (16,17) AND @P52ApprovedBuild BETWEEN 1001 AND 1999)))))
        SELECT @P52Status='ERROR',@P52Reason=N'Invalid approved baseline configuration';
    ELSE IF @P52ApprovedBuild IS NULL AND (DATEDIFF(day,@P52ReferenceDate,CONVERT(date,SYSUTCDATETIME()))>@P52MaxReferenceAge OR @P52ReferenceDate>CONVERT(date,SYSUTCDATETIME()))
        SELECT @P52Status='REVIEW',@P52Reason=N'Published reference date is stale or future; refresh patch targets';
    ELSE IF @P52Build<@P52TargetBuild OR (@P52Build=@P52TargetBuild AND @P52Revision<@P52TargetRevision)
        SELECT @P52Status=CASE WHEN @P52Deadline IS NOT NULL AND CONVERT(date,SYSUTCDATETIME())>@P52Deadline THEN 'CRITICAL' ELSE 'WARNING' END,
            @P52Reason=CASE WHEN @P52Branch='CU' THEN N'CU update required - below selected target' ELSE N'GDR security update required - below selected target' END;
    ELSE IF @P52ApprovedBuild IS NULL
        SELECT @P52Status='INFO',@P52Reason=N'Meets published reference; approved policy not configured';
    ELSE
        SELECT @P52Status='OK',@P52Reason=N'Meets configured approved target';

    INSERT #RS34Findings (Check_ID,Status,Item,Finding)
    VALUES (52,@P52Status,N'SQL Server patch compliance',CONCAT(@P52Reason,
        N'; installed build=',COALESCE(@P52Version,N'UNKNOWN'),N'; installed CU=',COALESCE(@P52CU,N'NULL'),
        N'; branch=',@P52Branch,N'; target build=',CASE WHEN @P52TargetBuild IS NULL THEN N'N/A' ELSE CONCAT(@P52Major,N'.0.',@P52TargetBuild,N'.',@P52TargetRevision) END,
        N'; target type=',CASE WHEN @P52ApprovedBuild IS NULL THEN N'Published reference (not approved policy)' ELSE N'Approved policy' END,
        N'; published build=',CASE WHEN @P52RefBuild IS NULL THEN N'N/A' ELSE CONCAT(@P52Major,N'.0.',@P52RefBuild,N'.',@P52RefRevision) END,
        N'; published update=',COALESCE(@P52Label,'N/A'),N'; reference date=',CONVERT(char(10),@P52ReferenceDate,23),
        N'; deadline UTC=',COALESCE(CONVERT(char(10),@P52Deadline,23),'N/A'),N'; verify applicable KB and change approval'));
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (52,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;

SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name,
 @PatchCaptureUTC AS Capture_Time_UTC, Check_ID, Status, Item, Finding,
 CONVERT(nvarchar(128),SERVERPROPERTY('ProductVersion')) AS Product_Version,
 CONVERT(nvarchar(128),SERVERPROPERTY('ProductLevel')) AS Product_Level,
 CONVERT(nvarchar(128),SERVERPROPERTY('ProductUpdateLevel')) AS CU_Level,
 CONVERT(nvarchar(128),SERVERPROPERTY('ProductUpdateReference')) AS KB_Reference,
 CONVERT(nvarchar(128),SERVERPROPERTY('Edition')) AS Edition
FROM #RS34Findings;
DROP TABLE #RS34Findings;
