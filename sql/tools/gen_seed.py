"""
ETRM CODE LAB | gen_seed.py
Generates 02_reference_data.sql and 03_seed_trades.sql (deterministic, seed=1042).

    python sql/tools/gen_seed.py            # writes into ./sql
    python sql/tools/gen_seed.py --deals 5000

All company names are fictional. Lab business date = 2026-12-11.
"""
import argparse, random, datetime as dt
from pathlib import Path

BIZ = dt.date(2026, 12, 11)
D0 = dt.date(2026, 10, 1)

TRANS_STATUS = [(1, 'Pending'), (2, 'New'), (3, 'Validated'), (4, 'Matured'),
                (5, 'Cancelled'), (6, 'Amended'), (7, 'Proposed')]
BUY_SELL = [(0, 'Buy'), (1, 'Sell')]
TOOLSETS = [(10, 'Commodity', 0), (11, 'ComSwap', 0), (12, 'ComFut', 1), (14, 'Fx', 0)]
INSTR = [  # id, name, toolset, unit, index, (min,max qty), (min,max price), portfolio
    (101, 'GAS-PHYS-HH', 10, 'MMBtu', 301, (5000, 50000), (2.4, 4.8), 201),
    (102, 'PWR-PHYS-ERCOT', 10, 'MWh', 302, (25, 400), (28, 95), 202),
    (103, 'GAS-SWAP-HH', 11, 'MMBtu', 301, (10000, 150000), (2.4, 4.8), 201),
    (104, 'PWR-SWAP-PJM', 11, 'MWh', 303, (50, 800), (30, 85), 203),
    (105, 'NG-FUT-NYMEX', 12, 'MMBtu', 301, (10000, 100000), (2.4, 4.8), 204),
    (106, 'PWR-FUT-ICE-PJM', 12, 'MWh', 303, (100, 1000), (30, 85), 204),
    (107, 'FX-FWD-EURUSD', 14, 'EUR', None, (100000, 2000000), (1.05, 1.18), 205),
]
CCY = [(0, 'USD'), (1, 'EUR'), (2, 'GBP')]
PERSONNEL = [(1, 'sravi', 'Srinivas', 'Ravi', 'Trader'), (2, 'kpriya', 'Keerthi', 'Priya', 'Trader'),
             (3, 'mjohn', 'Mark', 'John', 'Trader'), (4, 'opsbatch', 'Ops', 'Batch', 'Service'),
             (5, 'mo_anita', 'Anita', 'Rao', 'Middle Office'), (6, 'bo_ravi', 'Ravi', 'Teja', 'Back Office')]
PORTFOLIOS = [(201, 'GAS_TRADING_HOU', 'Henry Hub gas desk'), (202, 'PWR_TRADING_ERCOT', 'ERCOT power desk'),
              (203, 'PWR_TRADING_PJM', 'PJM power desk'), (204, 'HEDGE_BOOK', 'Exchange hedges'),
              (205, 'FX_HEDGE', 'FX hedges')]
# party_id, short_name, long_name, class(0 LE/1 BU), int_ext(0/1)
PARTIES = [
    (1001, 'GODAVARI ENERGY LLC', 'Godavari Energy Trading LLC', 0, 0),
    (1101, 'GET GAS DESK', 'Godavari Gas Trading Desk', 1, 0),
    (1102, 'GET POWER DESK', 'Godavari Power Trading Desk', 1, 0),
]
EXT_LE = ['NORTHWIND GAS LP', 'BLUEPEAK POWER INC', 'KRISHNA RIVER TRADING', 'ATLAS MIDSTREAM CO',
          'SUNCOAST UTILITIES', 'IRONGATE CAPITAL', 'PRAIRIE WIND RENEWABLES', 'EXCH CLEARING HOUSE']
REL = [(1001, 1101), (1001, 1102)]
for i, nm in enumerate(EXT_LE):
    le, bu = 2001 + i, 2101 + i
    PARTIES.append((le, nm, nm.title(), 0, 1))
    PARTIES.append((bu, nm.split()[0] + ' TRADING BU', nm.title() + ' Trading', 1, 1))
    REL.append((le, bu))
