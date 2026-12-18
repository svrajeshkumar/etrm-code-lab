/* =====================================================================
   DAY 5 | CR-1042 database objects
   Built live in the video, in this order:
     1. v_cr1042_cpty_exposure      - exposure per external legal entity
     2. usp_cr1042_party_exposure   - the number the Ops Service plugin asks for
     3. usp_cr1042_daily_exceptions - the 7 AM exception report
   Exposure definition (agreed in the FRD, section 4.2):
     live (current_flag=1) Validated deals, maturity >= as-of date,
     gross notional = |position x price|, in USD.
   ===================================================================== */
USE ETRM_LAB;
GO

CREATE OR ALTER VIEW dbo.v_cr1042_cpty_exposure
AS
SELECT ab.external_lentity                         AS party_id,
       COUNT(*)                                    AS live_deals,
       CAST(SUM(ABS(ab.position * ab.price)) AS DECIMAL(18,2)) AS exposure_usd
FROM dbo.ab_tran ab
JOIN dbo.trans_status ts ON ts.trans_status_id = ab.tran_status AND ts.name = 'Validated'
JOIN dbo.toolsets t      ON t.id_number = ab.toolset AND t.is_exchange_traded = 0
WHERE ab.current_flag = 1
  AND ab.maturity_date >= CAST(SYSDATETIME() AS DATE)   -- views cannot take parameters:
GROUP BY ab.external_lentity;                           -- for a fixed as-of date use the proc below
GO

/* The plugin calls this ONE proc per deal: one round trip, set-based,
   and it EXCLUDES the deal being validated so amendments are not double counted. */
CREATE OR ALTER PROCEDURE dbo.usp_cr1042_party_exposure
  @party_id     INT,
  @asof         DATE,
  @exclude_deal INT = 0
AS
BEGIN
  SET NOCOUNT ON;
  SELECT
    @party_id AS party_id,
    CAST(ISNULL(SUM(ABS(ab.position * ab.price)), 0) AS DECIMAL(18,2)) AS exposure_usd,
    lim.limit_usd,
    lim.warn_pct,
    lim.valid_to
  FROM (SELECT 1 AS one) d
  LEFT JOIN dbo.ab_tran ab
         ON ab.external_lentity = @party_id
        AND ab.current_flag = 1
        AND ab.maturity_date >= @asof
        AND ab.deal_tracking_num <> @exclude_deal
        AND ab.tran_status = (SELECT trans_status_id FROM dbo.trans_status WHERE name = 'Validated')
        AND ab.toolset IN (SELECT id_number FROM dbo.toolsets WHERE is_exchange_traded = 0)
  OUTER APPLY (
     SELECT TOP 1 l.limit_usd, l.warn_pct, l.valid_to
     FROM dbo.USER_cr1042_credit_limit l
     WHERE l.party_id = @party_id AND @asof BETWEEN l.valid_from AND l.valid_to
     ORDER BY l.valid_from DESC
  ) lim
  GROUP BY lim.limit_usd, lim.warn_pct, lim.valid_to;
END
GO

-- Try it: a tight counterparty, an expired one, and one with no limit
EXEC dbo.usp_cr1042_party_exposure @party_id = 2003, @asof = '2026-12-11';  -- KRISHNA RIVER (tight)
EXEC dbo.usp_cr1042_party_exposure @party_id = 2005, @asof = '2026-12-11';  -- SUNCOAST (expired -> limit NULL)
EXEC dbo.usp_cr1042_party_exposure @party_id = 2007, @asof = '2026-12-11';  -- PRAIRIE WIND (no limit row)
GO

/* ---------------- the 7 AM exception report ---------------- */
CREATE OR ALTER PROCEDURE dbo.usp_cr1042_daily_exceptions
  @asof DATE
