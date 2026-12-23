"""Render a preview image of each dashboard page from the exported query results.

The images show the layout and the numbers that the Power BI report should reproduce when
it is built from ``dashboard_spec.md``. They are drawn with Matplotlib, not Power BI.

Run with ``python dashboard/render_previews.py`` after ``python etl/run_etl.py``.
"""

from __future__ import annotations

from pathlib import Path

import matplotlib.pyplot as plt
import pandas as pd
import seaborn as sns
from matplotlib.axes import Axes
from matplotlib.figure import Figure
from matplotlib.patches import FancyBboxPatch
from matplotlib.ticker import FuncFormatter

ROOT: Path = Path(__file__).resolve().parents[1]
RESULTS: Path = ROOT / "sql" / "results"
GEOLOCATION: Path = ROOT / "data" / "processed" / "geolocation.csv"
OUTPUT: Path = ROOT / "dashboard" / "screenshots"

NAVY, BLUE, LIGHT_BLUE, ORANGE = "#1F3A5F", "#3A7CA5", "#A9CCE3", "#E07A3F"
GREY, TEXT, MUTED, BACKGROUND = "#C9D1D9", "#22303C", "#6B7885", "#F2F5F8"

STYLE: dict[str, object] = {
    "text.parse_math": False,
    "font.size": 10,
    "text.color": TEXT,
    "axes.edgecolor": GREY,
    "axes.labelcolor": MUTED,
    "axes.spines.top": False,
    "axes.spines.right": False,
    "axes.axisbelow": True,
    "grid.color": "#E8ECF0",
    "xtick.color": MUTED,
    "ytick.color": MUTED,
}

# A rectangle on the page as (left, bottom, width, height) in figure fractions.
Box = tuple[float, float, float, float]


def load(query: str) -> pd.DataFrame:
    """Return the exported result of one numbered query."""
    return pd.read_csv(RESULTS / f"{query}.csv")


def reais(value: float) -> str:
    """Format an amount as short Brazilian reais, for example ``R$1.26M``."""
    if value >= 1e6:
        return f"R${value / 1e6:.2f}M"
    return f"R${value / 1e3:.0f}K"


def new_page(number: int, title: str) -> Figure:
    """Create an empty page with a header, the slicer row and a footer."""
    figure = plt.figure(figsize=(16, 9), facecolor=BACKGROUND)
    figure.add_artist(plt.Rectangle((0, 0.925), 1, 0.075, color=NAVY))
    figure.text(0.02, 0.95, title, color="white", fontsize=19, fontweight="bold")
    figure.text(
        0.98,
        0.953,
        f"Olist Retail Analytics  |  Page {number} of 4",
        color="white",
        ha="right",
        fontsize=11,
    )
    slicers = ("Date: Sep 2016 - Oct 2018", "State: All", "Category: All", "Payment method: All")
    for index, slicer in enumerate(slicers):
        left = 0.02 + index * 0.2425
        figure.add_artist(
            FancyBboxPatch(
                (left, 0.872),
                0.2325,
                0.034,
                boxstyle="round,pad=0,rounding_size=0.004",
                facecolor="white",
                edgecolor=GREY,
                linewidth=0.8,
            )
        )
        figure.text(left + 0.01, 0.882, slicer, fontsize=10, color=MUTED)
    figure.text(
        0.02,
        0.012,
        "Layout preview rendered with Python from the SQL warehouse. "
        "This is not a Power BI screenshot.",
        fontsize=9,
        color=MUTED,
        style="italic",
    )
    return figure


def add_card(figure: Figure, box: Box, title: str = "") -> None:
    """Draw a white card with an optional title."""
    left, bottom, width, height = box
    figure.add_artist(
        FancyBboxPatch(
            (left, bottom),
            width,
            height,
            boxstyle="round,pad=0,rounding_size=0.006",
            facecolor="white",
            edgecolor="#DDE3E9",
            linewidth=1,
            zorder=-1,
        )
    )
    figure.text(left + 0.012, bottom + height - 0.032, title, fontsize=12, fontweight="bold")


