"""Stage 3. Read the pinned Olist release and build local CSVs."""
import hashlib
import logging
from pathlib import Path
from zipfile import ZipFile
from typing import Dict
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
ZIP = ROOT / "data/raw/olist.zip"
SHA = "967e41e04fc306fe604e2a693f488995a8b41e5047418f8a5c8e4abd6deca784"
OUT = ROOT / "data/processed"
EX = ROOT / "data/exceptions"
DOC = ROOT / "docs"
NAMES = {"payments": "order_payments", "reviews": "order_reviews",
         "category_translations": "product_category_name_translation"}
KEYS = dict(orders="order_id", customers="customer_id", products="product_id",
            sellers="seller_id", order_items="order_id order_item_id",
            payments="order_id payment_sequential", reviews="review_id order_id",
            geolocation="geolocation_zip_code_prefix",
            category_translations="product_category_name")
STATUS = set("approved canceled created delivered invoiced processing shipped unavailable".split())
DATES = "order_purchase_timestamp order_approved_at order_delivered_carrier_date order_delivered_customer_date order_estimated_delivery_date".split()
Z = "geolocation_zip_code_prefix"
Tables = Dict[str, pd.DataFrame]


def digest(path: Path) -> str:
    """Return the file's SHA-256 fingerprint."""
    return hashlib.sha256(path.read_bytes()).hexdigest()


def require(ok: bool, message: str) -> None:
    """Stop on a structural error even under optimized Python."""
    if not ok:
        raise ValueError(message)


def filename(table: str) -> str:
    """Map a processed table to the vendor's file name."""
    name = NAMES.get(table, table)
    return name + ".csv" if table == "category_translations" else f"olist_{name}_dataset.csv"


def source() -> Tables:
    """Check the complete source before writing any outputs."""
    require(digest(ZIP) == SHA, "Unexpected archive checksum")
    fields = pd.read_csv(DOC / "fields.csv")
    profile = (DOC / "profile.md").read_text(encoding="utf-8")
    tables = {}
    with ZipFile(ZIP) as z:
        require(sorted(z.namelist()) == sorted(map(filename, KEYS)), "Unexpected CSV list")
        require(z.testzip() is None, "ZIP CRC failure")
        for name, key in KEYS.items():
            raw = NAMES.get(name, name)
            spec = fields[fields.table == raw]
            with z.open(filename(name)) as stream:
                df = pd.read_csv(stream, dtype=str, keep_default_na=False, na_values=[""])
            require(list(df) == list(spec.field) and spec.rows.eq(len(df)).all()
                    and f"| {raw} | {len(df):,} | {len(df.columns)} |" in profile, name)
            if name != "geolocation":
                k = df[key.split()]
                require(not k.isna().any().any() and not k.duplicated().any(), key)
            logging.info("%s verified: %d rows", name, len(df))
            tables[name] = df
    return tables


def parse_dates(df: pd.DataFrame, cols: list) -> None:
    """Keep missing dates null and mark malformed nonempty inputs."""
    df["invalid_timestamp"] = False
    for col in cols:
        parsed = pd.to_datetime(df[col], format="%Y-%m-%d %H:%M:%S", errors="coerce")
        df["invalid_timestamp"] |= df[col].notna() & parsed.isna()
        df[col] = parsed


def orders(df: pd.DataFrame) -> None:
    """Calculate features using purchase time and conservative sequence checks."""
    require(df.order_status.isin(STATUS).all(), "Unrecognized status")
    parse_dates(df, DATES)
    buy, approval, carrier, actual, estimate = [df[c] for c in DATES]
    df["is_delivered"] = df.order_status.eq("delivered")
    df["is_cancelled"] = df.order_status.eq("canceled")
    df["is_completed_sales_eligible"] = df.is_delivered
    df["order_year"] = buy.dt.year
    df["order_month"] = buy.dt.month
    df["order_quarter"] = buy.dt.quarter
    df["order_day_of_week"] = buy.dt.day_name()
    df["order_hour"] = buy.dt.hour
    df["order_year_month"] = buy.dt.strftime("%Y-%m")
    df["approval_before_purchase"] = approval < buy
    df["carrier_before_purchase"] = carrier < buy
    df["carrier_before_approval"] = carrier < approval
    df["delivery_before_purchase"] = actual < buy
    df["delivery_before_approval"] = actual < approval
    df["delivery_before_carrier"] = actual < carrier
    df["estimate_before_purchase"] = estimate.dt.normalize() < buy.dt.normalize()
    bad = df.filter(like="_before_").any(axis=1)
    df["invalid_sequence"] = bad
    df["approval_duration_hours"] = ((approval-buy).dt.total_seconds()/3600).mask(bad)
    df["delivery_duration_days"] = ((actual-buy).dt.total_seconds()/86400).where(df.is_delivered & ~bad)
    df["estimated_delivery_days"] = (estimate.dt.normalize()-buy.dt.normalize()).dt.days.mask(bad)
    delay = (actual.dt.normalize()-estimate.dt.normalize()).dt.days
    delay = delay.where(df.is_delivered & ~bad & buy.notna())
    df["delivery_delay_days"] = delay.astype("Int64")
    df["delivery_status"] = "Unknown"
    df.loc[~df.is_delivered, "delivery_status"] = "Not Applicable"
    for mask, label in [(delay < 0, "Early"), (delay == 0, "On Time"), (delay > 0, "Late")]:
        df.loc[mask, "delivery_status"] = label


