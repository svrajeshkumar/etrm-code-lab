package com.etrmlab.oc;

import com.olf.embedded.application.Context;
import com.olf.embedded.application.EnumScriptCategory;
import com.olf.embedded.application.ScriptCategory;
import com.olf.embedded.generic.AbstractGenericScript;
import com.olf.openrisk.table.ConstTable;
import com.olf.openrisk.table.Table;

/**
 * DAY 4 | The Day-3 JVS report, rewritten in OpenComponents.
 *
 * Side-by-side with the JVS version:
 *   JVS  implements IScript, execute(IContainerContext)  ->  OC  extends AbstractGenericScript, execute(Context, ConstTable)
 *   JVS  Table.tableNew + destroy()                        ->  OC  tables from factories; dispose() / try-with-resources
 *   JVS  DBaseTable.execISql(t, sql)                       ->  OC  context.getIOFactory().runSQL(sql)
 *   JVS  OException + return codes                         ->  OC  unchecked exceptions (OpenRiskException)
 *   JVS  1-based rows/cols                                 ->  OC  0-based rows
 *
 * Written against the OpenComponents API; names can shift between Endur versions.
 * Open your installation's OC Javadoc and confirm every class before compiling.
 */
@ScriptCategory({ EnumScriptCategory.Generic })
public class UnconfirmedDealsReportOC extends AbstractGenericScript {

    private static final int DAYS_THRESHOLD = 2;

    @Override
    public Table execute(Context context, ConstTable args) {
        long t0 = System.currentTimeMillis();
        String sql =
            "SELECT ab.deal_tracking_num, CONVERT(VARCHAR(10), ab.trade_date, 23) AS trade_date, "
          + "       p.short_name AS counterparty, per.name AS trader, "
          + "       ISNULL(ds.doc_status_desc, 'NO CONFIRM') AS confirm_status "
          + "FROM ab_tran ab "
          + "JOIN trans_status ts ON ts.trans_status_id = ab.tran_status AND ts.name = 'Validated' "
          + "JOIN toolsets t      ON t.id_number = ab.toolset AND t.is_exchange_traded = 0 "
          + "JOIN party p         ON p.party_id = ab.external_lentity "
          + "JOIN personnel per   ON per.id_number = ab.personnel_id "
          + "LEFT JOIN stldoc_details sd ON sd.deal_tracking_num = ab.deal_tracking_num "
          + "LEFT JOIN stldoc_header sh  ON sh.document_num = sd.document_num AND sh.doc_type = 1 "
          + "LEFT JOIN stldoc_document_status ds ON ds.doc_status = sh.doc_status "
          + "WHERE ab.current_flag = 1 "
          + "  AND ab.trade_date <= DATEADD(DAY, -" + DAYS_THRESHOLD + ", CAST(GETDATE() AS DATE)) "
          + "  AND ISNULL(ds.doc_status_desc, 'NO CONFIRM') <> 'Fully Matched' "
          + "ORDER BY ab.trade_date";

        // One set-based query instead of the JVS two-step: on SQL Server that is usually faster.
        // Keep the query_result pattern for when the id list comes from the API, not from SQL.
        Table report = context.getIOFactory().runSQL(sql);
        Log.info(context, "UnconfirmedDealsReportOC rows=" + report.getRowCount()
                + " in " + (System.currentTimeMillis() - t0) + " ms");
        return report;   // the framework owns the returned table: do NOT dispose it
    }
}
