/* =====================================================================
   DAY 2 LAB | "The tables every Endur developer must know"
   Each block = one concept from the video. Run block by block.
   ===================================================================== */
USE ETRM_LAB;
GO

/* ---------------------------------------------------------------
   2.1 GRAIN: one deal, many versions
   --------------------------------------------------------------- */
-- Pick a deal that was amended twice
SELECT TOP 1 deal_tracking_num, COUNT(*) AS versions
FROM ab_tran GROUP BY deal_tracking_num HAVING COUNT(*) = 3 ORDER BY deal_tracking_num;

-- Look at all its versions (change the number to the one returned above)
DECLARE @deal INT = (SELECT TOP 1 deal_tracking_num FROM ab_tran
                     GROUP BY deal_tracking_num HAVING COUNT(*) = 3 ORDER BY deal_tracking_num);
SELECT ab.tran_num, ab.deal_tracking_num, ab.version_number, ab.current_flag,
       ts.name AS status, ab.position, ab.price, ab.last_update
FROM ab_tran ab JOIN trans_status ts ON ts.trans_status_id = ab.tran_status
WHERE ab.deal_tracking_num = @deal
ORDER BY ab.version_number;
GO

/* ---------------------------------------------------------------
   2.2 THE #1 PRODUCTION BUG: forgetting current_flag
   --------------------------------------------------------------- */
SELECT 'WRONG (all versions)' AS query, SUM(ABS(position * price)) AS gross_notional
FROM ab_tran WHERE tran_status <> 5
UNION ALL
SELECT 'RIGHT (current only)', SUM(ABS(position * price))
FROM ab_tran WHERE current_flag = 1 AND tran_status <> 5;
GO

/* ---------------------------------------------------------------
   2.3 Latest version WITHOUT current_flag (window function)
   Useful on history/archive tables that have no flag.
   --------------------------------------------------------------- */
WITH v AS (
  SELECT ab.*, ROW_NUMBER() OVER (PARTITION BY deal_tracking_num ORDER BY version_number DESC) AS rn
  FROM ab_tran ab
)
SELECT COUNT(*) AS latest_versions FROM v WHERE rn = 1;
GO

/* ---------------------------------------------------------------
   2.4 AMENDMENT AUDIT: what changed between versions? (LAG)
   Business ask: "show me every price/volume change after booking"
   --------------------------------------------------------------- */
WITH h AS (
  SELECT deal_tracking_num, version_number, tran_num, position, price, last_update,
         LAG(position) OVER (PARTITION BY deal_tracking_num ORDER BY version_number) AS prev_position,
         LAG(price)    OVER (PARTITION BY deal_tracking_num ORDER BY version_number) AS prev_price
  FROM ab_tran
)
SELECT deal_tracking_num, version_number, last_update,
       prev_position, position,
       prev_price, price,
       CASE WHEN prev_position <> position THEN 'VOLUME ' ELSE '' END +
       CASE WHEN prev_price    <> price    THEN 'PRICE'   ELSE '' END AS what_changed
FROM h
WHERE version_number > 1
ORDER BY deal_tracking_num, version_number;
GO

/* ---------------------------------------------------------------
   2.5 TRAN INFO: rows -> columns (two ways)
   --------------------------------------------------------------- */
-- (a) conditional aggregation: works everywhere, easy to extend
SELECT ab.deal_tracking_num,
       MAX(CASE WHEN tit.type_name = 'Broker'         THEN ati.value END) AS broker,
       MAX(CASE WHEN tit.type_name = 'Confirm Method' THEN ati.value END) AS confirm_method,
       MAX(CASE WHEN tit.type_name = 'Strategy'       THEN ati.value END) AS strategy
FROM ab_tran ab
LEFT JOIN ab_tran_info   ati ON ati.tran_num = ab.tran_num
LEFT JOIN tran_info_types tit ON tit.type_id = ati.type_id
WHERE ab.current_flag = 1
GROUP BY ab.deal_tracking_num;

-- (b) PIVOT: shorter, but column list is fixed
SELECT deal_tracking_num, [Broker], [Confirm Method], [Strategy]
FROM (
  SELECT ab.deal_tracking_num, tit.type_name, ati.value
  FROM ab_tran ab
  JOIN ab_tran_info ati    ON ati.tran_num = ab.tran_num
  JOIN tran_info_types tit ON tit.type_id  = ati.type_id
  WHERE ab.current_flag = 1
) src
PIVOT (MAX(value) FOR type_name IN ([Broker], [Confirm Method], [Strategy])) pv;
GO

/* ---------------------------------------------------------------
   2.6 PARTY: BU vs LE, internal vs external
   --------------------------------------------------------------- */
SELECT le.short_name AS legal_entity, bu.short_name AS business_unit,
       CASE le.int_ext WHEN 0 THEN 'Internal' ELSE 'External' END AS side
FROM party_relationship pr
JOIN party le ON le.party_id = pr.legal_entity_id
JOIN party bu ON bu.party_id = pr.business_unit_id
ORDER BY side, legal_entity;
GO

/* ---------------------------------------------------------------
   2.7 POSITION REPORT: portfolio x delivery month (the classic)
   --------------------------------------------------------------- */