EXCH_LE = 2008  # EXCH CLEARING HOUSE

IDX = [  # id, version, name, db_status, ccy, unit, base price
    (301, 1, 'NG_HH_NYMEX', 0, 0, 'MMBtu', 3.4), (301, 2, 'NG_HH_NYMEX', 1, 0, 'MMBtu', 3.4),
    (302, 1, 'PWR_ERCOT_NORTH_DA', 1, 0, 'MWh', 52.0), (303, 1, 'PWR_PJM_WEST_DA', 1, 0, 'MWh', 58.0),
    (304, 1, 'NG_WAHA_BASIS', 1, 0, 'MMBtu', -1.1)]
TRAN_INFO = [(1, 'Broker', 'String', 1), (2, 'Confirm Method', 'String', 0), (3, 'Strategy', 'String', 0),
             (4, 'Trader Comment', 'String', 0), (5, 'Credit Override Ref', 'String', 0)]
BROKERS = ['TFS Energy', 'Tullett Prebon', 'BGC Energy', 'Marex', 'Amerex']
EVENT_TYPE = [(1, 'Cash Settlement'), (2, 'Commodity Delivery'), (3, 'Premium')]
DOC_TYPE = [(1, 'Confirm'), (2, 'Invoice')]
DOC_STATUS = [(1, 'Generated'), (2, 'Sent to CP'), (3, 'Fully Matched'), (4, 'Disputed'), (5, 'Cancelled')]


def q(v):
    if v is None:
        return 'NULL'
    if isinstance(v, (int, float)):
        return repr(v)
    if isinstance(v, (dt.datetime,)):
        return "'" + v.strftime('%Y-%m-%dT%H:%M:%S') + "'"
    if isinstance(v, dt.date):
        return "'" + v.isoformat() + "'"
    return "N'" + str(v).replace("'", "''") + "'"


def inserts(table, cols, rows, batch=500):
    out = []
    for i in range(0, len(rows), batch):
        chunk = rows[i:i + batch]
        vals = ',\n'.join('(' + ','.join(q(v) for v in r) + ')' for r in chunk)
        out.append(f"INSERT INTO {table} ({','.join(cols)}) VALUES\n{vals};\nGO\n")
    return ''.join(out)


def bdays(a, b):
    d = a
    while d <= b:
        if d.weekday() < 5:
            yield d
        d += dt.timedelta(days=1)


def month_add(d, n):
    y, m = divmod(d.month - 1 + n, 12)
    return dt.date(d.year + y, m + 1, 1)


def month_end(d):
    return month_add(d, 1) - dt.timedelta(days=1)


