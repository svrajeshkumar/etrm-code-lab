package com.etrmlab.jvs;

import com.olf.openjvs.IContainerContext;
import com.olf.openjvs.IScript;
import com.olf.openjvs.OConsole;
import com.olf.openjvs.OException;
import com.olf.openjvs.Table;

/**
 * DAY 3 | The first script to write on ANY new Endur system or script type.
 *
 * "What does the framework hand me?"  -> dump argt.
 * Attach it to a task, an Ops Service, a report... run once, read the console/log.
 * The column names you see are the truth for YOUR version, whatever any blog says.
 *
 * Verify class/method names against the JVS Javadoc shipped with your Endur install.
 */
public class ArgtExplorer implements IScript {

    @Override
    public void execute(IContainerContext context) throws OException {
        Table argt = context.getArgumentsTable();
        OConsole.oprint("\n===== ArgtExplorer =====\n");
        describe(argt, 0);
    }

    private void describe(Table t, int depth) throws OException {
        String pad = repeat("  ", depth);
        OConsole.oprint(pad + "table '" + t.getTableName() + "' rows=" + t.getNumRows()
                + " cols=" + t.getNumCols() + "\n");
        for (int c = 1; c <= t.getNumCols(); c++) {            // JVS tables are 1-based!
            String name = t.getColName(c);
            int type = t.getColType(c);
            OConsole.oprint(pad + "  col " + c + ": " + name + " (type " + type + ")\n");
            // nested tables are common in argt (e.g. a table of deals inside a column)
            if (t.getNumRows() > 0 && type == com.olf.openjvs.enums.COL_TYPE_ENUM.COL_TABLE.toInt()) {
                Table inner = t.getTable(c, 1);
                if (Table.isTableValid(inner) == 1) {
                    describe(inner, depth + 2);
                }
            }
        }
    }

    private static String repeat(String s, int n) {
        StringBuilder b = new StringBuilder();
        for (int i = 0; i < n; i++) b.append(s);
        return b.toString();
    }
}
