"""Paths and constants shared by every pipeline stage."""

from __future__ import annotations

import os
from pathlib import Path

PROJECT_ROOT: Path = Path(__file__).resolve().parents[1]
RAW_DIR: Path = PROJECT_ROOT / "data" / "raw"
PROCESSED_DIR: Path = PROJECT_ROOT / "data" / "processed"
SQLITE_PATH: Path = PROJECT_ROOT / "data" / "warehouse.db"

SQL_DIR: Path = PROJECT_ROOT / "sql"
SCHEMA_FILE: Path = SQL_DIR / "schema.sql"
QUERIES_DIR: Path = SQL_DIR / "queries"
QUERY_RESULTS_DIR: Path = SQL_DIR / "results"
ANALYSIS_RESULTS_FILE: Path = SQL_DIR / "analysis_results.csv"

# Set DATABASE_URL to a postgresql:// URL to load PostgreSQL instead of SQLite.
DATABASE_URL: str | None = os.getenv("DATABASE_URL")

# Warehouse tables in foreign-key order: parents are always loaded before children.
TABLES: tuple[str, ...] = (
    "geolocation",
    "customers",
    "sellers",
    "products",
    "orders",
    "order_items",
    "order_payments",
    "order_reviews",
)

# Warehouse views exported to data/processed for Power BI, with their sort key.
DASHBOARD_VIEWS: dict[str, str] = {
    "customer_rfm": "customer_unique_id",
    "dashboard_orders": "order_id",
}
