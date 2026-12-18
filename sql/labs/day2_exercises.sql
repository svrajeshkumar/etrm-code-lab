/* =====================================================================
   DAY 2 HOMEWORK | 8 exercises, interview-grade. Solutions at the bottom
   (scroll only after you try!). Push your answers to your fork:
   sql/labs/my_answers/day2.sql
   ===================================================================== */
USE ETRM_LAB;
GO
/*
E1  Count deals (not versions) per trader per status. Live versions only.
E2  List every deal amended more than once, with first and last price
    and the % change.
E3  For each external legal entity: number of live Validated deals and
    gross notional (|position x price|), highest first.
E4  Find OTC deals whose Broker info is present on the OLD version
    but missing on the CURRENT version (a classic amendment bug).
E5  Net position per portfolio for delivery month 2027-01 only.
E6  Deals Validated before 2026-12-07 that still have NO confirm,
    or whose confirm is not 'Fully Matched'. Show days outstanding.
E7  The curve as of 2026-12-04 vs 2026-12-11 for NG_HH_NYMEX:
    month, old price, new price, change. (Hint: two OUTER APPLYs)
E8  Write a query that returns the SAME rows as E3 but runs as a
    stored procedure dbo.usp_cpty_exposure @asof DATE.
*/
GO

--------------------------------------------------------------------
-- SOLUTIONS
--------------------------------------------------------------------
-- E1
SELECT per.name AS trader, ts.name AS status, COUNT(*) AS deals
FROM ab_tran ab
JOIN personnel per ON per.id_number = ab.personnel_id
JOIN trans_status ts ON ts.trans_status_id = ab.tran_status
WHERE ab.current_flag = 1
GROUP BY per.name, ts.name ORDER BY trader, deals DESC;

-- E2
WITH h AS (
  SELECT deal_tracking_num,
         FIRST_VALUE(price) OVER (PARTITION BY deal_tracking_num ORDER BY version_number
                                  ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING) AS first_price,
         LAST_VALUE(price)  OVER (PARTITION BY deal_tracking_num ORDER BY version_number
                                  ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING) AS last_price,
         COUNT(*) OVER (PARTITION BY deal_tracking_num) AS versions
  FROM ab_tran)
SELECT DISTINCT deal_tracking_num, versions, first_price, last_price,
       CAST(100.0 * (last_price - first_price) / NULLIF(first_price, 0) AS DECIMAL(9,2)) AS pct_change
FROM h WHERE versions > 2 ORDER BY deal_tracking_num;

-- E3
SELECT ext.short_name AS counterparty, COUNT(*) AS deals,
       CAST(SUM(ABS(ab.position * ab.price)) AS DECIMAL(18,2)) AS gross_notional
FROM ab_tran ab
JOIN party ext ON ext.party_id = ab.external_lentity
WHERE ab.current_flag = 1
  AND ab.tran_status = (SELECT trans_status_id FROM trans_status WHERE name = 'Validated')
GROUP BY ext.short_name ORDER BY gross_notional DESC;

-- E4
DECLARE @broker INT = (SELECT type_id FROM tran_info_types WHERE type_name = 'Broker');
SELECT cur.deal_tracking_num
FROM ab_tran cur
JOIN ab_tran old ON old.deal_tracking_num = cur.deal_tracking_num AND old.current_flag = 0
JOIN ab_tran_info oi ON oi.tran_num = old.tran_num AND oi.type_id = @broker
LEFT JOIN ab_tran_info ci ON ci.tran_num = cur.tran_num AND ci.type_id = @broker
WHERE cur.current_flag = 1 AND ci.tran_num IS NULL
GROUP BY cur.deal_tracking_num;

-- E5
SELECT p.name AS portfolio, ab.unit_name, SUM(e.para_position) AS net_position
FROM ab_tran ab
JOIN ab_tran_event e ON e.tran_num = ab.tran_num
JOIN portfolio p ON p.id_number = ab.internal_portfolio
WHERE ab.current_flag = 1 AND ab.tran_status <> 5
  AND e.event_date >= '2027-01-01' AND e.event_date < '2027-02-01'   -- SARGable range, not FORMAT()
GROUP BY p.name, ab.unit_name;

-- E6
SELECT ab.deal_tracking_num, ab.trade_date,
       ISNULL(ds.doc_status_desc, 'NO CONFIRM') AS confirm_status,
       DATEDIFF(DAY, ab.trade_date, '2026-12-11') AS days_outstanding
FROM ab_tran ab
JOIN toolsets t ON t.id_number = ab.toolset AND t.is_exchange_traded = 0
LEFT JOIN stldoc_details sd ON sd.deal_tracking_num = ab.deal_tracking_num
LEFT JOIN stldoc_header sh  ON sh.document_num = sd.document_num AND sh.doc_type = 1
LEFT JOIN stldoc_document_status ds ON ds.doc_status = sh.doc_status
WHERE ab.current_flag = 1 AND ab.tran_status = 3 AND ab.trade_date < '2026-12-07'
  AND ISNULL(ds.doc_status_desc, 'NO CONFIRM') <> 'Fully Matched'
ORDER BY days_outstanding DESC;

-- E7
DECLARE @id INT = (SELECT index_id FROM idx_def WHERE index_name = 'NG_HH_NYMEX' AND db_status = 1);
SELECT m.start_date, a.price AS px_2026_12_04, b.price AS px_2026_12_11, b.price - a.price AS change
FROM (SELECT DISTINCT start_date FROM idx_historical_prices WHERE index_id = @id) m
OUTER APPLY (SELECT TOP 1 price FROM idx_historical_prices WHERE index_id = @id AND start_date = m.start_date
             AND reset_date <= '2026-12-04' ORDER BY reset_date DESC) a
OUTER APPLY (SELECT TOP 1 price FROM idx_historical_prices WHERE index_id = @id AND start_date = m.start_date
             AND reset_date <= '2026-12-11' ORDER BY reset_date DESC) b
ORDER BY m.start_date;
GO

-- E8
CREATE OR ALTER PROCEDURE dbo.usp_cpty_exposure @asof DATE
AS
BEGIN
  SET NOCOUNT ON;
  SELECT ext.short_name AS counterparty, COUNT(*) AS deals,
         CAST(SUM(ABS(ab.position * ab.price)) AS DECIMAL(18,2)) AS gross_notional
  FROM ab_tran ab
  JOIN party ext ON ext.party_id = ab.external_lentity
  WHERE ab.current_flag = 1
    AND ab.tran_status = (SELECT trans_status_id FROM trans_status WHERE name = 'Validated')
    AND ab.maturity_date >= @asof
  GROUP BY ext.short_name
  ORDER BY gross_notional DESC;
END
GO
EXEC dbo.usp_cpty_exposure @asof = '2026-12-11';
