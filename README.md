# ATM Intraday Options Bot (BANKNIFTY/NIFTY) – From Scratch

## What it is
Single-lot, ATM-only, intraday options bot built to be **cost-proof, liquidity-aware, regime-gated, execution-sharp**. Targets PF ≥ 1.30 post-costs on a 30-session forward walk.

## Quick start (paper)
```bash
python -m venv .venv && . .venv/bin/activate  # Windows: .venv\Scripts\activate
pip install -r requirements.txt
cp .env.example .env
python main.py