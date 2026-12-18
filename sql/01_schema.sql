/* =====================================================================
   ETRM CODE LAB  |  01_schema.sql
   An EDUCATIONAL schema modelled on table names that Endur developers
   meet every day (ab_tran, ab_tran_info, party, portfolio, idx_*, stldoc_*).

   IMPORTANT
   - This is NOT the vendor schema. Real Endur tables have many more
     columns, and IDs/enums differ per installation and version.
   - Lesson #1 of the series: never hard-code IDs. Join to the name table.
   - Target: SQL Server 2019+ (tested syntax for 2022). Idempotent: safe to re-run.
   ===================================================================== */

IF DB_ID('ETRM_LAB') IS NULL CREATE DATABASE ETRM_LAB;
GO
USE ETRM_LAB;
GO

/* ---------- drop in dependency order (lab only!) ---------- */
DROP TABLE IF EXISTS USER_cr1042_audit, USER_cr1042_credit_limit, USER_cr1042_config,
  query_result, stldoc_details, stldoc_header, stldoc_document_status, stldoc_document_type,
  ab_tran_event_settle, ab_tran_event, event_type, ab_tran_info, tran_info_types,
  ab_tran, idx_historical_prices, idx_def, party_relationship, party,
  portfolio, personnel, currency, instruments, toolsets, trans_status, buy_sell;
GO

/* ---------- reference / static data ---------- */
CREATE TABLE trans_status (
  trans_status_id  INT          NOT NULL PRIMARY KEY,
  name             VARCHAR(32)  NOT NULL UNIQUE
);
CREATE TABLE buy_sell (
  id_number INT NOT NULL PRIMARY KEY,
  name      VARCHAR(8) NOT NULL
);
CREATE TABLE toolsets (
  id_number INT NOT NULL PRIMARY KEY,
  name      VARCHAR(32) NOT NULL UNIQUE,
  is_exchange_traded BIT NOT NULL DEFAULT 0
);
CREATE TABLE instruments (
  id_number INT NOT NULL PRIMARY KEY,
  name      VARCHAR(48) NOT NULL UNIQUE,
  toolset   INT NOT NULL REFERENCES toolsets(id_number)
);
CREATE TABLE currency (
  id_number INT NOT NULL PRIMARY KEY,
  name      CHAR(3) NOT NULL UNIQUE
);
CREATE TABLE personnel (
  id_number  INT NOT NULL PRIMARY KEY,
  name       VARCHAR(32) NOT NULL UNIQUE,   -- login name
  first_name VARCHAR(32), last_name VARCHAR(32),
  role_desc  VARCHAR(32),
  status     INT NOT NULL DEFAULT 1           -- 1 active, 0 inactive
);
CREATE TABLE portfolio (
  id_number   INT NOT NULL PRIMARY KEY,
  name        VARCHAR(48) NOT NULL UNIQUE,
  description VARCHAR(128)
);
/* party: legal entities (party_class=0) and business units (party_class=1),
   internal (int_ext=0) or external (int_ext=1) -- the classic Endur split */
CREATE TABLE party (
  party_id     INT NOT NULL PRIMARY KEY,
  short_name   VARCHAR(48) NOT NULL UNIQUE,
  long_name    VARCHAR(128),
  party_class  INT NOT NULL,   -- 0 = Legal Entity, 1 = Business Unit
  int_ext      INT NOT NULL,   -- 0 = Internal,     1 = External
  party_status INT NOT NULL DEFAULT 1
);
CREATE TABLE party_relationship (      -- which BU belongs to which LE
  legal_entity_id  INT NOT NULL REFERENCES party(party_id),
  business_unit_id INT NOT NULL REFERENCES party(party_id),
  PRIMARY KEY (legal_entity_id, business_unit_id)
);

/* ---------- market data ---------- */
CREATE TABLE idx_def (
  index_id         INT NOT NULL,
  index_version_id INT NOT NULL,
  index_name       VARCHAR(48) NOT NULL,
  db_status        INT NOT NULL,          -- 1 = validated/current version
  currency         INT NOT NULL REFERENCES currency(id_number),
  unit_name        VARCHAR(16) NOT NULL,
  PRIMARY KEY (index_id, index_version_id)
);
CREATE TABLE idx_historical_prices (
  index_id    INT  NOT NULL,
  reset_date  DATE NOT NULL,   -- the business date the price was published for
  start_date  DATE NOT NULL,   -- delivery period start
  end_date    DATE NOT NULL,
  ref_source  VARCHAR(16) NOT NULL,
  price       DECIMAL(18,6) NOT NULL,
  PRIMARY KEY (index_id, reset_date, start_date, ref_source)
);

/* ---------- the deal ---------- */
/* GRAIN: one row per TRANSACTION VERSION.
   deal_tracking_num = business deal id (stays the same across amendments)
   tran_num          = technical version id (new one on every amendment)
   ins_num           = instrument (holding) id
   current_flag = 1  = the live version                                  */