def build(deals):
    rnd = random.Random(1042)
    ref = ['USE ETRM_LAB;\nGO\n']
    ref.append(inserts('trans_status', ['trans_status_id', 'name'], TRANS_STATUS))
    ref.append(inserts('buy_sell', ['id_number', 'name'], BUY_SELL))
    ref.append(inserts('toolsets', ['id_number', 'name', 'is_exchange_traded'], TOOLSETS))
    ref.append(inserts('instruments', ['id_number', 'name', 'toolset'], [(i[0], i[1], i[2]) for i in INSTR]))
    ref.append(inserts('currency', ['id_number', 'name'], CCY))
    ref.append(inserts('personnel', ['id_number', 'name', 'first_name', 'last_name', 'role_desc'], PERSONNEL))
    ref.append(inserts('portfolio', ['id_number', 'name', 'description'], PORTFOLIOS))
    ref.append(inserts('party', ['party_id', 'short_name', 'long_name', 'party_class', 'int_ext'], PARTIES))
    ref.append(inserts('party_relationship', ['legal_entity_id', 'business_unit_id'], REL))
    ref.append(inserts('idx_def', ['index_id', 'index_version_id', 'index_name', 'db_status', 'currency', 'unit_name'],
                       [i[:6] for i in IDX]))
    ref.append(inserts('tran_info_types', ['type_id', 'type_name', 'data_type', 'required_flag'], TRAN_INFO))
    ref.append(inserts('event_type', ['id_number', 'name'], EVENT_TYPE))
    ref.append(inserts('stldoc_document_type', ['doc_type', 'doc_type_desc'], DOC_TYPE))
    ref.append(inserts('stldoc_document_status', ['doc_status', 'doc_status_desc'], DOC_STATUS))

    # forward curves: every business day publishes 14 monthly prices (Nov-26..Dec-27)
    prices = []
    base = {301: 3.4, 302: 52.0, 303: 58.0, 304: -1.1}
    level = dict(base)
    for d in bdays(D0, BIZ):
        for idx in base:
            level[idx] = level[idx] * (1 + rnd.uniform(-0.02, 0.02)) if idx != 304 else level[idx] + rnd.uniform(-0.04, 0.04)
            for m in range(14):
                s = month_add(dt.date(2026, 11, 1), m)
                mo = s.month
                season = 1 + (0.18 if mo in (1, 2, 12) and idx == 301 else 0) + (0.35 if mo in (7, 8) and idx in (302, 303) else 0)
                prices.append((idx, d, s, month_end(s), 'EOD', round(level[idx] * season, 4)))
    ref.append(inserts('idx_historical_prices', ['index_id', 'reset_date', 'start_date', 'end_date', 'ref_source', 'price'], prices))

    # ---------------- trades ----------------
    tran_rows, info_rows, ev_rows, settle_rows, doc_h, doc_d = [], [], [], [], [], []
    tran_num, deal_num, ins_num, ev_num, doc_num = 500000, 100000, 700000, 9000000000, 30000
    days = list(bdays(D0, BIZ))
    ext_otc = [2001 + i for i in range(7)]
    for k in range(deals):
        deal_num += 1; ins_num += 1
        ins = rnd.choices(INSTR, weights=[18, 16, 22, 16, 12, 8, 8])[0]
        iid, iname, tset, unit, pidx, qr, pr, port = ins
        exch = tset == 12
        ext_le = EXCH_LE if exch else rnd.choice(ext_otc)
        ext_bu = ext_le + 100
        int_bu = 1101 if unit in ('MMBtu', 'EUR') else 1102
        td = rnd.choice(days)
        start = month_add(td, rnd.randint(1, 4))
        tenor = rnd.choice([1, 1, 1, 3, 6, 12])
        mat = month_end(month_add(start, tenor - 1))
        bs = rnd.randint(0, 1)
        qty = round(rnd.uniform(*qr) / (100 if unit != 'EUR' else 1000)) * (100 if unit != 'EUR' else 1000)
        pos = qty if bs == 0 else -qty
        px = round(rnd.uniform(*pr), 4)
        trader = rnd.choice([1, 2, 3])
        ccy = 0
        # how many versions (amendments)
        nver = rnd.choices([1, 2, 3], weights=[84, 12, 4])[0]
        # final status of the current version
        r = rnd.random()
        if mat < BIZ:
            final = 4 if r < 0.9 else 5
        elif td >= dt.date(2026, 12, 9):
            final = rnd.choices([3, 2, 1, 7], weights=[60, 20, 15, 5])[0]
        else:
            final = rnd.choices([3, 5, 2], weights=[92, 5, 3])[0]
        t_input = dt.datetime.combine(td, dt.time(rnd.randint(7, 16), rnd.randint(0, 59), rnd.randint(0, 59)))
        group = tran_num + 1
        for v in range(1, nver + 1):
            tran_num += 1
            cur = 1 if v == nver else 0
            status = final if cur else 6
            vpos = pos if cur else round(pos * rnd.choice([0.5, 0.8, 1.25]), 0)
            vpx = px if cur else round(px * rnd.uniform(0.97, 1.03), 4)
            upd = t_input + dt.timedelta(hours=3 * (v - 1), minutes=rnd.randint(1, 50))
            tran_rows.append((tran_num, deal_num, group, v, cur, status, 0, tset, iid, ins_num, bs,
                              int_bu, 1001, ext_bu, ext_le, port, td, t_input, upd, trader,
                              vpos, vpx, ccy, unit, start, mat, pidx, f'GET-{deal_num}', 0))
            # tran info
            if not exch and rnd.random() < 0.87:
                info_rows.append((tran_num, 1, rnd.choice(BROKERS)))
            if rnd.random() < 0.7:
                info_rows.append((tran_num, 2, rnd.choice(['Electronic (eConfirm)', 'Paper', 'Email'])))
            if rnd.random() < 0.5:
                info_rows.append((tran_num, 3, rnd.choice(['Spec', 'Hedge', 'Arb', 'Storage'])))
            if cur and rnd.random() < 0.05:
                info_rows.append((tran_num, 4, rnd.choice(['Late booking - voice deal', 'Price per broker recap', 'Check volume'])))
            if not cur:
                continue
            # events: one per delivery month, only for current version
            m = start
            while m <= mat:
                ev_num += 1
                etype = 1 if tset in (11, 12) else 2
                pay = month_add(m, 1) + dt.timedelta(days=19)
                ev_rows.append((ev_num, tran_num, ins_num, etype, month_end(m), vpos / tenor, ccy))
                if month_end(m) <= BIZ and status != 5:
                    settle_rows.append((ev_num, round(vpos / tenor * (vpx - px * rnd.uniform(0.95, 1.05)) if etype == 1 else -vpos / tenor * vpx, 2), ccy, pay))
                m = month_add(m, 1)
            # confirms: OTC, validated/matured
            if not exch and status in (3, 4):
                p_conf = 0.93 if td < dt.date(2026, 12, 7) else 0.55
                if rnd.random() < p_conf:
                    doc_num += 1
                    dst = rnd.choices([3, 2, 1, 4], weights=[75, 12, 8, 5])[0] if td < dt.date(2026, 12, 7) else rnd.choices([1, 2, 3], weights=[45, 35, 20])[0]
                    doc_h.append((doc_num, 1, dst, upd + dt.timedelta(hours=rnd.randint(1, 30))))
                    doc_d.append((doc_num, deal_num, tran_num))
    s = ['USE ETRM_LAB;\nGO\nSET NOCOUNT ON;\nGO\n']
    s.append(inserts('ab_tran', ['tran_num', 'deal_tracking_num', 'tran_group', 'version_number', 'current_flag',
                                 'tran_status', 'tran_type', 'toolset', 'ins_type', 'ins_num', 'buy_sell',
                                 'internal_bunit', 'internal_lentity', 'external_bunit', 'external_lentity',
                                 'internal_portfolio', 'trade_date', 'input_date', 'last_update', 'personnel_id',
                                 'position', 'price', 'currency', 'unit_name', 'start_date', 'maturity_date',
                                 'proj_index', 'reference', 'offset_tran_num'], tran_rows))
    s.append(inserts('ab_tran_info', ['tran_num', 'type_id', 'value'], info_rows))
    s.append(inserts('ab_tran_event', ['event_num', 'tran_num', 'ins_num', 'event_type', 'event_date', 'para_position', 'currency'], ev_rows))
    s.append(inserts('ab_tran_event_settle', ['event_num', 'settle_amount', 'settle_ccy', 'pay_date'], settle_rows))
    s.append(inserts('stldoc_header', ['document_num', 'doc_type', 'doc_status', 'last_update'], doc_h))
    s.append(inserts('stldoc_details', ['document_num', 'deal_tracking_num', 'tran_num'], doc_d))
    s.append("PRINT 'Seed loaded.';\n")
    stats = dict(versions=len(tran_rows), info=len(info_rows), events=len(ev_rows), settles=len(settle_rows),
                 confirms=len(doc_h), prices=len(prices))
    return ''.join(ref), ''.join(s), stats


if __name__ == '__main__':
    ap = argparse.ArgumentParser()
    ap.add_argument('--deals', type=int, default=1500)
    ap.add_argument('--out', default=str(Path(__file__).resolve().parents[1]))
    a = ap.parse_args()
    ref, seed, stats = build(a.deals)
    Path(a.out, '02_reference_data.sql').write_text(ref, encoding='utf-8')
    Path(a.out, '03_seed_trades.sql').write_text(seed, encoding='utf-8')
    print('written', stats)
