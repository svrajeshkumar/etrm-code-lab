package com.etrmlab.cr1042;

import java.math.BigDecimal;

/** Exposure already on the books for a counterparty + its active limit (limit null = none). */
public final class CreditPosition {
    private final BigDecimal existingExposureUsd;
    private final BigDecimal limitUsd;
    private final BigDecimal warnPct;

    public CreditPosition(BigDecimal existingExposureUsd, BigDecimal limitUsd, BigDecimal warnPct) {
        this.existingExposureUsd = existingExposureUsd == null ? BigDecimal.ZERO : existingExposureUsd;
        this.limitUsd = limitUsd;
        this.warnPct = warnPct == null ? new BigDecimal("90") : warnPct;
    }

    public static CreditPosition noLimit(BigDecimal existingExposureUsd) {
        return new CreditPosition(existingExposureUsd, null, null);
    }

    public BigDecimal getExistingExposureUsd() { return existingExposureUsd; }
    public BigDecimal getLimitUsd() { return limitUsd; }
    public BigDecimal getWarnPct() { return warnPct; }
}
