package com.etrmlab.jvs;

import com.olf.openjvs.DBaseTable;
import com.olf.openjvs.IContainerContext;
import com.olf.openjvs.IScript;
import com.olf.openjvs.OConsole;
import com.olf.openjvs.OException;
import com.olf.openjvs.Query;
import com.olf.openjvs.Table;
import com.olf.openjvs.Util;
import com.olf.openjvs.enums.OLF_RETURN_CODE;

import java.io.BufferedWriter;
import java.io.FileWriter;
import java.io.IOException;
import java.text.SimpleDateFormat;
import java.util.Date;

/**
 * DAY 3 | JVS report built live: "Validated OTC deals still not confirmed after N days".
 *
 * Teaches the 6 JVS habits that separate juniors from seniors:
 *   1. Table.tableNew + ALWAYS destroy in finally          (native memory, not Java GC)
 *   2. DBaseTable.execISql + check the return code           (never assume success)
 *   3. Query.tableQueryInsert / query_result for id lists    (no 10,000-item IN (...))
 *   4. Query.clear in finally                                (query_result is a shared table)
 *   5. Never hard-code status IDs: join the name tables
 *   6. Log what you did (rows, timings), throw OException with context
 *
 * Status/document names follow the ETRM_LAB schema. Map them to your environment's
 * names before running in a real Endur. Verify APIs against your JVS Javadoc.
 */
public class UnconfirmedDealsReport implements IScript {

    private static final int DAYS_THRESHOLD = 2;
    private static final String OUT_DIR = "C:\\etrm\\reports\\";   // from config in real life (Day 5)

    @Override
    public void execute(IContainerContext context) throws OException {
        long t0 = System.currentTimeMillis();
        Table deals = Table.tableNew("validated_otc_deals");
        Table report = Table.tableNew("unconfirmed_deals");
        int queryId = 0;
        try {
            // Step 1: candidate deals (validated, OTC, older than threshold)
            String sqlDeals =
                "SELECT ab.deal_tracking_num, ab.tran_num, ab.trade_date, p.short_name AS counterparty, "
              + "       per.name AS trader "
              + "FROM ab_tran ab "
              + "JOIN trans_status ts ON ts.trans_status_id = ab.tran_status AND ts.name = 'Validated' "
              + "JOIN toolsets t      ON t.id_number = ab.toolset AND t.is_exchange_traded = 0 "
              + "JOIN party p         ON p.party_id = ab.external_lentity "
              + "JOIN personnel per   ON per.id_number = ab.personnel_id "
              + "WHERE ab.current_flag = 1 "
              + "  AND ab.trade_date <= DATEADD(DAY, -" + DAYS_THRESHOLD + ", CAST(GETDATE() AS DATE))";
            check(DBaseTable.execISql(deals, sqlDeals), "load candidate deals");
            OConsole.oprint("Candidates: " + deals.getNumRows() + "\n");
            if (deals.getNumRows() == 0) {
                return;
            }

            // Step 2: push the ids into query_result instead of building IN (1,2,3,...)
            queryId = Query.tableQueryInsert(deals, "deal_tracking_num");
            String qrTable = Query.getResultTableForId(queryId);   // usually "query_result"

            // Step 3: join documents using the query id
            String sqlConf =
                "SELECT ab.deal_tracking_num, ab.trade_date, CONVERT(VARCHAR(10), ab.trade_date, 23) AS trade_date_txt, "
              + "       p.short_name AS counterparty, per.name AS trader, ISNULL(ds.doc_status_desc, 'NO CONFIRM') AS confirm_status "
              + "FROM " + qrTable + " qr "
              + "JOIN ab_tran ab    ON ab.deal_tracking_num = qr.query_result AND ab.current_flag = 1 "
              + "JOIN party p       ON p.party_id = ab.external_lentity "
              + "JOIN personnel per ON per.id_number = ab.personnel_id "
              + "LEFT JOIN stldoc_details sd ON sd.deal_tracking_num = ab.deal_tracking_num "
              + "LEFT JOIN stldoc_header sh  ON sh.document_num = sd.document_num AND sh.doc_type = 1 "
              + "LEFT JOIN stldoc_document_status ds ON ds.doc_status = sh.doc_status "
              + "WHERE qr.unique_id = " + queryId + " "
              + "  AND ISNULL(ds.doc_status_desc, 'NO CONFIRM') <> 'Fully Matched'";
            check(DBaseTable.execISql(report, sqlConf), "load confirm status");

            // Step 4: deliver
            report.sortCol("trade_date");
            String file = writeCsv(report);
            OConsole.oprint("Unconfirmed: " + report.getNumRows() + " rows -> " + file
                    + " in " + (System.currentTimeMillis() - t0) + " ms\n");

            // Step 5: hand the table back (shows in the GUI / next workflow step)
            context.getReturnTable().select(report, "*", "deal_tracking_num GT 0");
        } finally {
            if (queryId > 0) {
                Query.clear(queryId);                          // habit #4
            }
            if (Table.isTableValid(deals) == 1) deals.destroy();   // habit #1
            if (Table.isTableValid(report) == 1) report.destroy();
        }
    }

    private static void check(int rc, String what) throws OException {
        if (rc != OLF_RETURN_CODE.OLF_RETURN_SUCCEED.toInt()) {
            throw new OException("UnconfirmedDealsReport: failed to " + what + " (rc=" + rc + ")");
        }
    }

    private static String writeCsv(Table t) throws OException {
        String file = OUT_DIR + "unconfirmed_" + new SimpleDateFormat("yyyyMMdd_HHmm").format(new Date()) + ".csv";
        BufferedWriter w = null;
        try {
            w = new BufferedWriter(new FileWriter(file));
            w.write("deal_tracking_num,trade_date,counterparty,trader,confirm_status\n");
            for (int r = 1; r <= t.getNumRows(); r++) {          // 1-based rows
                w.write(t.getInt("deal_tracking_num", r) + ","
                        + t.getString("trade_date_txt", r) + ","   // dates as text: avoids julian-int surprises
                        + quote(t.getString("counterparty", r)) + ","
                        + quote(t.getString("trader", r)) + ","
                        + quote(t.getString("confirm_status", r)) + "\n");
            }
        } catch (IOException e) {
            throw new OException("Cannot write " + file + ": " + e.getMessage());
        } finally {
            if (w != null) try { w.close(); } catch (IOException ignore) { /* closing */ }
        }
        return file;
    }

    private static String quote(String s) {
        return "\"" + (s == null ? "" : s.replace("\"", "\"\"")) + "\"";
    }

    @SuppressWarnings("unused")
    private static void exitFail(String msg) throws OException {
        OConsole.oprint("ERROR: " + msg + "\n");
        Util.exitFail(msg);   // marks the task as failed in the scheduler
    }
}
