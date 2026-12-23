"""Extract stage: make sure the nine raw Olist CSVs exist, then load them.

Kaggle needs an account to download the dataset, so when files are missing from
``data/raw`` this module fetches the unmodified originals from public GitHub
mirrors. Every downloaded file is checked against a pinned SHA-256 hash. Files
already in ``data/raw`` (for example, a manual Kaggle download) are never replaced.
"""

from __future__ import annotations

import hashlib
import logging
import tarfile
import tempfile
import urllib.request
from dataclasses import dataclass
from pathlib import Path, PurePosixPath

import pandas as pd

from config import RAW_DIR

logger = logging.getLogger(__name__)

# Repository archives pinned to one commit, tried in order.
MIRRORS: tuple[str, ...] = (
    "https://codeload.github.com/heitortanoue/brazilian-ecommerce-olist/"
    "tar.gz/125aa792c993517e606f81fff5cdf5422f180c60",
    "https://codeload.github.com/Jiyajiya21/BrazilianEcommerce-Olist-/"
    "tar.gz/01d04677058eb75cd598deef81fbc5ff935a4fae",
)


@dataclass(frozen=True)
class RawFile:
    """A raw CSV: its file name, pinned hash, and columns that need explicit types."""

    filename: str
    sha256: str
    date_columns: tuple[str, ...] = ()
    text_columns: tuple[str, ...] = ()


RAW_FILES: dict[str, RawFile] = {
    "orders": RawFile(
        "olist_orders_dataset.csv",
        "8df58ef3d2d7e9944010f7beecd9b75367f5588ec6e3c91cec19ae3345ef9ecf",
        date_columns=(
            "order_purchase_timestamp",
            "order_approved_at",
            "order_delivered_carrier_date",
            "order_delivered_customer_date",
            "order_estimated_delivery_date",
        ),
    ),
    "order_items": RawFile(
        "olist_order_items_dataset.csv",
        "0bc4d068c4fe38cbb01bd90e8746e3c613fe7b4baef75fab7b0e329701c3e279",
        date_columns=("shipping_limit_date",),
    ),
    "order_payments": RawFile(
        "olist_order_payments_dataset.csv",
        "4f713964f2815dbbaa40b9488268c55aac3627bfce5aa96cf58d1f3616de3cc0",
    ),
    "order_reviews": RawFile(
        "olist_order_reviews_dataset.csv",
        "012b61c7593e34f51fa614efdf802b9c7056ce6aae5307ddb93236e7cfc797d7",
        date_columns=("review_creation_date", "review_answer_timestamp"),
    ),
    "customers": RawFile(
        "olist_customers_dataset.csv",
        "983a422239e1712ded753b3bf9ecf47dc73f144d306029dcfa99e70a226883d2",
        text_columns=("customer_zip_code_prefix",),
    ),
    "products": RawFile(
        "olist_products_dataset.csv",
        "3e6569628a17fbc75fd206ee357b59e20364b9afa90f5b6cd5b4d624c58aa9cc",
    ),
    "sellers": RawFile(
        "olist_sellers_dataset.csv",
        "1f643d2b950373b85735e7794b20986f528d7a000432e7c6f9bcbb44d0846a0e",
        text_columns=("seller_zip_code_prefix",),
    ),
    "category_translation": RawFile(
        "product_category_name_translation.csv",
        "a81f0d1f27b27e7293f761bc79e3ce8f348ee39c4b3ed3e49bde38f478586278",
    ),
    "geolocation": RawFile(
        "olist_geolocation_dataset.csv",
        "b514f6fc991b9566aeba02aa5d67e2c3630f034b60a0e05aa0d082a3b66d88d6",
        text_columns=("geolocation_zip_code_prefix",),
    ),
}


def _download_from_mirror(url: str, wanted: dict[str, str], raw_dir: Path) -> None:
    """Download one repository archive and save the wanted CSVs from it.

    Args:
        url: Address of a ``.tar.gz`` repository archive.
        wanted: File names to save, mapped to their expected SHA-256 hashes.
        raw_dir: Folder that receives the files.

    Raises:
        ValueError: If a file is missing from the archive or fails its hash check.
    """
    verified: dict[str, bytes] = {}
    with tempfile.TemporaryFile() as buffer:
        with urllib.request.urlopen(url, timeout=60) as response:
            while chunk := response.read(1 << 20):
                buffer.write(chunk)
        buffer.seek(0)
        with tarfile.open(fileobj=buffer, mode="r:gz") as archive:
            for member in archive:
                name = PurePosixPath(member.name).name
                if not member.isfile() or name not in wanted:
                    continue
                content = archive.extractfile(member).read()
                if hashlib.sha256(content).hexdigest() != wanted[name]:
                    raise ValueError(f"checksum mismatch for {name}")
                verified[name] = content

    if missing := wanted.keys() - verified.keys():
        raise ValueError(f"archive does not contain {sorted(missing)}")
    for name, content in verified.items():
        (raw_dir / name).write_bytes(content)


def ensure_raw_data(raw_dir: Path = RAW_DIR) -> None:
    """Download any raw CSV that is not already present.

    Args:
        raw_dir: Folder that should contain the nine raw CSVs.

    Raises:
        RuntimeError: If files are missing and no mirror could provide them.
    """
    raw_dir.mkdir(parents=True, exist_ok=True)
    wanted = {
        raw.filename: raw.sha256
        for raw in RAW_FILES.values()
        if not (raw_dir / raw.filename).exists()
    }
    if not wanted:
        logger.info("All %d raw files found in %s", len(RAW_FILES), raw_dir)
        return

    for url in MIRRORS:
        logger.info("Downloading %d raw files (about 45 MB) from %s", len(wanted), url)
        try:
            _download_from_mirror(url, wanted, raw_dir)
        except (OSError, ValueError, tarfile.TarError) as error:
            logger.warning("Mirror failed: %s", error)
            continue
        logger.info("Download complete, checksums verified")
        return

    raise RuntimeError(
        f"Could not download {sorted(wanted)}. Download the dataset from "
        "https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce "
        f"and unzip the CSVs into {raw_dir}"
    )


def extract_all(raw_dir: Path = RAW_DIR) -> dict[str, pd.DataFrame]:
    """Load the nine raw CSVs, downloading them first if needed.

    Dates are parsed here. ZIP code prefixes are read as text, because reading them
    as numbers would destroy their leading zeros.

    Args:
        raw_dir: Folder that contains, or will receive, the raw CSVs.

    Returns:
        Raw DataFrames keyed by short table name.
    """
    ensure_raw_data(raw_dir)
    frames: dict[str, pd.DataFrame] = {}
    for table, raw in RAW_FILES.items():
        frames[table] = pd.read_csv(
            raw_dir / raw.filename,
            encoding="utf-8-sig",
            dtype={column: "string" for column in raw.text_columns},
            parse_dates=list(raw.date_columns),
        )
        logger.info("Extracted %-21s %9s rows", table, f"{len(frames[table]):,}")
    return frames
