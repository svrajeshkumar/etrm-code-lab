package com.etrmlab.cr1042;

import java.math.BigDecimal;

/** Result of one CR-1042 check. Written 1:1 into USER_cr1042_audit. */
public final class CheckResult {
    private final String check;
    private final Outcome outcome;
    private final String message;
    private final BigDecimal exposureUsd;
    private final BigDecimal limitUsd;

    private CheckResult(String check, Outcome outcome, String message, BigDecimal exposureUsd, BigDecimal limitUsd) {
        this.check = check;
        this.outcome = outcome;
        this.message = message;
        this.exposureUsd = exposureUsd;
        this.limitUsd = limitUsd;
    }

    static CheckResult pass(String c, String m) { return new CheckResult(c, Outcome.PASS, m, null, null); }
    static CheckResult pass(String c, String m, BigDecimal e, BigDecimal l) { return new CheckResult(c, Outcome.PASS, m, e, l); }
    static CheckResult warn(String c, String m, BigDecimal e, BigDecimal l) { return new CheckResult(c, Outcome.WARN, m, e, l); }
    static CheckResult block(String c, String m) { return new CheckResult(c, Outcome.BLOCK, m, null, null); }
    static CheckResult block(String c, String m, BigDecimal e, BigDecimal l) { return new CheckResult(c, Outcome.BLOCK, m, e, l); }

    public String getCheck() { return check; }
    public Outcome getOutcome() { return outcome; }
    public String getMessage() { return message; }
    public BigDecimal getExposureUsd() { return exposureUsd; }
    public BigDecimal getLimitUsd() { return limitUsd; }

    @Override
    public String toString() { return check + "=" + outcome + " (" + message + ")"; }
}
