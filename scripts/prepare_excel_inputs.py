"""Prepare private, slim Excel inputs from verified local files. No database connection."""
import pandas as pd
from retail_db import ROOT, DATA, verify_files

DEST = ROOT / "outputs/excel_inputs"


def read(name, fields):
    return pd.read_csv(DATA / (name + ".csv"), usecols=fields.split(), dtype=str)


def aggregate(n):
    return pd.read_csv(ROOT / f"outputs/sql/Q{n:02}.csv")


def save(frame, name):
    frame.to_csv(DEST / (name + ".csv"), index=False, encoding="utf-8")


def main():
    verify_files()
    DEST.mkdir(parents=True, exist_ok=True)
    orders = read("orders", "order_id customer_id order_purchase_timestamp order_status delivery_status delivery_duration_days")
    totals = read("order_summary", "order_id customer_unique_id merchandise_value average_review_score freight_value")
    addresses = read("customers", "customer_id customer_state")
    orders = orders.merge(totals, validate="1:1").merge(addresses, validate="1:1")
    assert len(orders) == 99441
    orders["Purchase"] = orders.order_purchase_timestamp.str[:10]
    delivered = orders[orders.order_status.eq("delivered")]
    assert len(delivered) == 96478
    slim = orders[["Purchase","customer_state","order_status","merchandise_value","delivery_status",
                   "delivery_duration_days","average_review_score","freight_value"]].copy()
    slim.columns = ["Purchase","State","Status","Amount","Timing","Days","Score","Freight"]
    save(slim, "Orders")
    frequency = delivered.groupby("customer_unique_id").size()
    assert frequency.sum() == len(delivered)
    save(frequency.value_counts().sort_index().rename_axis("Frequency").reset_index(name="Buyers"),"Frequency")

    items = read("order_items","order_id order_item_id product_id seller_id price freight_value")
    products = read("products","product_id category")
    items = items.merge(products, validate="m:1").merge(orders[["order_id","order_status"]],validate="m:1")
    assert len(items)==112650
    for col in ["price","freight_value"]:
        items[col]=(pd.to_numeric(items[col])*100).round().astype("int64")
    done = items[items.order_status=="delivered"]
    product = done.groupby("category").agg(Items=("price","size"),Orders=("order_id","nunique"),
                                             Sales=("price","sum"),Freight=("freight_value","sum"))
    product[["Sales","Freight"]] = product[["Sales","Freight"]]/100
    save(product.sort_values("Sales",ascending=False).rename_axis("Category").reset_index(),"Categories")
    save(items.groupby("order_status").size().rename_axis("Status").reset_index(name="Lines"),"Lines")
    sellers = done.groupby("seller_id").agg(Items=("price","size"),Orders=("order_id","nunique"),Sales=("price","sum"))
    sellers["Sales"] = sellers.Sales/100
    ratings = aggregate(30).set_index("seller_id")
    assert ratings.rated_orders.min()>=30
    sellers = sellers.join(ratings[["rated_orders","mean_score"]],validate="1:1").sort_values("Sales",ascending=False)
    sellers["Seller"] = ["S-"+k[:10] for k in sellers.index]
    assert sellers.Seller.is_unique
    save(sellers[["Seller","Items","Orders","Sales","rated_orders","mean_score"]],"Sellers")
    cohort = aggregate(17)
    save(cohort[cohort.month_number==1][["cohort","acquired","active"]],"Cohorts")
    for name in DEST.glob("*.csv"):
        print(name.stem, len(pd.read_csv(name)))


if __name__ == "__main__":
    main()
