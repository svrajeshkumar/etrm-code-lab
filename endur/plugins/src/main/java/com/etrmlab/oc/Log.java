package com.etrmlab.oc;

import com.olf.openrisk.application.Session;

/**
 * One place for logging, so switching to your shop's logger is a one-file change.
 * Many Endur shops use the OpenLink utility logger (PluginLog) or log4j/slf4j instead;
 * replace the body of write() with that. Verify Session.getDebug() in your OC Javadoc.
 */
public final class Log {
    private Log() { }

    public static void info(Session s, String msg)  { write(s, "INFO ", msg); }
    public static void warn(Session s, String msg)  { write(s, "WARN ", msg); }
    public static void error(Session s, String msg, Throwable t) {
        write(s, "ERROR", msg + (t == null ? "" : " :: " + t.getClass().getSimpleName() + ": " + t.getMessage()));
    }

    private static void write(Session s, String level, String msg) {
        String line = "[CR-1042][" + level + "] " + msg;
        try {
            s.getDebug().printLine(line);
        } catch (RuntimeException e) {
            System.out.println(line);   // never let logging break a trade workflow
        }
    }
}
