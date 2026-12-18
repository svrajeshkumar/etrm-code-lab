package com.etrmlab.oc.cr1042;

import com.etrmlab.cr1042.DealSnapshot;
import com.olf.openrisk.application.Session;
import com.olf.openrisk.trading.EnumTransactionFieldId;
import com.olf.openrisk.trading.Field;
import com.olf.openrisk.trading.Transaction;

import java.math.BigDecimal;

/**
 * Maps an Endur Transaction to the plain DealSnapshot used by the rules.
 * The ONLY class that needs changing if field ids differ in your version.
 *
 * How to find the right field id: open the deal in Trade Manager, find the field,
 * then search EnumTransactionFieldId in the OC Javadoc for the same label.
 * Tran info fields ("Broker") are read by NAME with tran.getField("Broker").
 */
final class Cr1042TranReader {

    private Cr1042TranReader() { }

    static DealSnapshot read(Session session, Transaction tran) {
        int dealNum = tran.getDealTrackingId();
        int tranNum = tran.getTransactionId();
        String toolset = tran.getToolset().getName();

        int cptyLe = tran.getValueAsInt(EnumTransactionFieldId.ExternalLegalEntity);
        String cptyName = tran.getValueAsString(EnumTransactionFieldId.ExternalLegalEntity);

        // Notional in USD. Simplification agreed in the FRD: |position x price| from the deal header.
        // Multi-leg / FX deals: replace with your shop's notional definition (FRD open point OP-2).
        double position = tran.getValueAsDouble(EnumTransactionFieldId.Position);
        double price = tran.getValueAsDouble(EnumTransactionFieldId.Price);
        BigDecimal notional = BigDecimal.valueOf(position).multiply(BigDecimal.valueOf(price)).abs();

        String broker = null;
        Field brokerField = tran.getField("Broker");               // tran info by name
        if (brokerField != null && brokerField.isApplicable()) {
            broker = brokerField.getValueAsString();
        }
        return new DealSnapshot(dealNum, tranNum, toolset, cptyLe, cptyName, broker, notional);
    }
}