def add_chart(
    figure: Figure, box: Box, title: str, margins: Box = (0.05, 0.055, 0.015, 0.06)
) -> Axes:
    """Draw a card and return axes placed inside it.

    Args:
        figure: Page to draw on.
        box: Position of the card.
        title: Card title.
        margins: Space between card and axes as (left, bottom, right, top).
    """
    add_card(figure, box, title)
    left, bottom, width, height = box
    return figure.add_axes(
        (
            left + margins[0],
            bottom + margins[1],
            width - margins[0] - margins[2],
            height - margins[1] - margins[3],
        )
    )


def add_kpis(figure: Figure, kpis: list[tuple[str, str]], bottom: float = 0.72) -> None:
    """Draw a full-width row of KPI cards from (label, value) pairs."""
    gap = 0.01
    width = (0.96 - gap * (len(kpis) - 1)) / len(kpis)
    for index, (label, value) in enumerate(kpis):
        left = 0.02 + index * (width + gap)
        add_card(figure, (left, bottom, width, 0.13))
        figure.text(left + 0.014, bottom + 0.09, label, fontsize=11, color=MUTED)
        figure.text(left + 0.014, bottom + 0.028, value, fontsize=23, fontweight="bold", color=NAVY)


def horizontal_bars(
    axes: Axes, labels: pd.Series, values: pd.Series, texts: list[str], room: float = 1.35
) -> None:
    """Draw labeled horizontal bars, largest first, with the leader highlighted.

    Args:
        axes: Axes to draw on.
        labels: Bar names.
        values: Bar lengths in descending order.
        texts: Text shown at the end of each bar.
        room: Axis length relative to the longest bar, which leaves space for the text.
    """
    bars = axes.barh(labels, values, color=[NAVY] + [BLUE] * (len(values) - 1), height=0.7)
    axes.bar_label(bars, texts, padding=5, fontsize=9, color=TEXT)
    axes.invert_yaxis()
    axes.set_xlim(0, values.max() * room)
    axes.xaxis.set_visible(False)
    axes.spines[["bottom", "left"]].set_visible(False)
    axes.tick_params(length=0, labelsize=9.5, labelcolor=TEXT)


def month_axis(axes: Axes, months: pd.Series) -> None:
    """Label every third month as ``Jan 17`` and draw horizontal grid lines."""
    labels = pd.to_datetime(months).dt.strftime("%b %y")
    axes.set_xticks(range(0, len(months), 3), labels[::3])
    axes.grid(axis="y")
    axes.tick_params(length=0)