def geography(raw: pd.DataFrame) -> pd.DataFrame:
    """Deduplicate observations before medians. Never choose a majority label."""
    require(raw[Z].str.fullmatch(r"[0-9]{5}").all(), "Invalid prefix")
    dup = raw.duplicated()
    groups = raw.groupby(Z)
    geo = groups.size().to_frame("source_count")
    geo["duplicate_count"] = dup.groupby(raw[Z]).sum()
    unique = raw.loc[~dup].copy()
    lat, lon = [pd.to_numeric(unique[c], errors="coerce") for c in ("geolocation_lat", "geolocation_lng")]
    valid = lat.between(-90, 90) & lon.between(-180, 180)
    unique["latitude"] = lat.where(valid)
    unique["longitude"] = lon.where(valid)
    by_zip = unique.groupby(Z)
    geo["valid_count"] = by_zip.latitude.count()
    geo["invalid_count"] = by_zip.size()-geo.valid_count
    geo[["latitude", "longitude"]] = by_zip[["latitude", "longitude"]].median()
    for col in ("city", "state"):
        labels = by_zip["geolocation_"+col]
        count = labels.nunique()
        geo[col+"_count"] = count
        geo[col+"_conflict"] = count > 1
        geo[col] = labels.first().where(count == 1)
    return geo.reset_index()


def cents(values: pd.Series) -> pd.Series:
    """Parse decimal text directly into nullable integer centavos."""
    parts = values.str.extract(r"^(-?[0-9]+)(?:\.([0-9]{1,2}))?$")
    return (parts[0] + parts[1].fillna("").str.ljust(2, "0")).astype("Int64")


def money(s: pd.Series) -> pd.Series:
    """Format integer cents without converting to binary floats."""
    return s.map(lambda n: None if pd.isna(n) else
                 ("-" if n < 0 else "") + f"{abs(int(n))//100}.{abs(int(n))%100:02}")


def classify(df: pd.DataFrame) -> pd.Series:
    """Apply inclusive one-cent tolerance, prioritizing absent records."""
    diff = df.reconciliation_difference
    result = pd.Series("invalid_amount", index=df.index)
    result.loc[diff.abs() <= 1] = "matched"
    result.loc[diff.abs() > 1] = "mismatched"
    result.loc[~df.has_payment] = "missing_payment"
    result.loc[~df.has_items] = "missing_items"
    result.loc[~df.has_items & ~df.has_payment] = "missing_both"
    return result


def summary(t: Tables) -> pd.DataFrame:
    """Aggregate each child independently. A partial sum is not a complete charge."""
    base = t["orders"][["order_id", "customer_id", "order_status", DATES[0],
                        "is_completed_sales_eligible"]].copy()
    base["customer_unique_id"] = base.customer_id.map(t["customers"].set_index("customer_id").customer_unique_id)
    s = base.set_index("order_id")
    for name, label, cols in [("order_items", "item", ["price","freight_value"]),
                              ("payments", "payment", ["payment_value"]), ("reviews", "review", [])]:
        g = t[name].groupby("order_id")
        counts = g.size()
        s[label+"_count"] = counts.reindex(s.index, fill_value=0)
        s["has_"+("items" if label == "item" else label)] = s[label+"_count"].gt(0)
        for col in cols:
            s[col] = g[col].sum().where(g[col].count().eq(counts))
    s["average_review_score"] = t["reviews"].groupby("order_id").review_score.mean()
    s = s.rename(columns={"price":"merchandise_value"})
    s["order_charge"] = s.merchandise_value + s.freight_value
    s["reconciliation_difference"] = s.payment_value - s.order_charge
    s["reconciliation_status"] = classify(s)
    s["freight_ratio"] = s.freight_value / s.merchandise_value.replace(0, pd.NA)
    return s.reset_index()

MONEY = ["price","freight_value","payment_value","merchandise_value","order_charge","reconciliation_difference"]


