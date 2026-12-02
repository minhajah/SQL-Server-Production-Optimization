/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 49-Connection-and-Session-Assessment.sql
Purpose : Connection and Session Assessment
Type    : Read-Only Monitoring Assessment
Impact  : Controlled - validation pending
Frequency: On demand (single affected instance)
============================================================
*/

USE master;
GO
SET NOCOUNT ON;
------------------------------------------------------------
-- SECTION 1: Connection and Session Assessment
------------------------------------------------------------
SELECT program_name,host_name,status,COUNT(*) AS Sessions,SUM(CASE WHEN open_transaction_count>0 THEN 1 ELSE 0 END) AS Open_Transaction_Sessions FROM sys.dm_exec_sessions WHERE is_user_process=1 GROUP BY program_name,host_name,status ORDER BY Sessions DESC;
SELECT TOP (100) session_id,login_name,program_name,host_name,status,open_transaction_count,last_request_end_time FROM sys.dm_exec_sessions WHERE is_user_process=1 AND open_transaction_count>0 ORDER BY last_request_end_time;
