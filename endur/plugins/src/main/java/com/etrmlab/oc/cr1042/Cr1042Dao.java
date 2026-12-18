package com.etrmlab.oc.cr1042;

import com.etrmlab.cr1042.CheckResult;
import com.etrmlab.cr1042.CreditPosition;
import com.etrmlab.cr1042.DealSnapshot;
import com.olf.embedded.application.Context;
import com.olf.openrisk.io.UserTable;
import com.olf.openrisk.table.Table;

import java.math.BigDecimal;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.List;

/**
 * All SQL for CR-1042 lives here. Plugins never build SQL themselves.
 *
 * Note on runSQL + string building: only integers and our own constants are concatenated,
 * never user text, so there is no injection path. If your DB policy prefers procs,
 * swap the SELECT for EXEC dbo.usp_cr1042_party_exposure (sql/labs/day5_cr1042.sql).
 */
final class Cr1042Dao {

    private final Context context;

    Cr1042Dao(Context context) {
        this.context = context;
    }

    Cr1042Config loadConfig() {
        Table t = context.getIOFactory().runSQL(
                "SELECT config_key, config_value FROM USER_cr1042_config");
        try {
            String excluded = null, trigger = null, enabled = null, dir = null;
            for (int r = 0; r < t.getRowCount(); r++) {                 // OC = 0-based rows
                String k = t.getString("config_key", r);
                String v = t.getString("config_value", r);
                if ("EXCLUDED_TOOLSETS".equals(k)) excluded = v;
                else if ("TRIGGER_STATUSES".equals(k)) trigger = v;
                else if ("ENABLED".equals(k)) enabled = v;
                else if ("REPORT_DIR".equals(k)) dir = v;
            }
            return new Cr1042Config(excluded, trigger, enabled, dir);
        } finally {
            t.dispose();
        }
    }

    /** Existing exposure EXCLUDING this deal (so an amendment is not double counted) + active limit. */
    CreditPosition creditPosition(int partyId, int excludeDealNum) {
        String asof = new SimpleDateFormat("yyyy-MM-dd").format(context.getBusinessDate());
        String sql =
            "SELECT CAST(ISNULL(SUM(ABS(ab.position * ab.price)), 0) AS FLOAT) AS exposure_usd, "
          + "       CAST(MAX(lim.limit_usd) AS FLOAT) AS limit_usd, CAST(MAX(lim.warn_pct) AS FLOAT) AS warn_pct, "
          + "       COUNT(lim.limit_usd) AS has_limit "
          + "FROM (SELECT 1 AS one) d "
          + "LEFT JOIN ab_tran ab ON ab.external_lentity = " + partyId
          + "  AND ab.current_flag = 1 AND ab.maturity_date >= '" + asof + "' "
          + "  AND ab.deal_tracking_num <> " + excludeDealNum
          + "  AND ab.tran_status = (SELECT trans_status_id FROM trans_status WHERE name = 'Validated') "
          // Lab schema flags exchange toolsets; in real Endur, filter by your excluded toolset ids instead.
          + "  AND ab.toolset IN (SELECT id_number FROM toolsets WHERE is_exchange_traded = 0) "
          + "OUTER APPLY (SELECT TOP 1 l.limit_usd, l.warn_pct FROM USER_cr1042_credit_limit l "
          + "             WHERE l.party_id = " + partyId + " AND '" + asof + "' BETWEEN l.valid_from AND l.valid_to "
          + "             ORDER BY l.valid_from DESC) lim";
        Table t = context.getIOFactory().runSQL(sql);
        try {
            BigDecimal exposure = BigDecimal.valueOf(t.getDouble("exposure_usd", 0));
            if (t.getInt("has_limit", 0) == 0) {
                return CreditPosition.noLimit(exposure);
            }
            return new CreditPosition(exposure,
                    BigDecimal.valueOf(t.getDouble("limit_usd", 0)),
                    BigDecimal.valueOf(t.getDouble("warn_pct", 0)));
        } finally {
            t.dispose();
        }
    }

    /** One row per check, PASS included. Uses the user-table API so DB permissions stay with Endur. */
    void audit(DealSnapshot deal, String targetStatus, List<CheckResult> results, String user) {
        UserTable ut = context.getIOFactory().getUserTable("USER_cr1042_audit");
        Table rows = ut.getTableStructure();
        try {
            Date now = new Date();
            for (CheckResult r : results) {
                int row = rows.addRows(1);   // returns index of the first new row; verify in Javadoc
                rows.setInt("deal_tracking_num", row, deal.getDealNum());
                rows.setInt("tran_num", row, deal.getTranNum());
                rows.setString("target_status", row, targetStatus);
                rows.setString("check_name", row, r.getCheck());
                rows.setString("outcome", row, r.getOutcome().name());
                if (r.getExposureUsd() != null) rows.setDouble("exposure_usd", row, r.getExposureUsd().doubleValue());
                if (r.getLimitUsd() != null) rows.setDouble("limit_usd", row, r.getLimitUsd().doubleValue());
                rows.setString("message", row, truncate(r.getMessage(), 400));
                rows.setString("checked_by", row, user);
                rows.setDate("checked_at", row, now);
            }
            ut.insertRows(rows);
        } finally {
            rows.dispose();
            ut.dispose();
        }
    }

    private static String truncate(String s, int max) {
        return s == null || s.length() <= max ? s : s.substring(0, max - 3) + "...";
    }
}
