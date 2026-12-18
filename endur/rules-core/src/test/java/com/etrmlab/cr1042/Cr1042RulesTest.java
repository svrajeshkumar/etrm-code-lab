package com.etrmlab.cr1042;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.math.BigDecimal;
import java.util.Collections;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.*;

/** Each test = one row of requirement/CR-1042_test_cases.md (TC-xx). */
class Cr1042RulesTest {

    private static final Set<String> EXCLUDED = new HashSet<String>(Collections.singletonList("ComFut"));

    private static DealSnapshot otc(String broker, String notional) {
        return new DealSnapshot(100648, 500900, "ComSwap", 2003, "KRISHNA RIVER TRADING", broker, new BigDecimal(notional));
    }

    private static CreditPosition krishna() {   // ~98% used, as in the lab data
        return new CreditPosition(new BigDecimal("33466444"), new BigDecimal("34000000"), new BigDecimal("85"));
    }

    private static Outcome outcomeOf(List<CheckResult> r, String check) {
        for (CheckResult c : r) if (c.getCheck().equals(check)) return c.getOutcome();
        return null;
    }

    @Test @DisplayName("TC-01 exchange-cleared deal is out of scope")
    void tc01_exchangeOutOfScope() {
        DealSnapshot fut = new DealSnapshot(1, 1, "ComFut", 2008, "EXCH CLEARING HOUSE", null, new BigDecimal("9999999999"));
        List<CheckResult> r = Cr1042Rules.evaluate(fut, null, EXCLUDED);
        assertFalse(Cr1042Rules.isBlocked(r));
        assertEquals(Outcome.PASS, outcomeOf(r, Cr1042Rules.CHECK_SCOPE));
    }

    @Test @DisplayName("TC-02 OTC deal without broker is blocked")
    void tc02_missingBroker() {
        List<CheckResult> r = Cr1042Rules.evaluate(otc(null, "1000"), krishna(), EXCLUDED);
        assertTrue(Cr1042Rules.isBlocked(r));
        assertEquals(Outcome.BLOCK, outcomeOf(r, Cr1042Rules.CHECK_BROKER));
    }

    @Test @DisplayName("TC-03 blank/whitespace broker counts as missing")
    void tc03_blankBroker() {
        assertTrue(Cr1042Rules.isBlocked(Cr1042Rules.evaluate(otc("   ", "1000"), krishna(), EXCLUDED)));
    }

    @Test @DisplayName("TC-04 no active limit is blocked (expired or never set)")
    void tc04_noLimit() {
        List<CheckResult> r = Cr1042Rules.evaluate(otc("TFS Energy", "1000"),
                CreditPosition.noLimit(new BigDecimal("31309161")), EXCLUDED);
        assertEquals(Outcome.BLOCK, outcomeOf(r, Cr1042Rules.CHECK_NO_LIMIT));
    }

    @Test @DisplayName("TC-05 deal that pushes exposure over the limit is blocked")
    void tc05_breach() {
        List<CheckResult> r = Cr1042Rules.evaluate(otc("TFS Energy", "995994"), krishna(), EXCLUDED);
        assertEquals(Outcome.BLOCK, outcomeOf(r, Cr1042Rules.CHECK_CREDIT));
        assertTrue(Cr1042Rules.blockMessage(r).contains("Credit limit breach"));
    }

    @Test @DisplayName("TC-06 exactly AT the limit is allowed (boundary) but warns")
    void tc06_exactlyAtLimit() {
        List<CheckResult> r = Cr1042Rules.evaluate(otc("TFS Energy", "533556"), krishna(), EXCLUDED);
        assertFalse(Cr1042Rules.isBlocked(r));
        assertEquals(Outcome.WARN, outcomeOf(r, Cr1042Rules.CHECK_CREDIT));
    }

    @Test @DisplayName("TC-07 sell deals count by absolute notional")
    void tc07_sellUsesAbs() {
        assertTrue(Cr1042Rules.isBlocked(Cr1042Rules.evaluate(otc("TFS Energy", "-995994"), krishna(), EXCLUDED)));
    }

    @Test @DisplayName("TC-08 comfortable utilisation passes")
    void tc08_pass() {
        CreditPosition northwind = new CreditPosition(new BigDecimal("29424132"), new BigDecimal("40000000"), new BigDecimal("90"));
        List<CheckResult> r = Cr1042Rules.evaluate(
                new DealSnapshot(2, 2, "Commodity", 2001, "NORTHWIND GAS LP", "Amerex", new BigDecimal("500000")),
                northwind, EXCLUDED);
        assertEquals(Outcome.PASS, outcomeOf(r, Cr1042Rules.CHECK_CREDIT));
        assertFalse(Cr1042Rules.isBlocked(r));
    }

    @Test @DisplayName("TC-09 two failures -> one message listing both")
    void tc09_multipleFailures() {
        String msg = Cr1042Rules.blockMessage(Cr1042Rules.evaluate(otc(null, "995994"), krishna(), EXCLUDED));
        assertTrue(msg.contains("Broker is mandatory"));
        assertTrue(msg.contains("Credit limit breach"));
    }

    @Test @DisplayName("TC-10 zero limit means nothing can trade")
    void tc10_zeroLimit() {
        CreditPosition zero = new CreditPosition(BigDecimal.ZERO, BigDecimal.ZERO, new BigDecimal("90"));
        assertTrue(Cr1042Rules.isBlocked(Cr1042Rules.evaluate(otc("Marex", "1"), zero, EXCLUDED)));
    }
}
