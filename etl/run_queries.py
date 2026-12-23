"""Analysis stage: run every numbered query and export the results.

Each query is saved twice: as its own table in ``sql/results/`` and as part of
``sql/analysis_results.csv``, which stacks all results in one long table (one row per
cell) because the queries return different columns.

Run on its own with ``python etl/run_queries.py`` once the warehouse exists.
"""

from __future__ import annotations

import logging
from contextlib import closing

import pandas as pd

from config import ANALYSIS_RESULTS_FILE, DATABASE_URL, QUERIES_DIR, QUERY_RESULTS_DIR
from load import Connection, connect, fetch_frame

logger = logging.getLogger(__name__)


def to_long_format(query_name: str, result: pd.DataFrame) -> pd.DataFrame:
    """Reshape one query result to one row per cell, keeping the original order."""
    long = (
        result.astype(object)
        .rename_axis(index="row_number")
        .reset_index()
        .melt(id_vars="row_number", var_name="column_name", value_name="value")
        .sort_values("row_number", kind="stable")
    )
    long["row_number"] += 1
    long.insert(0, "query", query_name)
    return long


def run_all_queries(connection: Connection) -> int:
    """Execute every file in ``sql/queries`` and export the results.

    Args:
        connection: Open warehouse connection.

    Returns:
        The number of queries that ran.

    Raises:
        ValueError: If a query returns no rows.
    """
    QUERY_RESULTS_DIR.mkdir(parents=True, exist_ok=True)
    long_results: list[pd.DataFrame] = []
    for path in sorted(QUERIES_DIR.glob("*.sql")):
        result = fetch_frame(connection, path.read_text(encoding="utf-8"))
        if result.empty:
            raise ValueError(f"{path.name} returned no rows")
        result.to_csv(QUERY_RESULTS_DIR / f"{path.stem}.csv", index=False)
        long_results.append(to_long_format(path.stem, result))
        logger.info("Query %-36s %4d rows", path.stem, len(result))

    pd.concat(long_results).to_csv(ANALYSIS_RESULTS_FILE, index=False)
    logger.info("Exported %d results to %s", len(long_results), ANALYSIS_RESULTS_FILE.name)
    return len(long_results)


if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO, format="%(message)s")
    with closing(connect(DATABASE_URL)) as warehouse:
        run_all_queries(warehouse)
