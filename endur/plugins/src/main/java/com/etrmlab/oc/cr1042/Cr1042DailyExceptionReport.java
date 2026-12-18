package com.etrmlab.oc.cr1042;

import com.etrmlab.oc.Log;
import com.olf.embedded.application.Context;
import com.olf.embedded.application.EnumScriptCategory;
import com.olf.embedded.application.ScriptCategory;
import com.olf.embedded.generic.AbstractGenericScript;
import com.olf.openrisk.table.ConstTable;
import com.olf.openrisk.table.Table;

import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.OutputStreamWriter;
import java.io.Writer;
import java.nio.charset.Charset;
import java.text.SimpleDateFormat;

/**
 * DAY 5 | CR-1042 part 2 - the 06:45 exception report.
 * Scheduled as a Task (or a Workflow step) at 06:45; the next workflow step / your
 * mail utility emails the CSV to Middle Office before 07:00 (FRD NFR-3).
 *
 * Logic lives in SQL (dbo.usp_cr1042_daily_exceptions) so testers can run the SAME
 * logic from SSMS and compare with the CSV - one source of truth.
 */
@ScriptCategory({ EnumScriptCategory.Generic })
public class Cr1042DailyExceptionReport extends AbstractGenericScript {

    @Override
    public Table execute(Context context, ConstTable args) {
        String asof = new SimpleDateFormat("yyyy-MM-dd").format(context.getBusinessDate());
        Cr1042Config cfg = new Cr1042Dao(context).loadConfig();

        Table out = context.getIOFactory().runSQL("EXEC dbo.usp_cr1042_daily_exceptions @asof = '" + asof + "'");
        String file = cfg.reportDir() + File.separator + "CR1042_exceptions_" + asof.replace("-", "") + ".csv";
        try {
            writeCsv(out, file);
        } catch (IOException e) {
            Log.error(context, "Cannot write " + file, e);
            throw new RuntimeException("CR-1042 report failed: " + e.getMessage(), e);  // task shows FAILED
        }
        Log.info(context, "CR-1042 exceptions as of " + asof + ": " + out.getRowCount() + " rows -> " + file);
        return out;
    }

    private static void writeCsv(Table t, String file) throws IOException {
        Writer w = new OutputStreamWriter(new FileOutputStream(file), Charset.forName("UTF-8"));
        try {
            int cols = t.getColumnCount();
            for (int c = 0; c < cols; c++) {
                w.write((c > 0 ? "," : "") + t.getColumnName(c));
            }
            w.write("\n");
            for (int r = 0; r < t.getRowCount(); r++) {
                for (int c = 0; c < cols; c++) {
                    String v = t.getDisplayString(c, r);     // formatted value, any column type
                    w.write((c > 0 ? "," : "") + "\"" + (v == null ? "" : v.replace("\"", "\"\"")) + "\"");
                }
                w.write("\n");
            }
        } finally {
            w.close();
        }
    }
}
