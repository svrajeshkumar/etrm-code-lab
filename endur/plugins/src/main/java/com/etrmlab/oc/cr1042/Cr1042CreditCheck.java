package com.etrmlab.oc.cr1042;

import com.etrmlab.cr1042.CheckResult;
import com.etrmlab.cr1042.Cr1042Rules;
import com.etrmlab.cr1042.CreditPosition;
import com.etrmlab.cr1042.DealSnapshot;
import com.etrmlab.oc.Log;
import com.olf.embedded.application.Context;
import com.olf.embedded.application.EnumScriptCategory;
import com.olf.embedded.application.ScriptCategory;
import com.olf.embedded.generic.PreProcessResult;
import com.olf.embedded.trading.AbstractTradeProcessListener;
import com.olf.openrisk.table.Table;
import com.olf.openrisk.trading.EnumTranStatus;
import com.olf.openrisk.trading.Transaction;

import java.util.List;

/**
 * DAY 5 | CR-1042 - Ops Service PRE-PROCESS plugin on trade status change.
 *
 * Configure in Endur: Operations Manager / Services -> new Trade Ops Service definition,
 *   target status = Validated, toolsets = all OTC, plugin = this class, mode = pre-process (blocking).
 *   (Menu names differ by version; your environment's existing Ops Services are the template.)
 *
 * Design (TDD section 3):
 *   - THIN GLUE. Read deal -> build DealSnapshot -> Cr1042Rules.evaluate() -> audit -> pass/fail.
 *   - Fail SAFE on our own bugs?  NO: fail CLOSED on data errors, but honour the ENABLED kill switch.
 *   - ONE SQL round trip per deal for credit data (Cr1042Dao), never a loop of API calls.
 *   - Audit every decision, PASS included: the audit table is what Middle Office and auditors read.
 *
 * API names follow OpenComponents conventions; confirm each in your installation's OC Javadoc.
 */
@ScriptCategory({ EnumScriptCategory.OpsSvcTrade })
public class Cr1042CreditCheck extends AbstractTradeProcessListener {

    @Override
    public PreProcessResult preProcess(Context context, EnumTranStatus targetStatus,
                                       PreProcessingInfo<EnumTranStatus>[] infoArray, Table clientData) {
        long t0 = System.currentTimeMillis();
        Cr1042Dao dao = new Cr1042Dao(context);
        Cr1042Config cfg = dao.loadConfig();

        if (!cfg.triggerStatuses().contains(targetStatus.getName())) {
            return PreProcessResult.succeeded();                // not our status: get out fast
        }

        StringBuilder blocked = new StringBuilder();
        for (PreProcessingInfo<EnumTranStatus> info : infoArray) {
            Transaction tran = info.getTransaction();
            DealSnapshot deal = null;
            try {
                deal = Cr1042TranReader.read(context, tran);
                CreditPosition credit = cfg.excludedToolsets().contains(deal.getToolset())
                        ? null
                        : dao.creditPosition(deal.getCounterpartyId(), deal.getDealNum());
                List<CheckResult> results = Cr1042Rules.evaluate(deal, credit, cfg.excludedToolsets());
                dao.audit(deal, targetStatus.getName(), results, context.getUser().getName());

                if (Cr1042Rules.isBlocked(results)) {
                    if (cfg.enabled()) {
                        blocked.append(Cr1042Rules.blockMessage(results)).append('\n');
                    } else {
                        Log.warn(context, "KILL SWITCH OFF - would have blocked deal " + deal.getDealNum());
                    }
                }
            } catch (RuntimeException e) {
                // A broken check must not silently let a breach through. Block, tell the user why, log the stack.
                Log.error(context, "CR-1042 check failed for tran " + tran.getTransactionId(), e);
                if (cfg.enabled()) {
                    blocked.append("CR-1042 could not run its checks (")
                           .append(e.getClass().getSimpleName())
                           .append("). Contact ETRM support with deal ")
                           .append(deal == null ? String.valueOf(tran.getTransactionId()) : String.valueOf(deal.getDealNum()))
                           .append(".\n");
                }
            }
        }
        Log.info(context, "CR-1042 pre-process " + infoArray.length + " deal(s) in "
                + (System.currentTimeMillis() - t0) + " ms, blocked=" + (blocked.length() > 0));
        return blocked.length() == 0 ? PreProcessResult.succeeded() : PreProcessResult.failed(blocked.toString().trim());
    }
}
