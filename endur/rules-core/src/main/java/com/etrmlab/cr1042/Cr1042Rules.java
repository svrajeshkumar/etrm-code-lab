package com.etrmlab.cr1042;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Set;

/**
 * CR-1042 business rules. PURE JAVA: no Endur imports.
 *
 * Why this matters (Day 5 + Day 7 of the series):
 *  - every rule is unit-tested on GitHub Actions without an Endur licence
 *  - the Endur plugin becomes thin "glue": read the deal, call evaluate(), act on the result
 *  - the same class can back an Allegro extension or a REST service tomorrow
 *
 * Rules (FRD section 4):
 *  R1  Exchange-cleared toolsets are out of scope                       -> PASS
 *  R2  OTC deal without a Broker value                                  -> BLOCK
 *  R3  Counterparty legal entity without an ACTIVE credit limit         -> BLOCK
 *  R4  existing exposure + this deal's notional  > limit                -> BLOCK
 *  R5  existing exposure + this deal's notional >= limit x warn%        -> WARN (deal goes through, MO alerted)
 *  R6  otherwise                                                         -> PASS
 */
public final class Cr1042Rules {

    public static final String CHECK_SCOPE = "SCOPE";
    public static final String CHECK_BROKER = "BROKER_REQUIRED";
    public static final String CHECK_NO_LIMIT = "NO_LIMIT";
    public static final String CHECK_CREDIT = "CREDIT_LIMIT";

    private Cr1042Rules() { }

    public static List<CheckResult> evaluate(DealSnapshot deal, CreditPosition credit, Set<String> excludedToolsets) {
        if (deal == null) {
            throw new IllegalArgumentException("deal must not be null");
        }
        List<CheckResult> out = new ArrayList<CheckResult>();

        // R1 - scope
        if (excludedToolsets != null && excludedToolsets.contains(deal.getToolset())) {
            out.add(CheckResult.pass(CHECK_SCOPE, "Toolset " + deal.getToolset() + " is out of CR-1042 scope"));
            return Collections.unmodifiableList(out);
        }

        // R2 - broker
        String broker = deal.getBroker();
        if (broker == null || broker.trim().isEmpty()) {
            out.add(CheckResult.block(CHECK_BROKER,
                    "Deal " + deal.getDealNum() + ": Broker is mandatory for OTC deals. Fill tran info 'Broker' and re-validate."));
        } else {
            out.add(CheckResult.pass(CHECK_BROKER, "Broker = " + broker.trim()));
        }

        // R3 - limit exists
        if (credit == null || credit.getLimitUsd() == null) {
            out.add(CheckResult.block(CHECK_NO_LIMIT,
                    "No active credit limit for " + deal.getCounterpartyName()
                            + ". Ask Middle Office (credit) to set one before validating."));
            return Collections.unmodifiableList(out);
        }

        // R4 / R5 / R6 - utilisation
        BigDecimal after = credit.getExistingExposureUsd().add(deal.getNotionalUsd().abs());
        BigDecimal limit = credit.getLimitUsd();
        BigDecimal warnAt = limit.multiply(credit.getWarnPct()).divide(new BigDecimal("100"), 2, RoundingMode.HALF_UP);
        String util = utilisation(after, limit);

        if (after.compareTo(limit) > 0) {
            out.add(CheckResult.block(CHECK_CREDIT,
                    "Credit limit breach for " + deal.getCounterpartyName() + ": exposure after this deal "
                            + money(after) + " > limit " + money(limit) + " (" + util + ").",
                    after, limit));
        } else if (after.compareTo(warnAt) >= 0) {
            out.add(CheckResult.warn(CHECK_CREDIT,
                    deal.getCounterpartyName() + " at " + util + " of limit after this deal.", after, limit));
        } else {
            out.add(CheckResult.pass(CHECK_CREDIT, "Utilisation " + util, after, limit));
        }
        return Collections.unmodifiableList(out);
    }

    public static boolean isBlocked(List<CheckResult> results) {
        for (CheckResult r : results) {
            if (r.getOutcome() == Outcome.BLOCK) {
                return true;
            }
        }
        return false;
    }

    /** One user-facing message: what the trader sees in the Endur pop-up. */
    public static String blockMessage(List<CheckResult> results) {
        StringBuilder sb = new StringBuilder("CR-1042 blocked this validation:");
        for (CheckResult r : results) {
            if (r.getOutcome() == Outcome.BLOCK) {
                sb.append("\n - ").append(r.getMessage());
            }
        }
        return sb.toString();
    }

    static String utilisation(BigDecimal after, BigDecimal limit) {
        if (limit.signum() == 0) {
            return "n/a (zero limit)";
        }
        return after.multiply(new BigDecimal("100")).divide(limit, 1, RoundingMode.HALF_UP).toPlainString() + "%";
    }

    static String money(BigDecimal v) {
        return String.format("USD %,.0f", v);
    }
}