CREATE TABLE ab_tran (
  tran_num          INT NOT NULL PRIMARY KEY,
  deal_tracking_num INT NOT NULL,
  tran_group        INT NOT NULL,
  version_number    INT NOT NULL,
  current_flag      TINYINT NOT NULL,
  tran_status       INT NOT NULL REFERENCES trans_status(trans_status_id),
  tran_type         INT NOT NULL DEFAULT 0,     -- 0 trading, 1 template (lab simplification)
  toolset           INT NOT NULL REFERENCES toolsets(id_number),
  ins_type          INT NOT NULL REFERENCES instruments(id_number),
  ins_num           INT NOT NULL,
  buy_sell          INT NOT NULL REFERENCES buy_sell(id_number),
  internal_bunit    INT NOT NULL REFERENCES party(party_id),
  internal_lentity  INT NOT NULL REFERENCES party(party_id),
  external_bunit    INT NOT NULL REFERENCES party(party_id),
  external_lentity  INT NOT NULL REFERENCES party(party_id),
  internal_portfolio INT NOT NULL REFERENCES portfolio(id_number),
  trade_date        DATE NOT NULL,
  input_date        DATETIME2(0) NOT NULL,
  last_update       DATETIME2(0) NOT NULL,
  personnel_id      INT NOT NULL REFERENCES personnel(id_number),
  position          DECIMAL(18,4) NOT NULL,     -- signed quantity
  price             DECIMAL(18,6) NOT NULL,
  currency          INT NOT NULL REFERENCES currency(id_number),
  unit_name         VARCHAR(16) NOT NULL,
  start_date        DATE NOT NULL,
  maturity_date     DATE NOT NULL,
  proj_index        INT NULL,                   -- pricing index (floating legs)
  reference         VARCHAR(64) NULL,
  offset_tran_num   INT NOT NULL DEFAULT 0
);

/* tran info = Endur's user-defined deal fields ("Broker", "Confirm Method"...) */
CREATE TABLE tran_info_types (
  type_id       INT NOT NULL PRIMARY KEY,
  type_name     VARCHAR(48) NOT NULL UNIQUE,
  data_type     VARCHAR(16) NOT NULL,       -- String / Int / Double / Date
  required_flag BIT NOT NULL DEFAULT 0
);
CREATE TABLE ab_tran_info (
  tran_num INT NOT NULL REFERENCES ab_tran(tran_num),
  type_id  INT NOT NULL REFERENCES tran_info_types(type_id),
  value    NVARCHAR(255) NOT NULL,          -- everything stored as text: watch your casts!
  PRIMARY KEY (tran_num, type_id)
);

/* ---------- cash flows / events ---------- */
CREATE TABLE event_type (
  id_number INT NOT NULL PRIMARY KEY,
  name      VARCHAR(32) NOT NULL
);
CREATE TABLE ab_tran_event (
  event_num     BIGINT NOT NULL PRIMARY KEY,
  tran_num      INT NOT NULL REFERENCES ab_tran(tran_num),
  ins_num       INT NOT NULL,
  event_type    INT NOT NULL REFERENCES event_type(id_number),
  event_date    DATE NOT NULL,
  para_position DECIMAL(18,4) NOT NULL,
  currency      INT NOT NULL REFERENCES currency(id_number)
);
CREATE TABLE ab_tran_event_settle (
  event_num     BIGINT NOT NULL PRIMARY KEY REFERENCES ab_tran_event(event_num),
  settle_amount DECIMAL(18,2) NOT NULL,
  settle_ccy    INT NOT NULL REFERENCES currency(id_number),
  pay_date      DATE NOT NULL
);

/* ---------- back office documents (confirms / invoices) ---------- */
CREATE TABLE stldoc_document_type (
  doc_type      INT NOT NULL PRIMARY KEY,
  doc_type_desc VARCHAR(32) NOT NULL
);
CREATE TABLE stldoc_document_status (
  doc_status      INT NOT NULL PRIMARY KEY,
  doc_status_desc VARCHAR(32) NOT NULL
);
CREATE TABLE stldoc_header (
  document_num INT NOT NULL PRIMARY KEY,
  doc_type     INT NOT NULL REFERENCES stldoc_document_type(doc_type),
  doc_status   INT NOT NULL REFERENCES stldoc_document_status(doc_status),
  last_update  DATETIME2(0) NOT NULL
);
CREATE TABLE stldoc_details (
  document_num      INT NOT NULL REFERENCES stldoc_header(document_num),
  deal_tracking_num INT NOT NULL,
  tran_num          INT NOT NULL,
  PRIMARY KEY (document_num, tran_num)
);

/* ---------- the "query_result" pattern (JVS Query.tableQueryInsert) ---------- */
CREATE TABLE query_result (
  unique_id    INT NOT NULL,     -- the query id returned by the API
  query_result INT NOT NULL,     -- the id you inserted (tran_num, deal num...)
  PRIMARY KEY (unique_id, query_result)
);
GO

/* ---------- baseline indexes (Day 6 adds/tunes more) ---------- */
CREATE INDEX ix_ab_tran_deal      ON ab_tran (deal_tracking_num, current_flag);
CREATE INDEX ix_ab_tran_status    ON ab_tran (tran_status, current_flag) INCLUDE (trade_date, external_lentity);
CREATE INDEX ix_ab_tran_event_tran ON ab_tran_event (tran_num, event_date);
CREATE INDEX ix_stldoc_details_deal ON stldoc_details (deal_tracking_num);
GO
PRINT 'ETRM_LAB schema created.';
