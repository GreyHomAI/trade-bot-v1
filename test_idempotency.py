from app_logging.trade_log import log_trade

log_trade(
    instrument="TEST_SYMBOL",
    trade_type="BUY",
    price=100.0,
    qty=1,
    order_id="test_idempotency_123",
)

log_trade(
    instrument="TEST_SYMBOL",
    trade_type="BUY",
    price=100.0,
    qty=1,
    order_id="test_idempotency_123",
)
