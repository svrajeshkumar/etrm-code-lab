/* =====================================================================
   ETRM CODE LAB | 04_user_tables_cr1042.sql
   CR-1042 user tables. Written the way production DDL should be written:
   - idempotent (re-runnable, never DROPs data)
   - every object has an owner + CR reference in an extended property
   In real Endur, user tables are normally created through the
   User Table tooling / migration package, not raw DDL. The lab uses DDL
   so everyone can follow along on plain SQL Server.
   ===================================================================== */
USE ETRM_LAB;
GO

IF OBJECT_ID('dbo.USER_cr1042_credit_limit') IS NULL
BEGIN
  CREATE TABLE dbo.USER_cr1042_credit_limit (
    party_id     INT           NOT NULL,          -- external LEGAL ENTITY
    limit_usd    DECIMAL(18,2) NOT NULL,
    warn_pct     DECIMAL(5,2)  NOT NULL DEFAULT 90.00,
    valid_from   DATE          NOT NULL,
    valid_to     DATE          NOT NULL,
    approved_by  VARCHAR(32)   NOT NULL,
    last_update  DATETIME2(0)  NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT pk_USER_cr1042_credit_limit PRIMARY KEY (party_id, valid_from),
    CONSTRAINT ck_cr1042_dates CHECK (valid_to >= valid_from),
    CONSTRAINT ck_cr1042_limit CHECK (limit_usd >= 0)
  );
  EXEC sp_addextendedproperty 'Owner', 'ETRM Dev - CR-1042', 'SCHEMA', 'dbo', 'TABLE', 'USER_cr1042_credit_limit';
END
GO

IF OBJECT_ID('dbo.USER_cr1042_audit') IS NULL
BEGIN
  -- No IDENTITY column on purpose: ETRM user-table tooling usually does not
  -- support one, so the plugin writes plain rows and the time stamp orders them.
  CREATE TABLE dbo.USER_cr1042_audit (
    deal_tracking_num INT           NOT NULL,
    tran_num          INT           NOT NULL,
    target_status     VARCHAR(32)   NOT NULL,
    check_name        VARCHAR(32)   NOT NULL,   -- BROKER_REQUIRED / CREDIT_LIMIT / NO_LIMIT
    outcome           VARCHAR(8)    NOT NULL,   -- PASS / WARN / BLOCK
    exposure_usd      DECIMAL(18,2) NULL,
    limit_usd         DECIMAL(18,2) NULL,
    message           NVARCHAR(400) NOT NULL,
    checked_by        VARCHAR(32)   NOT NULL,
    checked_at        DATETIME2(0)  NOT NULL DEFAULT SYSDATETIME()
  );
  CREATE CLUSTERED INDEX cx_cr1042_audit ON dbo.USER_cr1042_audit (checked_at, deal_tracking_num);
  EXEC sp_addextendedproperty 'Owner', 'ETRM Dev - CR-1042', 'SCHEMA', 'dbo', 'TABLE', 'USER_cr1042_audit';
END
GO

/* Config, not code: which toolsets are out of scope, which statuses trigger the check.
   Changing scope = a data change with an approval, not a code release. */
IF OBJECT_ID('dbo.USER_cr1042_config') IS NULL
BEGIN
  CREATE TABLE dbo.USER_cr1042_config (
    config_key   VARCHAR(48)  NOT NULL PRIMARY KEY,
    config_value VARCHAR(400) NOT NULL,
    description  VARCHAR(200) NULL
  );
END
GO
MERGE dbo.USER_cr1042_config AS t
USING (VALUES
  ('EXCLUDED_TOOLSETS', 'ComFut', 'Exchange-cleared toolsets: no bilateral credit, no broker check'),
  ('TRIGGER_STATUSES',  'Validated', 'Target statuses that run CR-1042 checks'),
  ('ENABLED',           'Y', 'Kill switch: N = plugin logs only and never blocks'),
  ('REPORT_DIR',        'C:\etrm\reports\cr1042', 'Where the 7 AM CSV is written')
) AS s (config_key, config_value, description)
ON t.config_key = s.config_key
WHEN NOT MATCHED THEN INSERT VALUES (s.config_key, s.config_value, s.description);
GO

/* ---- reference data: MERGE = re-runnable, the deployment-safe pattern ---- */
MERGE dbo.USER_cr1042_credit_limit AS t
USING (VALUES
  (2001, 40000000.00, 90.00, '2026-01-01', '2027-12-31', 'mo_anita'),  -- NORTHWIND GAS LP      (~74% used: PASS)
  (2002, 30000000.00, 90.00, '2026-01-01', '2027-12-31', 'mo_anita'),  -- BLUEPEAK POWER INC    (~93% used: WARN)
  (2003, 34000000.00, 85.00, '2026-01-01', '2027-12-31', 'mo_anita'),  -- KRISHNA RIVER TRADING (~98% used: next big deal BLOCKS)
  (2004, 50000000.00, 90.00, '2026-01-01', '2027-12-31', 'mo_anita'),  -- ATLAS MIDSTREAM CO
  (2005, 40000000.00, 90.00, '2026-01-01', '2026-11-30', 'mo_anita'),  -- SUNCOAST: EXPIRED limit (test case!)
  (2006, 45000000.00, 90.00, '2026-01-01', '2027-12-31', 'mo_anita')   -- IRONGATE CAPITAL
  -- 2007 PRAIRIE WIND RENEWABLES: deliberately NO limit row (test case!)
  -- 2008 EXCH CLEARING HOUSE: exchange-cleared, out of scope of CR-1042
) AS s (party_id, limit_usd, warn_pct, valid_from, valid_to, approved_by)
ON t.party_id = s.party_id AND t.valid_from = s.valid_from
WHEN MATCHED THEN UPDATE SET limit_usd = s.limit_usd, warn_pct = s.warn_pct,
     valid_to = s.valid_to, approved_by = s.approved_by, last_update = SYSDATETIME()
WHEN NOT MATCHED THEN INSERT (party_id, limit_usd, warn_pct, valid_from, valid_to, approved_by)
     VALUES (s.party_id, s.limit_usd, s.warn_pct, s.valid_from, s.valid_to, s.approved_by);
GO
PRINT 'CR-1042 user tables ready.';
