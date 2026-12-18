/* =====================================================================
   DAY 1 LAB | "Read the trade book like a developer"
   Business date for the whole series: 2026-12-11
   Run in SSMS or VS Code (mssql extension) against ETRM_LAB.
   ===================================================================== */
USE ETRM_LAB;
GO
DECLARE @biz_date DATE = '2026-12-11';

/* 1. How big is the book? Notice: rows in ab_tran != number of deals */
SELECT COUNT(*)                          AS tran_rows,
       COUNT(DISTINCT deal_tracking_num) AS deals,
       SUM(CASE WHEN current_flag = 1 THEN 1 ELSE 0 END) AS current_versions
FROM ab_tran;

/* 2. Today's deals - by NAME, never by hard-coded ID */
SELECT ab.deal_tracking_num, ab.tran_num, ts.name AS status, i.name AS instrument,
       bs.name AS buy_sell, ab.position, ab.price, ab.unit_name,
       ext.short_name AS counterparty, p.name AS portfolio, per.name AS trader
FROM ab_tran ab
JOIN trans_status ts ON ts.trans_status_id = ab.tran_status
JOIN instruments  i  ON i.id_number        = ab.ins_type
JOIN buy_sell     bs ON bs.id_number       = ab.buy_sell
JOIN party        ext ON ext.party_id      = ab.external_lentity
JOIN portfolio    p  ON p.id_number        = ab.internal_portfolio
JOIN personnel    per ON per.id_number     = ab.personnel_id
WHERE ab.current_flag = 1
  AND ab.trade_date   = @biz_date
ORDER BY ab.deal_tracking_num;

/* 3. Status picture of the live book (what a support analyst checks first) */
SELECT ts.name AS status, COUNT(*) AS deals
FROM ab_tran ab JOIN trans_status ts ON ts.trans_status_id = ab.tran_status
WHERE ab.current_flag = 1
GROUP BY ts.name
ORDER BY deals DESC;

/* 4. Who is stuck? Deals not Validated, traded before today */
SELECT ab.deal_tracking_num, ts.name AS status, ab.trade_date, per.name AS trader,
       DATEDIFF(DAY, ab.trade_date, @biz_date) AS days_waiting
FROM ab_tran ab
JOIN trans_status ts ON ts.trans_status_id = ab.tran_status
JOIN personnel per   ON per.id_number = ab.personnel_id
WHERE ab.current_flag = 1
  AND ts.name IN ('Pending', 'New', 'Proposed')
  AND ab.trade_date < @biz_date
ORDER BY days_waiting DESC;

/* 5. CR-1042 preview: OTC deals with NO broker recorded */
SELECT ab.deal_tracking_num, t.name AS toolset, i.name AS instrument, ext.short_name AS counterparty
FROM ab_tran ab
JOIN toolsets t    ON t.id_number = ab.toolset
JOIN instruments i ON i.id_number = ab.ins_type
JOIN party ext     ON ext.party_id = ab.external_lentity
LEFT JOIN ab_tran_info bi
       ON bi.tran_num = ab.tran_num
      AND bi.type_id  = (SELECT type_id FROM tran_info_types WHERE type_name = 'Broker')
WHERE ab.current_flag = 1
  AND t.is_exchange_traded = 0
  AND bi.value IS NULL
ORDER BY ab.deal_tracking_num;
