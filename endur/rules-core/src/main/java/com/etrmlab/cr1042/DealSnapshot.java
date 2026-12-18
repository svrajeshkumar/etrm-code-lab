package com.etrmlab.cr1042;

import java.math.BigDecimal;

/** The few deal fields CR-1042 needs, copied out of the ETRM object. Immutable. */
public final class DealSnapshot {
    private final int dealNum;
    private final int tranNum;
    private final String toolset;
    private final int counterpartyId;
    private final String counterpartyName;
    private final String broker;
    private final BigDecimal notionalUsd;

    public DealSnapshot(int dealNum, int tranNum, String toolset, int counterpartyId,
                        String counterpartyName, String broker, BigDecimal notionalUsd) {
        this.dealNum = dealNum;
        this.tranNum = tranNum;
        this.toolset = toolset;
        this.counterpartyId = counterpartyId;
        this.counterpartyName = counterpartyName;
        this.broker = broker;
        this.notionalUsd = notionalUsd == null ? BigDecimal.ZERO : notionalUsd;
    }

    public int getDealNum() { return dealNum; }
    public int getTranNum() { return tranNum; }
    public String getToolset() { return toolset; }
    public int getCounterpartyId() { return counterpartyId; }
    public String getCounterpartyName() { return counterpartyName; }
    public String getBroker() { return broker; }
    public BigDecimal getNotionalUsd() { return notionalUsd; }
}
