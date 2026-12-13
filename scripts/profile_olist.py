"""Read the unmodified Kaggle ZIP and write aggregate diagnostics only."""
from pathlib import Path
from zipfile import ZipFile
import hashlib
import pandas as pd

root = Path(__file__).resolve().parents[1]
archive = root / "data/raw/olist.zip"
keys = dict(customers="customer_id", orders="order_id", products="product_id",
            sellers="seller_id", order_items="order_id order_item_id",
            order_payments="order_id payment_sequential", order_reviews="review_id order_id",
            geolocation="geolocation_zip_code_prefix",
            product_category_name_translation="product_category_name")
tables = {}
summary = []
fields = []
with ZipFile(archive) as z:
    if len(z.namelist()) != len(keys) or z.testzip() is not None:
        raise ValueError("Unexpected archive contents or failed CRC")
    for name, key in keys.items():
        file = (name if name.startswith("product_") else f"olist_{name}_dataset") + ".csv"
        with z.open(file) as f:
            df = pd.read_csv(f, dtype=str, keep_default_na=False, na_values=[""])
        tables[name] = df
        k = df[key.split()]
        summary.append(f"| {name} | {len(df):,} | {len(df.columns)} | {df.duplicated().sum():,} | {key} | {k.duplicated().sum():,} | {k.isna().any(axis=1).sum()} |")
        for col, s in df.items():
            fields.append([name, col, len(s), s.isna().sum(), s.nunique()])
pd.DataFrame(fields, columns=["table","field","rows","empty","distinct_nonempty"]).to_csv(
    root / "docs/fields.csv", index=False)

o, c, i, p, r = [tables[t] for t in ("orders","customers","order_items","order_payments","order_reviews")]
dates = pd.to_datetime(o.order_purchase_timestamp, errors="coerce")
lines = ["# Olist source profile", "",
         "Source: [Olist on Kaggle](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) · [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/)",
         "", "Unmodified ZIP, all nine CSVs passed CRC checks. SHA-256 `" + hashlib.sha256(archive.read_bytes()).hexdigest() + "`.",
         "", f"Purchases span {dates.min()} through {dates.max()} with {dates.isna().sum()} missing or invalid timestamps. All statuses included.",
         "", f"{c.customer_unique_id.nunique():,} distinct customer identities. Use customer_unique_id for repeat purchases.",
         "", "## Table grain", "", "Repeats count occurrences after the first. ZIP prefixes are grouping fields, not unique keys. Empty CSV fields count as missing. IDs and postal codes remain text.",
         "", "| Table | Rows | Fields | Exact repeats | Tested fields | Key repeats | Incomplete keys |",
         "|---|---:|---:|---:|---|---:|---:|", *summary, "", "## Relationship checks", "",
         "| Child | Parent | Field | Blank | Nonblank unmatched rows |", "|---|---|---|---:|---:|"]
for child, parent, col in [
    ("orders","customers","customer_id"), ("order_items","products","product_id"),
    ("order_items","sellers","seller_id"), ("products","product_category_name_translation","product_category_name"),
    *[(t,"orders","order_id") for t in ("order_items","order_payments","order_reviews")]]:
    s = tables[child][col]
    lines.append(f"| {child} | {parent} | {col} | {s.isna().sum()} | {(s.notna() & ~s.isin(tables[parent][col])).sum()} |")
lines += ["", "## Order coverage", ""]
for label, frame in [("items",i),("payments",p),("reviews",r)]:
    counts = frame.order_id.value_counts().reindex(o.order_id, fill_value=0)
    lines.append(f"- {label}: {(counts==0).sum():,} orders with no rows, {(counts>1).sum():,} with multiple rows.")
extra = i.order_id.map(p.order_id.value_counts()).fillna(1).sub(1).sum()
lines += ["", f"Joining payments directly onto items with a left join adds {int(extra):,} item rows. Aggregate each side to order level before reconciling totals.",
          "", "## Order statuses", "", *[f"- {k}: {v:,}" for k,v in o.order_status.value_counts().items()]]
report = "\n".join(lines) + "\n"
(root / "docs/profile.md").write_text(report, encoding="utf-8")
print(report.replace("·","-"))