SELECT p.name AS portfolio, FORMAT(e.event_date, 'yyyy-MM') AS delivery_month,
       ab.unit_name, SUM(e.para_position) AS net_position
FROM ab_tran ab
JOIN ab_tran_event e ON e.tran_num = ab.tran_num
JOIN portfolio p     ON p.id_number = ab.internal_portfolio
JOIN trans_status ts ON ts.trans_status_id = ab.tran_status
WHERE ab.current_flag = 1 AND ts.name IN ('Validated', 'New')
GROUP BY p.name, FORMAT(e.event_date, 'yyyy-MM'), ab.unit_name
ORDER BY portfolio, delivery_month;
GO

/* ---------------------------------------------------------------
   2.8 PRICES: "the latest price on or before a date" (OUTER APPLY)
   + why you must pick the CURRENT index version
   --------------------------------------------------------------- */
SELECT index_id, index_version_id, index_name, db_status FROM idx_def ORDER BY index_id, index_version_id;

DECLARE @asof DATE = '2026-12-11';
SELECT d.index_name, m.start_date, px.reset_date, px.price
FROM idx_def d
CROSS APPLY (SELECT DISTINCT start_date FROM idx_historical_prices h WHERE h.index_id = d.index_id) m
OUTER APPLY (
  SELECT TOP 1 h.reset_date, h.price
  FROM idx_historical_prices h
  WHERE h.index_id = d.index_id AND h.start_date = m.start_date AND h.reset_date <= @asof
  ORDER BY h.reset_date DESC
) px
WHERE d.db_status = 1
ORDER BY d.index_name, m.start_date;
GO

/* ---------------------------------------------------------------
   2.9 MTM-STYLE CHECK: deal price vs today's curve (simplified!)
   Real MTM comes from the valuation engine (simulation results),
   never from SQL. This is a sanity check a developer/tester runs.
   --------------------------------------------------------------- */
DECLARE @asof2 DATE = '2026-12-11';
SELECT ab.deal_tracking_num, d.index_name, e.event_date, e.para_position, ab.price AS deal_price,
       px.price AS curve_price,
       CAST(e.para_position * (px.price - ab.price) AS DECIMAL(18,2)) AS approx_mtm,
       CASE WHEN px.price IS NULL THEN 'MISSING CURVE POINT' END AS data_issue
FROM ab_tran ab
JOIN ab_tran_event e ON e.tran_num = ab.tran_num
JOIN idx_def d       ON d.index_id = ab.proj_index AND d.db_status = 1
OUTER APPLY (
  SELECT TOP 1 h.price FROM idx_historical_prices h
  WHERE h.index_id = ab.proj_index
    AND h.start_date = DATEFROMPARTS(YEAR(e.event_date), MONTH(e.event_date), 1)
    AND h.reset_date <= @asof2
  ORDER BY h.reset_date DESC
) px
WHERE ab.current_flag = 1 AND ab.tran_status = (SELECT trans_status_id FROM trans_status WHERE name = 'Validated')
  AND e.event_date > @asof2
ORDER BY data_issue DESC, ab.deal_tracking_num;
GO

/* ---------------------------------------------------------------
   2.10 CONFIRMATIONS: deal -> document -> status
   --------------------------------------------------------------- */
SELECT ab.deal_tracking_num, ab.trade_date, ext.short_name AS counterparty,
       ISNULL(ds.doc_status_desc, 'NO CONFIRM GENERATED') AS confirm_status
FROM ab_tran ab
JOIN toolsets t  ON t.id_number = ab.toolset AND t.is_exchange_traded = 0
JOIN party ext   ON ext.party_id = ab.external_lentity
LEFT JOIN stldoc_details sd ON sd.deal_tracking_num = ab.deal_tracking_num
LEFT JOIN stldoc_header  sh ON sh.document_num = sd.document_num
                           AND sh.doc_type = (SELECT doc_type FROM stldoc_document_type WHERE doc_type_desc = 'Confirm')
LEFT JOIN stldoc_document_status ds ON ds.doc_status = sh.doc_status
WHERE ab.current_flag = 1
  AND ab.tran_status = (SELECT trans_status_id FROM trans_status WHERE name = 'Validated')
ORDER BY confirm_status, ab.trade_date;
GO

/* ---------------------------------------------------------------
   2.11 THE query_result PATTERN (what JVS Query.tableQueryInsert does)
   --------------------------------------------------------------- */
DECLARE @qid INT = 42;   -- the API hands you this id
DELETE FROM query_result WHERE unique_id = @qid;
INSERT INTO query_result (unique_id, query_result)
SELECT TOP 50 @qid, deal_tracking_num FROM ab_tran WHERE current_flag = 1 ORDER BY deal_tracking_num;

SELECT ab.deal_tracking_num, ab.position, ab.price
FROM query_result qr
JOIN ab_tran ab ON ab.deal_tracking_num = qr.query_result AND ab.current_flag = 1
WHERE qr.unique_id = @qid;

DELETE FROM query_result WHERE unique_id = @qid;   -- ALWAYS clean up (Query.clear)
GO