def transform(t: Tables) -> None:
    """Clean in memory while preserving source grain except for geography."""
    orders(t["orders"])
    geo = t["geolocation"] = geography(t["geolocation"])
    for role in ("customer", "seller"):
        frame = t[role+"s"]
        prefix = frame[role+"_zip_code_prefix"]
        require(prefix.str.fullmatch("[0-9]{5}", na=False).all(), role)
        frame["missing_geolocation"] = ~prefix.isin(geo[Z])
        for field in ("city","state"):
            col = role+"_"+field
            frame[col+"_raw"] = frame[col]
            clean = frame[col].str.strip().str.replace(r"\s+", " ", regex=True)
            frame[col] = clean.str.upper() if field == "state" else clean.str.lower()

    items, pay, reviews = t["order_items"], t["payments"], t["reviews"]
    for child, parent, key in [(t["orders"], t["customers"], "customer_id"),
                               (items, t["products"], "product_id"), (items, t["sellers"], "seller_id")]:
        require(child[key].isin(parent[key]).all(), key)
    for child in (items, pay, reviews):
        require(child.order_id.isin(t["orders"].order_id).all(), "Unknown order")
    parse_dates(items, ["shipping_limit_date"])
    for frame, fields in [(items, ["price","freight_value"]), (pay, ["payment_value"])]:
        for field in fields:
            frame[field] = cents(frame[field])
            frame["invalid_"+field] = frame[field].isna() | frame[field].lt(0)
            frame["zero_"+field] = frame[field].eq(0).fillna(False)
    pay["payment_type"] = pay.payment_type.str.strip().str.lower()
    pay["payment_installments"] = pd.to_numeric(pay.payment_installments, errors="coerce").astype("Int64")
    pay["invalid_installments"] = pay.payment_installments.lt(1).fillna(True)
    pay["undefined_type"] = pay.payment_type.isna() | pay.payment_type.eq("not_defined")

    parse_dates(reviews, ["review_creation_date","review_answer_timestamp"])
    reviews["answer_before_creation"] = reviews.review_answer_timestamp < reviews.review_creation_date
    reviews["repeated_review_id"] = reviews.review_id.duplicated(keep=False)
    reviews["review_score"] = pd.to_numeric(reviews.review_score, errors="coerce")
    reviews["invalid_score"] = ~reviews.review_score.isin(range(1,6))
    reviews["review_score"] = reviews.review_score.mask(reviews.invalid_score).astype("Int64")

    prod = t["products"]
    prod.columns = prod.columns.str.replace("lenght","length",regex=False)
    attrs = list(prod.columns[2:])
    for col in attrs:
        prod[col] = pd.to_numeric(prod[col], errors="coerce").astype("Int64")
    prod["missing_attribute"] = prod[attrs].isna().any(axis=1)
    prod["invalid_attribute"] = (prod[attrs].lt(0).any(axis=1) |
                                 prod[attrs[3:]].eq(0).any(axis=1))
    lookup = t["category_translations"].set_index("product_category_name")
    translation = prod.product_category_name.map(lookup.product_category_name_english)
    prod["category"] = translation.fillna(prod.product_category_name).fillna("Unknown Category")
    prod["translation_status"] = "translated"
    prod.loc[translation.isna(), "translation_status"] = "untranslated"
    prod.loc[prod.product_category_name.isna(), "translation_status"] = "missing"
    t["order_summary"] = summary(t)


def exceptions(t: Tables) -> Tables:
    """Select traceable local exceptions without copying free-text reviews."""
    o, s, g = t["orders"], t["order_summary"], t["geolocation"]
    failures = {
        "orders": o.invalid_timestamp | o.invalid_sequence | (o.is_delivered & o[DATES].isna().any(axis=1))
                  | (~o.is_delivered & o[DATES[3]].notna()),
        "order_summary": (s.reconciliation_difference.ne(0).fillna(True) |
                          ~s.has_review | (s.review_count > 1)),
        "geolocation": g.city_conflict | g.state_conflict | g.invalid_count.gt(0) | g.duplicate_count.gt(0),
        "products": t["products"].translation_status.ne("translated"),
        "payments": t["payments"].zero_payment_value | t["payments"].undefined_type,
        "order_items": t["order_items"].zero_price,
    }
    result = {}
    for name, df in t.items():
        if name == "category_translations":
            continue
        mask = df.filter(regex="^(invalid_|missing_|answer_before_|repeated_)").any(axis=1)
        selected = df.loc[mask | failures.get(name, False)]
        result[name] = selected.drop(columns=list(df.filter(like="review_comment")))
    return result


def main() -> None:
    """Write deterministic CSVs and retain evidence of the last two runs."""
    t = source()
    transform(t)
    require(len(t["order_summary"]) == len(t["orders"]), "Order multiplication")
    hashes = {}
    for folder, frames in [(OUT, t), (EX, exceptions(t))]:
        folder.mkdir(exist_ok=True)
        for name, df in frames.items():
            path = folder / (name+".csv")
            export = df.copy()
            for col in set(MONEY).intersection(df):
                export[col] = money(df[col])
            export.to_csv(path, index=False, encoding="utf-8", lineterminator="\n",
                          date_format="%Y-%m-%d %H:%M:%S", float_format="%.10f")
            hashes[path.relative_to(ROOT).as_posix()] = digest(path)
            logging.info("%s: %d", path.name, len(df))
    require(digest(ZIP) == SHA, "Source changed during processing")
    manifest = OUT / "checksums.txt"
    if manifest.exists():
        (OUT / "previous.txt").write_bytes(manifest.read_bytes())
    manifest.write_text("".join(f"{v}  {k}\n" for k,v in sorted(hashes.items())), encoding="ascii")


if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO, format="%(levelname)s %(message)s")
    try:
        main()
    except Exception:
        logging.exception("Cleaning stopped")
        raise
