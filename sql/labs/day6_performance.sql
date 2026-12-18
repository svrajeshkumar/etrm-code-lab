/* =====================================================================
   DAY 6 LAB | "From 40 seconds to 0.4" - SQL Server tuning for ETRM
   Step 0 builds a ~1.1M-row copy of ab_tran so plans behave like a real book.
   Turn on: Query > Include Actual Execution Plan (Ctrl+M) in SSMS.
   ===================================================================== */
USE ETRM_LAB;
GO
SET STATISTICS IO, TIME ON;   -- read "logical reads" in the Messages tab: that is your score
GO

/* ---------- Step 0: volume (takes ~10-40 s) ---------- */
DROP TABLE IF EXISTS dbo.ab_tran_perf;
SELECT
  CAST(ab.tran_num + n.n * 10000000 AS INT)          AS tran_num,
  CAST(ab.deal_tracking_num + n.n * 1000000 AS INT)  AS deal_tracking_num,
  ab.version_number, ab.current_flag, ab.tran_status, ab.toolset, ab.ins_type,
  -- skew on purpose: 60% of copies go to the exchange clearing house
  CASE WHEN n.n % 10 < 6 THEN 2008 ELSE ab.external_lentity END AS external_lentity,
  ab.internal_portfolio,
  DATEADD(DAY, -(n.n % 700), ab.trade_date)          AS trade_date,
  DATEADD(DAY, -(n.n % 700), ab.maturity_date)       AS maturity_date,
  ab.position, ab.price,
  CAST(ab.reference + '-' + CAST(n.n AS VARCHAR(10)) AS VARCHAR(64)) AS reference
INTO dbo.ab_tran_perf
FROM dbo.ab_tran ab
CROSS JOIN (SELECT TOP 600 ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS n
            FROM sys.all_objects a CROSS JOIN sys.all_objects b) n;
ALTER TABLE dbo.ab_tran_perf ADD CONSTRAINT pk_ab_tran_perf PRIMARY KEY CLUSTERED (tran_num);
SELECT COUNT(*) AS rows_loaded FROM dbo.ab_tran_perf;
GO

/* ---------- Case 1: functions on columns kill index seeks ---------- */
CREATE INDEX ix_perf_trade_date ON dbo.ab_tran_perf (trade_date);
-- BAD: YEAR()/MONTH() on the column = scan every row
SELECT COUNT(*) FROM dbo.ab_tran_perf WHERE YEAR(trade_date) = 2026 AND MONTH(trade_date) = 12;
-- GOOD: half-open date range = seek
SELECT COUNT(*) FROM dbo.ab_tran_perf WHERE trade_date >= '2026-12-01' AND trade_date < '2027-01-01';
GO

/* ---------- Case 2: implicit conversion (VARCHAR column vs NVARCHAR value) ---------- */
CREATE INDEX ix_perf_reference ON dbo.ab_tran_perf (reference);
DECLARE @ref_n NVARCHAR(64) = N'GET-100777-15';
DECLARE @ref_v VARCHAR(64)  = 'GET-100777-15';
SELECT tran_num FROM dbo.ab_tran_perf WHERE reference = @ref_n;  -- look for CONVERT_IMPLICIT warning (!)
SELECT tran_num FROM dbo.ab_tran_perf WHERE reference = @ref_v;  -- clean seek
-- Same trap in Java: JDBC sends strings as NVARCHAR by default (sendStringParametersAsUnicode=true)
GO

/* ---------- Case 3: the CR-1042 exposure query, before and after ---------- */
-- BEFORE: no supporting index -> clustered index scan of ~1.1M rows
SELECT SUM(ABS(position * price)) FROM dbo.ab_tran_perf
WHERE external_lentity = 2003 AND current_flag = 1 AND tran_status = 3 AND maturity_date >= '2026-12-11';
GO
-- AFTER: key columns for the WHERE, INCLUDE the columns we SUM -> no key lookups
CREATE INDEX ix_perf_cpty_live ON dbo.ab_tran_perf (external_lentity, current_flag, tran_status, maturity_date)
  INCLUDE (position, price);