def page_1_executive_overview() -> Figure:
    """Page 1: headline KPIs, revenue trend and year-over-year comparison."""
    figure = new_page(1, "Executive Overview")
    kpi = load("03_executive_kpis").iloc[0]
    add_kpis(
        figure,
        [
            ("Net Revenue", reais(kpi["net_revenue"])),
            ("Total Orders", f"{kpi['orders']:,.0f}"),
            ("Average Order Value", f"R${kpi['avg_order_value']:.2f}"),
            ("On-Time Deliveries", f"{kpi['on_time_pct']:.1f}%"),
            ("Average Review", f"{kpi['avg_review_score']:.2f} / 5"),
        ],
    )

    trend = load("01_revenue_trends")
    axes = add_chart(figure, (0.02, 0.385, 0.96, 0.32), "Monthly net revenue")
    axes.plot(range(len(trend)), trend["revenue"], color=NAVY, linewidth=2.5, marker="o")
    axes.fill_between(range(len(trend)), trend["revenue"], color=LIGHT_BLUE, alpha=0.35)
    peak = trend["revenue"].idxmax()
    axes.annotate(
        f"Black Friday month: {reais(trend['revenue'][peak])}",
        (peak, trend["revenue"][peak]),
        xytext=(-14, 6),
        textcoords="offset points",
        ha="right",
        color=ORANGE,
        fontweight="bold",
    )
    axes.set_ylim(0, 1.4e6)
    axes.set_yticks([0, 4e5, 8e5, 1.2e6])
    axes.yaxis.set_major_formatter(FuncFormatter(lambda value, _: f"R${value / 1e6:.1f}M"))
    month_axis(axes, trend["order_year_month"])

    yoy = load("04_yoy_growth").iloc[:-1]
    axes = add_chart(figure, (0.02, 0.045, 0.475, 0.325), "Net revenue by month: 2018 vs 2017")
    positions = pd.RangeIndex(len(yoy))
    axes.bar(positions - 0.2, yoy["revenue_2017"], width=0.38, color=GREY, label="2017")
    bars = axes.bar(positions + 0.2, yoy["revenue_2018"], width=0.38, color=NAVY, label="2018")
    axes.bar_label(
        bars, [f"+{value:.0f}%" for value in yoy["revenue_yoy_pct"]], fontsize=8.5, padding=2
    )
    axes.set_xticks(positions, ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug"])
    axes.set_ylim(0, 1.5e6)
    axes.set_yticks([0, 5e5, 1e6, 1.5e6])
    axes.yaxis.set_major_formatter(FuncFormatter(lambda value, _: f"R${value / 1e6:.1f}M"))
    axes.legend(frameon=False, ncols=2, loc="upper right", fontsize=9)
    axes.grid(axis="y")
    axes.tick_params(length=0)

    states = load("05_revenue_by_state").head(7)
    axes = add_chart(
        figure,
        (0.505, 0.045, 0.475, 0.325),
        "Net revenue by state (top 7)",
        (0.04, 0.02, 0.015, 0.05),
    )
    texts = [
        f"{reais(v)}  ({s:.1f}%)" for v, s in zip(states["revenue"], states["revenue_share_pct"])
    ]
    horizontal_bars(axes, states["customer_state"], states["revenue"], texts)
    return figure


def page_2_sales_and_products() -> Figure:
    """Page 2: top categories, top sellers, state map and price segments."""
    figure = new_page(2, "Sales & Products")
    categories = load("07_top_categories_by_revenue")
    axes = add_chart(
        figure,
        (0.02, 0.455, 0.475, 0.4),
        "Top 10 categories by product revenue",
        (0.125, 0.015, 0.01, 0.05),
    )
    texts = [
        f"{reais(v)}  ({s:.1f}%)"
        for v, s in zip(categories["product_revenue"], categories["revenue_share_pct"])
    ]
    horizontal_bars(
        axes,
        categories["product_category"].str.replace("_", " "),
        categories["product_revenue"],
        texts,
    )

    sellers = load("02_top_sellers")
    axes = add_chart(
        figure,
        (0.02, 0.045, 0.475, 0.395),
        "Top 10 sellers by product revenue and review score",
        (0.125, 0.015, 0.01, 0.05),
    )
    texts = [
        f"{reais(v)}  (review {r:.2f})"
        for v, r in zip(sellers["product_revenue"], sellers["avg_review_score"])
    ]
    horizontal_bars(
        axes,
        sellers["seller_id"].str[:8] + " (" + sellers["seller_state"] + ")",
        sellers["product_revenue"],
        texts,
        room=1.5,
    )

    zips = pd.read_csv(GEOLOCATION)
    states = load("05_revenue_by_state").merge(
        zips.groupby("state")[["lat", "lng"]].median(), left_on="customer_state", right_index=True
    )
    axes = add_chart(
        figure,
        (0.505, 0.285, 0.475, 0.57),
        "Net revenue by customer state",
        (0.02, 0.015, 0.02, 0.05),
    )
    axes.scatter(zips["lng"], zips["lat"], s=1.5, color="#D5DCE3", linewidths=0)
    axes.scatter(
        states["lng"],
        states["lat"],
        s=states["revenue"] / 1500,
        color=BLUE,
        alpha=0.55,
        edgecolor=NAVY,
    )
    for state in states.head(12).itertuples():
        axes.annotate(
            state.customer_state,
            (state.lng, state.lat),
            ha="center",
            va="center",
            fontsize=9,
            fontweight="bold",
        )
    axes.set_aspect("equal")
    axes.axis("off")

    segments = load("29_price_segments")
    axes = add_chart(
        figure,
        (0.505, 0.045, 0.475, 0.225),
        "Price segments: share of items vs share of revenue",
        (0.085, 0.02, 0.02, 0.055),
    )
    for row, column, color in ((0.2, "item_share_pct", GREY), (-0.2, "revenue_share_pct", NAVY)):
        bars = axes.barh(
            segments.index - row,
            segments[column],
            height=0.38,
            color=color,
            label=column.replace("_share_pct", " share").capitalize(),
        )
        axes.bar_label(bars, fmt="%.0f%%", padding=4, fontsize=9)
    axes.set_yticks(segments.index, ["Budget\n< R$50", "Mid-range\nR$50-149.99", "Premium\nR$150+"])
    axes.invert_yaxis()
    axes.set_xlim(0, 75)
    axes.xaxis.set_visible(False)
    axes.spines[["bottom", "left"]].set_visible(False)
    axes.tick_params(length=0, labelsize=9)
    axes.legend(frameon=False, loc="upper right", fontsize=9)
    return figure


def page_3_customers() -> Figure:
    """Page 3: RFM segments, cohort heatmap and new versus returning orders."""
    figure = new_page(3, "Customers")
    kpi = load("03_executive_kpis").iloc[0]
    bands = load("14_repeat_purchase_behavior")
    repeat = bands[bands["order_band"] != "1 order"]
    monthly = load("25_new_vs_returning")
    add_kpis(
        figure,
        [
            ("Customers", f"{kpi['customers']:,.0f}"),
            ("Repeat Customers", f"{repeat['customer_share_pct'].sum():.1f}%"),
            ("Revenue from Repeat Customers", f"{repeat['revenue_share_pct'].sum():.1f}%"),
            ("Revenue per Customer", f"R${kpi['net_revenue'] / kpi['customers']:.2f}"),
        ],
    )

    segments = load("16_rfm_segmentation")
    axes = add_chart(
        figure,
        (0.02, 0.385, 0.475, 0.32),
        "RFM segments by net revenue",
        (0.115, 0.015, 0.01, 0.05),
    )
    texts = [
        f"{reais(v)}  ({c:,} customers)" for v, c in zip(segments["revenue"], segments["customers"])
    ]
    horizontal_bars(axes, segments["segment"], segments["revenue"], texts, room=1.5)

    axes = add_chart(figure, (0.02, 0.045, 0.475, 0.325), "Orders from new and returning customers")
    positions = range(len(monthly))
    axes.bar(positions, monthly["new_customer_orders"], color=BLUE, label="New")
    axes.bar(
        positions,
        monthly["returning_orders"],
        bottom=monthly["new_customer_orders"],
        color=ORANGE,
        label="Returning",
    )
    axes.set_ylim(0, 8800)
    axes.yaxis.set_major_formatter(FuncFormatter(lambda value, _: f"{value / 1e3:.0f}K"))
    axes.legend(frameon=False, ncols=2, loc="upper left", fontsize=9)
    month_axis(axes, monthly["order_year_month"])

    cohorts = (
        load("13_cohort_retention").set_index("cohort_month").drop(columns="cohort_size").iloc[:-1]
    )
    axes = add_chart(
        figure,
        (0.505, 0.045, 0.475, 0.66),
        "Cohort retention: % ordering again, by months since first order",
        (0.055, 0.05, 0.015, 0.06),
    )
    sns.heatmap(
        cohorts,
        annot=True,
        fmt=".2f",
        cmap="Blues",
        linewidths=0.8,
        cbar=False,
        annot_kws={"size": 8.5},
        xticklabels=[name.removeprefix("m") for name in cohorts.columns],
        ax=axes,
    )
    axes.set(xlabel="Months since first order", ylabel="")
    axes.tick_params(length=0, labelsize=9)
    return figure


def page_4_operations() -> Figure:
    """Page 4: late rate by state and month, payment mix and review impact."""
    figure = new_page(4, "Operations")
    kpi = load("03_executive_kpis").iloc[0]
    states = load("17_delivery_by_state")
    outcomes = load("26_order_status_breakdown")
    failed = outcomes[outcomes["outcome"] == "Failed"]
    add_kpis(
        figure,
        [
            ("On-Time Deliveries", f"{kpi['on_time_pct']:.1f}%"),
            ("Average Delivery Time", f"{kpi['avg_delivery_days']:.1f} days"),
            ("Late Orders", f"{states['late_orders'].sum():,}"),
            ("Failed Orders", f"{failed['orders'].sum() / outcomes['orders'].sum():.2%}"),
        ],
    )

    worst = states[states["delivered_orders"] >= 300].head(12)
    axes = add_chart(
        figure,
        (0.02, 0.385, 0.6, 0.32),
        "Late deliveries by state (at least 300 delivered orders)",
        (0.04, 0.045, 0.015, 0.06),
    )
    average = 100 - kpi["on_time_pct"]
    bars = axes.bar(
        worst["customer_state"],
        worst["late_pct"],
        color=[ORANGE if v > 2 * average else BLUE for v in worst["late_pct"]],
    )
    axes.bar_label(bars, fmt="%.1f%%", padding=3, fontsize=9)
    axes.axhline(
        average, color=NAVY, linestyle="--", linewidth=1.3, label=f"Average {average:.1f}%"
    )
    axes.legend(frameon=False, fontsize=9)
    axes.set_ylim(0, 25)
    axes.yaxis.set_major_formatter(FuncFormatter(lambda value, _: f"{value:.0f}%"))
    axes.grid(axis="y")
    axes.tick_params(length=0)

    payments = load("20_payment_mix")
    axes = add_chart(
        figure, (0.63, 0.385, 0.35, 0.32), "Payment mix by value", (0.01, 0.015, 0.15, 0.05)
    )
    wedges, _ = axes.pie(
        payments["payment_value"],
        colors=[NAVY, BLUE, LIGHT_BLUE, ORANGE],
        startangle=90,
        counterclock=False,
        wedgeprops={"width": 0.42, "edgecolor": "white"},
    )
    labels = [
        f"{name.replace('_', ' ').capitalize()}  {share:.1f}%"
        for name, share in zip(payments["payment_type"], payments["value_share_pct"])
    ]
    axes.legend(
        wedges, labels, frameon=False, loc="center left", bbox_to_anchor=(1.0, 0.5), fontsize=10.5
    )

    trend = load("18_delivery_trend")
    axes = add_chart(figure, (0.02, 0.045, 0.475, 0.325), "Late deliveries by month")
    axes.plot(range(len(trend)), trend["late_pct"], color=ORANGE, linewidth=2.5, marker="o")
    axes.set_ylim(0, 22)
    axes.yaxis.set_major_formatter(FuncFormatter(lambda value, _: f"{value:.0f}%"))
    month_axis(axes, trend["order_year_month"])

    delays = load("22_reviews_by_delay")
    axes = add_chart(
        figure,
        (0.505, 0.045, 0.475, 0.325),
        "Average review score by arrival",
        (0.04, 0.055, 0.015, 0.06),
    )
    bars = axes.bar(
        [
            "8+ days\nearly",
            "1-7 days\nearly",
            "On the\nday",
            "1-3 days\nlate",
            "4-7 days\nlate",
            "8+ days\nlate",
        ],
        delays["avg_review_score"],
        color=[BLUE] * 3 + [ORANGE] * 3,
        width=0.65,
    )
    axes.bar_label(bars, fmt="%.2f", padding=3, fontsize=9.5)
    axes.set_ylim(0, 5)
    axes.grid(axis="y")
    axes.tick_params(length=0)
    return figure


def main() -> None:
    """Render all four pages to ``dashboard/screenshots``."""
    OUTPUT.mkdir(parents=True, exist_ok=True)
    with plt.rc_context(STYLE):
        for page in (
            page_1_executive_overview,
            page_2_sales_and_products,
            page_3_customers,
            page_4_operations,
        ):
            figure = page()
            path = OUTPUT / f"{page.__name__}.png"
            figure.savefig(path, dpi=110)
            plt.close(figure)
            print(f"Saved {path.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
