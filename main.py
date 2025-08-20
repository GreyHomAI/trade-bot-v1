# main.py
from __future__ import annotations
import signal, sys, time, random, datetime as dt
from typing import Dict, Any
import os
import pandas as pd
from pathlib import Path
from config.settings import Settings
from strategies.registry import build_registry
from execution.reconcile import reconcile_once
from data.feed import get_minute_df, get_l2_snapshot
from app_logging.decisions_single import get_logger, log_decision, init_run_context
from core.heartbeat import Heartbeat, HeartbeatConfig, BrokerOps
from utils.timeutils import now_ist, within
from execution.router import Router

log = get_logger("atm.main")
_SHUTDOWN = False

def _on_exit(sig, frame):
    global _SHUTDOWN
    _SHUTDOWN = True
    log.info("shutdown requested (%s)", sig)
    log_decision("SHUTDOWN", sig=str(sig))

# --- tiny fake L2 feed for smoke tests (replace with your real feed) ---
# chaos drill: feed stall
CHAOS_FEED_STALL_SEC = float(os.getenv("CHAOS_FEED_STALL_SEC", "0"))

def fake_l2() -> Dict[str, Any]:
    if CHAOS_FEED_STALL_SEC > 0:
        time.sleep(CHAOS_FEED_STALL_SEC)
    bid = 100.00
    ask = 100.10
    return {
        "best_bid": bid,
        "best_ask": ask,
        "depth_bid": [12, 10, 9],
        "depth_ask": [12, 10, 9],
        "index_price": 49500 + random.uniform(-25, 25),
        "atr": 5.0,
        # optional extras some strategies may read:
        "dist_from_vwap_pct": random.uniform(-0.003, 0.003),
        "sess_high": 49550,
        "sess_low": 49450,
        "adx5": 18.0,
        "cpr_width_pct": 0.0022,
        "rv_percentile": 55.0,
        "iv_percentile": 40.0,
    }

def session_open(s: Settings) -> bool:
    return within(now_ist(), s.time_windows.market_open, s.time_windows.market_close)

def main() -> int:
    init_run_context()  # <<< ensures run_id/session_start are populated
    # graceful exit hooks
    signal.signal(signal.SIGINT, _on_exit)
    signal.signal(signal.SIGTERM, _on_exit)

    # 1) load settings
    s = Settings.load()
    if s.features.force_paper:
        s.mode = "PAPER"
    log.info("boot | MODE=%s | CONFIG_SHA=%s", s.mode, s.config_sha)
    log_decision("BOOT", mode=s.mode, config_sha=s.config_sha)

    # optional: auto-recovery (best-effort)
    try:
        from execution.orderbook import OrderBookPersistenceMixin  # your new file
        ob = OrderBookPersistenceMixin.load_or_new()
        try:
            ob.reconcile_once()  # your reconcile hook
            log_decision("RECONCILE_OK", count=len(ob.orders))  # keep short
        except Exception as e:
            log_decision("RECONCILE_FAIL", error=str(e))
    except Exception:
        pass

    # 2) build strategy runner (internally builds Router)
    router = Router(s)
    runner = build_registry(s, router)

    # 3) setup heartbeat
    hb_ops = BrokerOps(
        now_monotonic=time.monotonic,
        now_ist=lambda: dt.datetime.now(dt.timezone(dt.timedelta(hours=5, minutes=30))),
        last_tick_monotonic=lambda: runner.router.broker._last_trade_ts if hasattr(runner.router.broker, '_last_trade_ts') else time.monotonic(),
        list_open_orders=lambda: [],
        cancel_order=lambda oid: None,
        flatten_all=lambda: None,
        get_entries_paused=lambda: runner.router.entries_paused,
        set_entries_paused=lambda paused, reason: setattr(runner.router, 'entries_paused', paused),
    )
    hb = Heartbeat(HeartbeatConfig(), hb_ops)
    hb.start()

    # 4) main loop (replace fake_l2() with your live feed tick)
    HIST_PATH = Path("data/historical_data.csv")
    _HIST = pd.DataFrame(columns=["open","high","low","close","volume"])
    if HIST_PATH.exists():
        _HIST = pd.read_csv(HIST_PATH, parse_dates=["timestamp"])
        if "timestamp" in _HIST.columns:
            _HIST = _HIST.set_index("timestamp")

    hz = 1.0
    start_ts = time.time()
    while not _SHUTDOWN and (time.time() - start_ts) < 10:
        now_ts = time.time()
        l2 = get_l2_snapshot() if 'get_l2_snapshot' in globals() else fake_l2()
        window = _HIST.loc[:pd.to_datetime('now')].tail(900) if len(_HIST) else _HIST
        sig = runner.run_once(now_ts, window, l2)   # <-- historical passed
        if sig:
            try:
                oid = runner.router.route_signal(vars(sig))
                log_decision("ROUTE_OK" if oid else "ROUTE_SKIPPED", order_id=str(oid))
            except Exception as e:
                log_decision("ROUTE_FAIL", error=str(e))
            # try to reconcile if broker/orderbook exist
            try:
                from execution.reconcile import reconcile_once
                if hasattr(runner.router, "broker") and hasattr(runner.router, "orderbook"):
                    reconcile_once(runner.router.broker, runner.router.orderbook, orphan_sec=3.0)
            except Exception as e:
                log_decision("RECONCILE_FAIL", error=str(e))
        time.sleep(hz)

    log.info("bye")
    hb.stop()
    return 0

if __name__ == "__main__":
    sys.exit(main())
