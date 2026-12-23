"""Transform stage: clean the raw tables and engineer analytical features.

Each public function cleans one table and documents its rules. Two principles apply
throughout: a value is imputed only when there is a defensible estimate, and a
missing event (for example, an order that never arrived) stays NULL.
"""

from __future__ import annotations

import logging

import numpy as np
import pandas as pd

logger = logging.getLogger(__name__)

EARTH_RADIUS_KM: float = 6371.0
SECONDS_PER_DAY: int = 86_400

# Bounding box of Brazil, used to reject impossible coordinates.
BRAZIL_LAT: tuple[float, float] = (-33.76, 5.28)
BRAZIL_LNG: tuple[float, float] = (-73.99, -34.79)

# Categories that the official translation file leaves out.
MISSING_TRANSLATIONS: dict[str, str] = {
    "pc_gamer": "pc_gamer",
    "portateis_cozinha_e_preparadores_de_alimentos": "portable_kitchen_food_preparers",
}

# Spelling mistakes in the official translation file.
CATEGORY_SPELLING_FIXES: dict[str, str] = {
    "arts_and_craftmanship": "arts_and_craftsmanship",
    "costruction_tools_garden": "construction_tools_garden",
    "costruction_tools_tools": "construction_tools_tools",
    "fashio_female_clothing": "fashion_female_clothing",
    "home_confort": "home_comfort",
}


def normalize_city(city: pd.Series) -> pd.Series:
    """Return lower-case, accent-free city names without appended state or country.

    Example: ``"São Paulo / SP"`` becomes ``"sao paulo"``.
    """
    return (
        city.str.lower()
        .str.replace(r"[´`’]", "'", regex=True)
        .str.normalize("NFKD")
        .str.encode("ascii", errors="ignore")
        .str.decode("ascii")
        .str.split(r"[/\\,(]", regex=True)
        .str[0]
        .str.replace(r"[^a-z0-9' -]", "", regex=True)
        .str.replace(r"\s+", " ", regex=True)
        .str.strip()
    )


def _mode_by_zip(frame: pd.DataFrame, column: str) -> pd.Series:
    """Return the most frequent value of ``column`` per ZIP prefix (ties: A to Z)."""
    counts = frame.groupby(["zip_code_prefix", column]).size().rename("n").reset_index()
    counts = counts.sort_values(
        ["zip_code_prefix", "n", column], ascending=[True, False, True]
    )
    return counts.drop_duplicates("zip_code_prefix").set_index("zip_code_prefix")[column]


def transform_geolocation(raw: pd.DataFrame) -> pd.DataFrame:
    """Reduce one million GPS points to one row per ZIP code prefix.

    Rules:
        * Drop exact duplicate rows.
        * Drop points outside Brazil's bounding box.
        * Use the median latitude and longitude, which resists stray points.
        * Use the most frequent city and state name.
    """
    geo = raw.drop_duplicates().rename(columns=lambda name: name.removeprefix("geolocation_"))
    geo = geo[geo["lat"].between(*BRAZIL_LAT) & geo["lng"].between(*BRAZIL_LNG)]
    geo = geo.assign(city=normalize_city(geo["city"]))

    result = geo.groupby("zip_code_prefix")[["lat", "lng"]].median().round(6)
    result["city"] = _mode_by_zip(geo, "city")
    result["state"] = _mode_by_zip(geo, "state")
    return result.reset_index()


def _standardize_location(
    frame: pd.DataFrame, prefix: str, geolocation: pd.DataFrame
) -> pd.DataFrame:
    """Clean the city and state of customers or sellers using their ZIP code.

    The ZIP code decides the state when the two disagree. A city name that does not
    exist in that state (typos, e-mail addresses, numbers) is replaced by the main
    city of the ZIP code. ZIP codes without reference data keep their cleaned values.
    """
    zip_code = frame[f"{prefix}_zip_code_prefix"]
    reference = geolocation.set_index("zip_code_prefix")

    state = zip_code.map(reference["state"]).fillna(frame[f"{prefix}_state"])
    city = normalize_city(frame[f"{prefix}_city"])
    known = pd.MultiIndex.from_frame(geolocation[["state", "city"]])
    is_known = pd.MultiIndex.from_arrays([state, city]).isin(known)
    city = city.where(is_known, zip_code.map(reference["city"]).fillna(city))
    return frame.assign(**{f"{prefix}_city": city, f"{prefix}_state": state})


