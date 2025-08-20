import sys
import pandas as pd
from config.settings import Settings
from strategies.registry import build_registry
from data.feed import load_csv_minute
from app_logging.decisions_single import init_run_context, log_decision

def main() -> int:
    init_run_context()

    s = Settings.load()
    s.mode = "PAPER"
    log_decision("BOOT", mode=s.mode, config_sha=s.config_sha)

    runner = build_registry(s)

    # Load historical data
    try:
        data = load_csv_minute("data/historical_data.csv")
    except FileNotFoundError:
        print("Error: data/historical_data.csv not found.")
        return 1

    # Main loop
    for i, row in data.iterrows():
        l2 = row.to_dict()
        historical_slice = data.iloc[:i+1]
        print(f"Step {i}: {l2}")
        try:
            sig = runner.run_once(row.name.timestamp(), historical_slice, l2)
            if oid:
                log_decision("ROUTE_OK", order_id=oid)
                print(f"  -> Trade signal: {oid}")
        except Exception as e:
            print(f"Error during step: {e}")

    print("Backtest finished.")
    return 0

if __name__ == "__main__":
    sys.exit(main())
