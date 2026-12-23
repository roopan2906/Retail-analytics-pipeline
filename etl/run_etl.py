"""Run the full pipeline: extract, transform, load, then analyse.

Usage:
    python etl/run_etl.py                                        # SQLite
    python etl/run_etl.py --database-url postgresql://user:password@host/db
"""

from __future__ import annotations

import argparse
import logging
import time
from contextlib import closing

import pandas as pd

from config import DATABASE_URL, SQLITE_PATH, TABLES
from extract import extract_all
from load import connect, load_all
from run_queries import run_all_queries
from transform import transform_all

logger = logging.getLogger(__name__)


def print_summary(raw: dict[str, pd.DataFrame], clean: dict[str, pd.DataFrame]) -> None:
    """Print rows in, rows out and rows removed for every warehouse table."""
    print(f"\n{'table':<16}{'rows in':>12}{'rows out':>12}{'removed':>12}")
    print("-" * 52)
    for table in TABLES:
        rows_in, rows_out = len(raw[table]), len(clean[table])
        print(f"{table:<16}{rows_in:>12,}{rows_out:>12,}{rows_in - rows_out:>12,}")


def main() -> None:
    """Parse the command line and run every pipeline stage."""
    parser = argparse.ArgumentParser(description="Run the Olist retail analytics pipeline.")
    parser.add_argument(
        "--database-url",
        default=DATABASE_URL,
        help="PostgreSQL URL (default: DATABASE_URL, or a local SQLite file if unset)",
    )
    database_url: str | None = parser.parse_args().database_url
    logging.basicConfig(level=logging.INFO, format="%(asctime)s  %(message)s", datefmt="%H:%M:%S")

    started = time.perf_counter()
    logger.info("=== 1/4 EXTRACT ===")
    raw = extract_all()
    logger.info("=== 2/4 TRANSFORM ===")
    clean = transform_all(raw)
    with closing(connect(database_url)) as connection:
        logger.info("=== 3/4 LOAD (%s) ===", "PostgreSQL" if database_url else "SQLite")
        load_all(connection, clean)
        logger.info("=== 4/4 ANALYSE ===")
        query_count = run_all_queries(connection)

    print_summary(raw, clean)
    warehouse = "PostgreSQL" if database_url else SQLITE_PATH
    print(f"\nWarehouse: {warehouse}")
    print(f"Queries:   {query_count} exported to sql/analysis_results.csv")
    print(f"Finished in {time.perf_counter() - started:.0f} seconds")


if __name__ == "__main__":
    main()