AS
BEGIN
  SET NOCOUNT ON;
  DECLARE @validated INT = (SELECT trans_status_id FROM dbo.trans_status WHERE name = 'Validated');
  DECLARE @broker    INT = (SELECT type_id FROM dbo.tran_info_types WHERE type_name = 'Broker');

  -- live OTC exposure per counterparty, computed once
  ;WITH expo AS (
    SELECT ab.external_lentity AS party_id, SUM(ABS(ab.position * ab.price)) AS exposure_usd, COUNT(*) AS deals
    FROM dbo.ab_tran ab
    JOIN dbo.toolsets t ON t.id_number = ab.toolset AND t.is_exchange_traded = 0
    WHERE ab.current_flag = 1 AND ab.tran_status = @validated AND ab.maturity_date >= @asof
    GROUP BY ab.external_lentity
  ), lim AS (
    SELECT party_id, limit_usd, warn_pct
    FROM dbo.USER_cr1042_credit_limit WHERE @asof BETWEEN valid_from AND valid_to
  )
  SELECT 'CREDIT' AS section,
         CASE WHEN l.party_id IS NULL THEN 'NO ACTIVE LIMIT'
              WHEN e.exposure_usd > l.limit_usd THEN 'OVER LIMIT'
              ELSE 'ABOVE WARNING' END AS exception_type,
         p.short_name AS counterparty, NULL AS deal_tracking_num,
         CAST(e.exposure_usd AS DECIMAL(18,2)) AS exposure_usd, l.limit_usd,
         CAST(100.0 * e.exposure_usd / NULLIF(l.limit_usd, 0) AS DECIMAL(9,1)) AS utilisation_pct
  FROM expo e
  JOIN dbo.party p ON p.party_id = e.party_id
  LEFT JOIN lim l  ON l.party_id = e.party_id
  WHERE l.party_id IS NULL OR e.exposure_usd >= l.limit_usd * l.warn_pct / 100.0

  UNION ALL

  SELECT 'DATA', 'BROKER MISSING', p.short_name, ab.deal_tracking_num,
         CAST(ABS(ab.position * ab.price) AS DECIMAL(18,2)), NULL, NULL
  FROM dbo.ab_tran ab
  JOIN dbo.toolsets t ON t.id_number = ab.toolset AND t.is_exchange_traded = 0
  JOIN dbo.party p    ON p.party_id = ab.external_lentity
  LEFT JOIN dbo.ab_tran_info bi ON bi.tran_num = ab.tran_num AND bi.type_id = @broker
  WHERE ab.current_flag = 1 AND ab.tran_status = @validated AND ab.trade_date >= DATEADD(DAY, -7, @asof)
    AND bi.tran_num IS NULL

  UNION ALL

  SELECT 'BLOCKED', a.check_name, p.short_name, a.deal_tracking_num, a.exposure_usd, a.limit_usd, NULL
  FROM dbo.USER_cr1042_audit a
  JOIN dbo.ab_tran ab ON ab.tran_num = a.tran_num
  JOIN dbo.party p    ON p.party_id = ab.external_lentity
  WHERE a.outcome = 'BLOCK' AND a.checked_at >= DATEADD(DAY, -1, CAST(@asof AS DATETIME2))

  ORDER BY section, exception_type, counterparty;
END
GO
EXEC dbo.usp_cr1042_daily_exceptions @asof = '2026-12-11';
GO

/* Tester's helper: simulate what the plugin would write */
INSERT INTO dbo.USER_cr1042_audit (deal_tracking_num, tran_num, target_status, check_name, outcome,
                                   exposure_usd, limit_usd, message, checked_by)
SELECT TOP 1 ab.deal_tracking_num, ab.tran_num, 'Validated', 'CREDIT_LIMIT', 'BLOCK',
       34462438, 34000000, N'TEST ROW - exposure would exceed limit', 'tester'
FROM dbo.ab_tran ab WHERE ab.external_lentity = 2003 AND ab.current_flag = 1;
SELECT TOP 10 * FROM dbo.USER_cr1042_audit ORDER BY checked_at DESC;