def transform_customers(raw: pd.DataFrame, geolocation: pd.DataFrame) -> pd.DataFrame:
    """Drop duplicate customer IDs and standardize the customer location.

    ``customer_id`` identifies one order's customer record. ``customer_unique_id``
    identifies the person, so every retention metric must use the latter.
    """
    customers = raw.drop_duplicates("customer_id")
    return _standardize_location(customers, "customer", geolocation)


def transform_sellers(raw: pd.DataFrame, geolocation: pd.DataFrame) -> pd.DataFrame:
    """Drop duplicate seller IDs and standardize the seller location."""
    return _standardize_location(raw.drop_duplicates("seller_id"), "seller", geolocation)


def transform_products(raw: pd.DataFrame, translation: pd.DataFrame) -> pd.DataFrame:
    """Translate category names to English and repair product measurements.

    Rules:
        * A missing category becomes ``unknown``.
        * Categories are translated with the official file, plus the two categories it
          omits, and its spelling mistakes are fixed.
        * A missing or zero weight or dimension gets the median of its category.
        * Name length, description length and photo count stay NULL when unknown.
    """
    products = raw.drop_duplicates("product_id").rename(
        columns={
            "product_name_lenght": "product_name_length",
            "product_description_lenght": "product_description_length",
        }
    )
    names = translation.set_index("product_category_name")["product_category_name_english"]
    names = names.replace(CATEGORY_SPELLING_FIXES).to_dict() | MISSING_TRANSLATIONS
    category = products.pop("product_category_name").map(names).fillna("unknown")
    products.insert(1, "product_category", category)

    measures = [
        "product_weight_g",
        "product_length_cm",
        "product_height_cm",
        "product_width_cm",
    ]
    products[measures] = products[measures].replace(0, np.nan)
    category_median = products.groupby("product_category")[measures].transform("median")
    products[measures] = products[measures].fillna(category_median).round().astype("Int64")

    counts = ["product_name_length", "product_description_length", "product_photos_qty"]
    products[counts] = products[counts].astype("Int64")
    return products


def transform_payments(raw: pd.DataFrame) -> pd.DataFrame:
    """Remove unusable payment rows and fix impossible installment counts.

    Rules:
        * Drop exact duplicates and the ``not_defined`` rows, which all carry 0.00.
        * Zero-installment credit card payments become one installment.
    """
    payments = raw.drop_duplicates(["order_id", "payment_sequential"])
    payments = payments[payments["payment_type"] != "not_defined"]
    return payments.assign(payment_installments=payments["payment_installments"].clip(lower=1))


def transform_reviews(raw: pd.DataFrame) -> pd.DataFrame:
    """Keep one review per order and add a sentiment bucket.

    Some orders were reviewed more than once. Only the latest answer is kept, so that
    joining reviews to orders can never duplicate revenue.

    Rules:
        * Keep the most recent review per order.
        * Collapse line breaks in comments, so that every CSV record is one line.
        * ``review_bucket``: 1-2 negative, 3 neutral, 4-5 positive.
    """
    reviews = raw.sort_values(["review_answer_timestamp", "review_id"]).drop_duplicates(
        "order_id", keep="last"
    )
    for column in ("review_comment_title", "review_comment_message"):
        text = reviews[column].str.replace(r"\s+", " ", regex=True).str.strip()
        reviews[column] = text.replace("", None)
    reviews["review_bucket"] = np.select(
        [reviews["review_score"] <= 2, reviews["review_score"] == 3],
        ["negative", "neutral"],
        default="positive",
    )
    return reviews.sort_values("order_id")


def _haversine_km(
    lat1: pd.Series, lng1: pd.Series, lat2: pd.Series, lng2: pd.Series
) -> pd.Series:
    """Return the great-circle distance in kilometres between two sets of points."""
    lat1, lng1, lat2, lng2 = (np.radians(values) for values in (lat1, lng1, lat2, lng2))
    a = (
        np.sin((lat2 - lat1) / 2) ** 2
        + np.cos(lat1) * np.cos(lat2) * np.sin((lng2 - lng1) / 2) ** 2
    )
    return 2 * EARTH_RADIUS_KM * np.arcsin(np.sqrt(a))


