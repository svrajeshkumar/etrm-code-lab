package com.etrmlab.oc.cr1042;

import java.util.Collections;
import java.util.HashSet;
import java.util.Set;

/** Values from USER_cr1042_config. Behaviour changes are data changes, not releases. */
final class Cr1042Config {
    private final Set<String> excludedToolsets;
    private final Set<String> triggerStatuses;
    private final boolean enabled;
    private final String reportDir;

    Cr1042Config(String excludedCsv, String triggerCsv, String enabledFlag, String reportDir) {
        this.excludedToolsets = split(excludedCsv);
        this.triggerStatuses = split(triggerCsv == null ? "Validated" : triggerCsv);
        this.enabled = !"N".equalsIgnoreCase(enabledFlag);   // default ON if the row is missing
        this.reportDir = reportDir;
    }

    private static Set<String> split(String csv) {
        Set<String> s = new HashSet<String>();
        if (csv != null) {
            for (String p : csv.split(",")) {
                if (!p.trim().isEmpty()) s.add(p.trim());
            }
        }
        return Collections.unmodifiableSet(s);
    }

    Set<String> excludedToolsets() { return excludedToolsets; }
    Set<String> triggerStatuses() { return triggerStatuses; }
    boolean enabled() { return enabled; }
    String reportDir() { return reportDir; }
}
