"""Load stage: save cleaned CSVs and build the SQL warehouse.

SQLite needs no setup and is the default. A ``postgresql://`` URL loads PostgreSQL with
the same schema file, using ``COPY`` for speed.
"""

from __future__ import annotations

import io
import logging
import math
import sqlite3
from pathlib import Path

import pandas as pd
import psycopg2
from psycopg2.extensions import connection as PostgresConnection

from config import DASHBOARD_VIEWS, PROCESSED_DIR, SCHEMA_FILE, SQLITE_PATH, TABLES

Connection = sqlite3.Connection | PostgresConnection

logger = logging.getLogger(__name__)

DATE_FORMAT: str = "%Y-%m-%d %H:%M:%S"


def connect(database_url: str | None = None) -> Connection:
    """Open the warehouse database.

    Args:
        database_url: A PostgreSQL URL, or ``None`` for the local SQLite file.

    Returns:
        An open DB-API connection.
    """
    if database_url:
        return psycopg2.connect(database_url)

    connection = sqlite3.connect(SQLITE_PATH)
    connection.execute("PRAGMA foreign_keys = ON")
    # Some SQLite builds are compiled without math functions.
    connection.create_function("SQRT", 1, lambda x: None if x is None else math.sqrt(x))
    return connection


def fetch_frame(connection: Connection, sql: str) -> pd.DataFrame:
    """Run one SELECT statement and return its result as a DataFrame."""
    cursor = connection.cursor()
    cursor.execute(sql)
    columns = [column[0] for column in cursor.description]
    return pd.DataFrame(cursor.fetchall(), columns=columns)


def save_processed(tables: dict[str, pd.DataFrame], directory: Path = PROCESSED_DIR) -> None:
    """Write each cleaned table to ``<directory>/<table>.csv``."""
    directory.mkdir(parents=True, exist_ok=True)
    for name in TABLES:
        tables[name].to_csv(
            directory / f"{name}.csv", index=False, date_format=DATE_FORMAT, encoding="utf-8"
        )
    logger.info("Saved %d cleaned CSVs to %s", len(TABLES), directory)


def create_schema(connection: Connection) -> None:
    """Drop and recreate every warehouse object from ``schema.sql``."""
    script = SCHEMA_FILE.read_text(encoding="utf-8")
    if isinstance(connection, sqlite3.Connection):
        connection.executescript(script)
    else:
        connection.cursor().execute(script)
    logger.info("Created schema from %s", SCHEMA_FILE.name)


def load_table(connection: Connection, name: str, frame: pd.DataFrame) -> None:
    """Append one DataFrame to its warehouse table."""
    if isinstance(connection, sqlite3.Connection):
        dates = frame.select_dtypes("datetime").columns
        text_dates = {column: frame[column].dt.strftime(DATE_FORMAT) for column in dates}
        frame.assign(**text_dates).to_sql(name, connection, if_exists="append", index=False)
        return

    buffer = io.StringIO()
    frame.to_csv(buffer, index=False, header=False, date_format=DATE_FORMAT)
    buffer.seek(0)
    columns = ", ".join(frame.columns)
    connection.cursor().copy_expert(
        f"COPY {name} ({columns}) FROM STDIN WITH (FORMAT csv)", buffer
    )


def verify_load(connection: Connection, tables: dict[str, pd.DataFrame]) -> None:
    """Check that the warehouse holds exactly what the transform stage produced.

    Compares every row count, then checks that revenue per order adds up to the
    payments it was built from.

    Raises:
        ValueError: If a row count or the revenue total does not match.
    """
    for name in TABLES:
        loaded = int(fetch_frame(connection, f"SELECT COUNT(*) FROM {name}").iat[0, 0])
        if loaded != len(tables[name]):
            raise ValueError(f"{name}: expected {len(tables[name]):,} rows, found {loaded:,}")
        logger.info("Loaded %-15s %9s rows", name, f"{loaded:,}")

    totals = fetch_frame(
        connection,
        "SELECT (SELECT SUM(revenue) FROM orders) AS order_revenue, "
        "(SELECT SUM(payment_value) FROM order_payments) AS payments",
    )
    order_revenue, payments = (round(float(value), 2) for value in totals.iloc[0])
    if order_revenue != payments:
        raise ValueError(f"Order revenue {order_revenue:,} != payments {payments:,}")
    logger.info("Revenue reconciled with payments: R$ %s", f"{order_revenue:,.2f}")


def export_dashboard_views(connection: Connection, directory: Path = PROCESSED_DIR) -> None:
    """Write the analytical views to ``<directory>/<view>.csv`` for Power BI."""
    for view, sort_key in DASHBOARD_VIEWS.items():
        frame = fetch_frame(connection, f"SELECT * FROM {view} ORDER BY {sort_key}")
        frame.convert_dtypes().to_csv(directory / f"{view}.csv", index=False)
        logger.info("Exported view %-17s %7s rows", view, f"{len(frame):,}")


def load_all(connection: Connection, tables: dict[str, pd.DataFrame]) -> None:
    """Rebuild the warehouse, verify it and export the views for the dashboard.

    Args:
        connection: Open warehouse connection.
        tables: Cleaned tables from :func:`transform.transform_all`.
    """
    save_processed(tables)
    create_schema(connection)
    for name in TABLES:
        load_table(connection, name, tables[name])
    verify_load(connection, tables)
    connection.commit()
    export_dashboard_views(connection)