def transform_order_items(
    raw: pd.DataFrame,
    raw_orders: pd.DataFrame,
    customers: pd.DataFrame,
    sellers: pd.DataFrame,
    geolocation: pd.DataFrame,
) -> pd.DataFrame:
    """Drop duplicate items and add the seller-to-customer distance.

    ``distance_km`` is the straight-line distance between the two ZIP code areas. It is
    NULL when either ZIP code has no coordinates.
    """
    items = raw.drop_duplicates(["order_id", "order_item_id"])
    coordinates = geolocation.set_index("zip_code_prefix")[["lat", "lng"]]
    seller_zip = items["seller_id"].map(
        sellers.set_index("seller_id")["seller_zip_code_prefix"]
    )
    customer_zip = (
        items["order_id"]
        .map(raw_orders.set_index("order_id")["customer_id"])
        .map(customers.set_index("customer_id")["customer_zip_code_prefix"])
    )
    distance = _haversine_km(
        seller_zip.map(coordinates["lat"]),
        seller_zip.map(coordinates["lng"]),
        customer_zip.map(coordinates["lat"]),
        customer_zip.map(coordinates["lng"]),
    )
    return items.assign(distance_km=distance.round(1))


def _days_between(start: pd.Series, end: pd.Series) -> pd.Series:
    """Return elapsed days between two timestamps, or NULL if they are out of order."""
    days = (end - start).dt.total_seconds() / SECONDS_PER_DAY
    return days.where(days >= 0).round(2)


def transform_orders(raw: pd.DataFrame, payments: pd.DataFrame) -> pd.DataFrame:
    """Drop duplicate orders and engineer the revenue and delivery features.

    Features:
        * ``order_year_month``: purchase month as ``YYYY-MM``.
        * ``revenue``: total ``payment_value`` of the order (NULL without a payment).
        * ``delivery_time_days``: purchase to customer.
        * ``dispatch_days``: purchase to carrier, the part the seller controls.
        * ``transit_days``: carrier to customer, the part the carrier controls.
        * ``delay_days``: calendar days after (+) or before (-) the promised date.
        * ``is_late``: 1 when ``delay_days`` is positive.
        * ``recency_days``: days from purchase to the last purchase in the dataset.

    Delivery features exist only for delivered orders. The promised date is stored as
    midnight, so ``delay_days`` compares calendar days: an order that arrives on the
    afternoon of the promised day is on time.
    """
    orders = raw.drop_duplicates("order_id").copy()
    purchased = orders["order_purchase_timestamp"]
    is_delivered = orders["order_status"] == "delivered"
    shipped = orders["order_delivered_carrier_date"].where(is_delivered)
    received = orders["order_delivered_customer_date"].where(is_delivered)
    promised = orders["order_estimated_delivery_date"]

    orders["order_year_month"] = purchased.dt.strftime("%Y-%m")
    orders["revenue"] = (
        orders["order_id"].map(payments.groupby("order_id")["payment_value"].sum()).round(2)
    )
    orders["delivery_time_days"] = _days_between(purchased, received)
    orders["dispatch_days"] = _days_between(purchased, shipped)
    orders["transit_days"] = _days_between(shipped, received)
    orders["delay_days"] = (received.dt.normalize() - promised).dt.days.astype("Int64")
    orders["is_late"] = (orders["delay_days"] > 0).astype("Int64")
    orders["recency_days"] = (purchased.max().normalize() - purchased.dt.normalize()).dt.days
    return orders


def transform_all(raw: dict[str, pd.DataFrame]) -> dict[str, pd.DataFrame]:
    """Clean every raw table and log its row count before and after.

    Args:
        raw: Output of :func:`extract.extract_all`.

    Returns:
        The eight cleaned warehouse tables keyed by table name.
    """
    geolocation = transform_geolocation(raw["geolocation"])
    customers = transform_customers(raw["customers"], geolocation)
    sellers = transform_sellers(raw["sellers"], geolocation)
    payments = transform_payments(raw["order_payments"])
    clean = {
        "geolocation": geolocation,
        "customers": customers,
        "sellers": sellers,
        "products": transform_products(raw["products"], raw["category_translation"]),
        "orders": transform_orders(raw["orders"], payments),
        "order_items": transform_order_items(
            raw["order_items"], raw["orders"], customers, sellers, geolocation
        ),
        "order_payments": payments,
        "order_reviews": transform_reviews(raw["order_reviews"]),
    }
    for table, frame in clean.items():
        logger.info(
            "Transformed %-15s %9s rows in -> %7s rows out",
            table,
            f"{len(raw[table]):,}",
            f"{len(frame):,}",
        )
    return clean
