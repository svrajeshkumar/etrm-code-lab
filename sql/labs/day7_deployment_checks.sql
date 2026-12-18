/* =====================================================================
   DAY 7 | Deployment scripts for CR-1042, the production way
   pre-checks -> deploy (idempotent) -> post-checks -> rollback (tested!)
   Run each section as its own step in the runbook. Capture the output
   in the change ticket.
   ===================================================================== */
USE ETRM_LAB;
GO

/* ===================== A. PRE-DEPLOYMENT CHECKS ===================== */
SELECT @@SERVERNAME AS server_name, DB_NAME() AS database_name, SYSDATETIME() AS run_at,
       SUSER_SNAME() AS run_by;                                          -- right box? right DB?
SELECT name, OBJECT_ID(name) AS object_id_if_exists
FROM (VALUES ('dbo.USER_cr1042_credit_limit'), ('dbo.USER_cr1042_audit'),
             ('dbo.usp_cr1042_party_exposure'), ('dbo.usp_cr1042_daily_exceptions')) v(name);
-- Is any EOD / batch session running? Do not deploy into a running batch.
SELECT session_id, login_name, program_name, status
FROM sys.dm_exec_sessions WHERE is_user_process = 1 AND program_name LIKE '%batch%';
GO

/* ===================== B. DEPLOY =====================
   :r includes work in SSMS SQLCMD mode (Query > SQLCMD Mode) and in sqlcmd.
   Order matters: tables -> data -> procs.                                   */
-- :r ..\04_user_tables_cr1042.sql
-- :r .\day5_cr1042.sql            (procs/view section only in real life)
GO

/* ===================== C. POST-DEPLOYMENT CHECKS ===================== */
SELECT 'credit limits loaded' AS check_name, COUNT(*) AS value FROM dbo.USER_cr1042_credit_limit
UNION ALL SELECT 'active limits today', COUNT(*) FROM dbo.USER_cr1042_credit_limit
          WHERE CAST(SYSDATETIME() AS DATE) BETWEEN valid_from AND valid_to
UNION ALL SELECT 'audit rows (expect 0 at go-live)', COUNT(*) FROM dbo.USER_cr1042_audit;
-- smoke test the procs (read-only)
EXEC dbo.usp_cr1042_party_exposure @party_id = 2001, @asof = '2026-12-11';
GO

/* ===================== D. ROLLBACK (rehearsed in UAT) =====================
   Code rollback = disable/remove the Ops Service definition (done in the ETRM GUI / migration tool).
   DB rollback below keeps the AUDIT data (never destroy evidence) and only removes procs.   */
-- DROP PROCEDURE IF EXISTS dbo.usp_cr1042_daily_exceptions;
-- DROP PROCEDURE IF EXISTS dbo.usp_cr1042_party_exposure;
-- DROP VIEW IF EXISTS dbo.v_cr1042_cpty_exposure;
-- Tables are left in place; rename instead of drop if the business confirms:
-- EXEC sp_rename 'dbo.USER_cr1042_audit', 'USER_cr1042_audit_bak_20261218';
GO

/* ===================== E. HYPERCARE QUERIES (day 1-5 after go-live) ===================== */
SELECT CAST(checked_at AS DATE) AS day, check_name, outcome, COUNT(*) AS n
FROM dbo.USER_cr1042_audit
GROUP BY CAST(checked_at AS DATE), check_name, outcome
ORDER BY day DESC, n DESC;
