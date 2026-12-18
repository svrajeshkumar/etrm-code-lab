/* =====================================================================
   DAY 2 PRO TECHNIQUE | "Which table is this screen field in?"
   Trace the SQL your ETRM client sends while you click ONE thing in the GUI.
   Works for Endur, Allegro, RightAngle... anything on SQL Server.

   RULES (read before using at work):
   - Only on DEV/TEST, never production without DBA approval.
   - Filter to YOUR login / host so you capture only your clicks.
   - Stop and drop the session as soon as you are done.
   ===================================================================== */

-- 1) Create a session filtered to your login (change the values)
IF EXISTS (SELECT 1 FROM sys.server_event_sessions WHERE name = 'etrm_gui_trace')
  DROP EVENT SESSION etrm_gui_trace ON SERVER;
GO
CREATE EVENT SESSION etrm_gui_trace ON SERVER
ADD EVENT sqlserver.sql_batch_completed (
    ACTION (sqlserver.client_app_name, sqlserver.client_hostname, sqlserver.username, sqlserver.database_name)
    WHERE sqlserver.username = N'DOMAIN\your.login'           -- <== change
),
ADD EVENT sqlserver.rpc_completed (
    ACTION (sqlserver.client_app_name, sqlserver.client_hostname, sqlserver.username, sqlserver.database_name)
    WHERE sqlserver.username = N'DOMAIN\your.login'           -- <== change
)
ADD TARGET package0.ring_buffer (SET max_memory = 51200)
WITH (MAX_DISPATCH_LATENCY = 1 SECONDS, STARTUP_STATE = OFF);
GO

-- 2) Start, then go to the GUI and do ONE action (open a deal, change the Broker field, save)
ALTER EVENT SESSION etrm_gui_trace ON SERVER STATE = START;
GO

-- 3) Read what the GUI sent, newest first
WITH x AS (
  SELECT CAST(t.target_data AS XML) AS xd
  FROM sys.dm_xe_session_targets t
  JOIN sys.dm_xe_sessions s ON s.address = t.event_session_address
  WHERE s.name = 'etrm_gui_trace' AND t.target_name = 'ring_buffer'
)
SELECT
  e.value('@timestamp', 'datetime2')                                         AS event_time,
  e.value('(data[@name="duration"]/value)[1]', 'bigint') / 1000               AS duration_ms,
  COALESCE(e.value('(data[@name="batch_text"]/value)[1]', 'nvarchar(max)'),
           e.value('(data[@name="statement"]/value)[1]',  'nvarchar(max)'))   AS sql_text
FROM x CROSS APPLY xd.nodes('//RingBufferTarget/event') AS q(e)
ORDER BY event_time DESC;
GO

-- 4) Search the captured SQL for your table/column of interest, e.g. 'ab_tran_info'
--    then confirm with: SELECT TOP 5 * FROM <table> WHERE ...

-- 5) Clean up
ALTER EVENT SESSION etrm_gui_trace ON SERVER STATE = STOP;
DROP EVENT SESSION etrm_gui_trace ON SERVER;
GO

/* Bonus: find any column by name across the whole database */
SELECT s.name AS schema_name, t.name AS table_name, c.name AS column_name, ty.name AS data_type
FROM sys.columns c
JOIN sys.tables t  ON t.object_id = c.object_id
JOIN sys.schemas s ON s.schema_id = t.schema_id
JOIN sys.types ty  ON ty.user_type_id = c.user_type_id
WHERE c.name LIKE '%broker%' OR c.name LIKE '%bunit%'
ORDER BY table_name, column_name;