SELECT SUM(ABS(position * price)) FROM dbo.ab_tran_perf
WHERE external_lentity = 2003 AND current_flag = 1 AND tran_status = 3 AND maturity_date >= '2026-12-11';
GO

/* ---------- Case 4: parameter sniffing (skewed counterparties) ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_perf_cpty_deals @party INT
AS
SELECT tran_num, deal_tracking_num, position, price, reference
FROM dbo.ab_tran_perf WHERE external_lentity = @party AND current_flag = 1;
GO
EXEC sp_recompile 'dbo.usp_perf_cpty_deals';
EXEC dbo.usp_perf_cpty_deals @party = 2003;  -- small cpty compiles a seek+lookup plan...
EXEC dbo.usp_perf_cpty_deals @party = 2008;  -- ...reused for the HUGE clearing house = slow
-- Fixes, in order of preference: better index (covering) > OPTION (RECOMPILE) on the statement
-- > OPTIMIZE FOR UNKNOWN > Query Store plan forcing. Know the trade-offs for interviews.
GO

/* ---------- Case 5: OR across different columns -> UNION ALL ---------- */
CREATE INDEX ix_perf_maturity ON dbo.ab_tran_perf (maturity_date);
SELECT tran_num FROM dbo.ab_tran_perf WHERE trade_date = '2026-12-11' OR maturity_date = '2026-12-31';
SELECT tran_num FROM dbo.ab_tran_perf WHERE trade_date = '2026-12-11'
UNION                                                                 -- UNION removes the overlap
SELECT tran_num FROM dbo.ab_tran_perf WHERE maturity_date = '2026-12-31';
GO

/* ---------- Case 6: row-by-row (cursor / N+1) vs set-based ---------- */
-- The SQL twin of calling the Endur API once per deal inside a loop.
DECLARE @t TABLE (party INT PRIMARY KEY, expo DECIMAL(18,2));
DECLARE @p INT;
DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT DISTINCT external_lentity FROM dbo.ab_tran_perf;
OPEN c; FETCH NEXT FROM c INTO @p;
WHILE @@FETCH_STATUS = 0
BEGIN
  INSERT INTO @t SELECT @p, SUM(ABS(position * price)) FROM dbo.ab_tran_perf
                 WHERE external_lentity = @p AND current_flag = 1;
  FETCH NEXT FROM c INTO @p;
END
CLOSE c; DEALLOCATE c;
-- set-based: one pass
SELECT external_lentity, SUM(ABS(position * price)) FROM dbo.ab_tran_perf
WHERE current_flag = 1 GROUP BY external_lentity;
GO

/* ---------- Case 7: blocking & isolation - NOLOCK is not a tuning tool ---------- */
SELECT name, is_read_committed_snapshot_on, snapshot_isolation_state_desc
FROM sys.databases WHERE name = DB_NAME();
-- NOLOCK = READ UNCOMMITTED: can read rows twice / skip rows / see rolled-back data.
-- In a P&L or credit number that is a wrong number, not a slow number.
-- Ask your DBA/vendor about RCSI; never change isolation on a vendor DB without vendor support.

-- Who is blocking right now?
SELECT r.session_id, r.blocking_session_id, r.wait_type, r.wait_time, t.text
FROM sys.dm_exec_requests r CROSS APPLY sys.dm_exec_sql_text(r.sql_handle) t
WHERE r.blocking_session_id <> 0;
GO

/* ---------- Case 8: find your worst queries (Query Store) ---------- */
ALTER DATABASE CURRENT SET QUERY_STORE = ON;
GO
SELECT TOP 10 qt.query_sql_text,
       SUM(rs.count_executions) AS execs,
       CAST(SUM(rs.avg_duration * rs.count_executions) / 1000.0 AS DECIMAL(18,1)) AS total_ms,
       CAST(MAX(rs.avg_logical_io_reads) AS BIGINT) AS avg_reads
FROM sys.query_store_query_text qt
JOIN sys.query_store_query q ON q.query_text_id = qt.query_text_id
JOIN sys.query_store_plan p  ON p.query_id = q.query_id
JOIN sys.query_store_runtime_stats rs ON rs.plan_id = p.plan_id
GROUP BY qt.query_sql_text
ORDER BY total_ms DESC;
GO
SET STATISTICS IO, TIME OFF;
