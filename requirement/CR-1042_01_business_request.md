# CR-1042 · The request as it actually arrived

> **From:** Anita Rao (Head of Middle Office, Godavari Energy Trading)
> **To:** ETRM Support
> **Subject:** URGENT - we validated a deal over Krishna River's credit line again
>
> Hi team,
>
> Last Thursday a 1M USD deal with Krishna River Trading was validated even though they were already at
> 98% of their limit. We only found out in the weekly credit pack. Also, half of the broker-fee
> reconciliation breaks this month are deals with no broker on them.
>
> Can the system:
> 1. stop a deal from being validated if it takes the counterparty over its credit limit,
> 2. stop it if there's no limit at all,
> 3. make broker mandatory for OTC deals,
> 4. send us a list every morning before 7 with anything close to the limit, anything without a limit
>    and anything that got blocked?
>
> Futures through the clearing house are fine, leave those alone.
> We need this before the January cycle.
>
> Thanks, Anita

---

## What a BA does with this email (Day 5)

| Email says | Hidden question the BA must ask | Answer recorded |
|---|---|---|
| "over its credit limit" | Limit on whom: BU or legal entity? Which exposure: notional, MTM, PFE? | Legal entity; gross notional of live validated OTC deals (phase 1). MTM-based exposure = phase 2 |
| "stop a deal" | At which status change? Amendments too? | Transition to *Validated*, including re-validation after amendment |
| "no limit at all" | Expired limit = no limit? | Yes |
| "broker mandatory" | Which field? Which deals? | Tran info **Broker**, all OTC toolsets |
| "every morning before 7" | Format, channel, who, holidays? | CSV by email to MO distribution list, 06:45 business days |
| "close to the limit" | How close? | Per-counterparty warning %, default 90 |
| "leave futures alone" | Which toolsets exactly? | Exchange-cleared toolsets, kept in config |
| *(not said)* | Who can override? Audit? Kill switch? | No override in phase 1; every decision audited; config kill switch |
