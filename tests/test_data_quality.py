"""Integration checks on local outputs plus isolated, synthetic edge cases."""
from decimal import Decimal
from pathlib import Path
import sys
import unittest
from zipfile import ZipFile
import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import clean_olist as pipeline


def read(path):
    return pd.read_csv(path, dtype=str, keep_default_na=False, na_values=[""])


def as_cents(series):
    """Independent Decimal reference for the integer pipeline."""
    return series.map(lambda x: None if pd.isna(x) else int(Decimal(x)*100)).astype("Int64")


class Integrity(unittest.TestCase):
    def test_checksum(self):
        self.assertEqual(pipeline.digest(pipeline.ZIP), pipeline.SHA)

    def test_crc(self):
        with ZipFile(pipeline.ZIP) as z:
            self.assertIsNone(z.testzip())

    def test_members(self):
        with ZipFile(pipeline.ZIP) as z:
            self.assertCountEqual(z.namelist(), list(map(pipeline.filename, pipeline.KEYS)))

    def test_reproducibility(self):
        current = pipeline.OUT / "checksums.txt"
        self.assertEqual(current.read_bytes(), (pipeline.OUT / "previous.txt").read_bytes())
        lines = current.read_text().splitlines()
        self.assertEqual(len(lines), 19)
        for line in lines:
            sha, name = line.split("  ")
            self.assertEqual(pipeline.digest(pipeline.ROOT / name), sha, name)


class Quality(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.raw = pipeline.source()
        cls.t = {name: read(pipeline.OUT / (name+".csv"))
                 for name in [*pipeline.KEYS, "order_summary"]}
        cls.o = cls.t["orders"]
        cls.s = cls.t["order_summary"].set_index("order_id")
        cls.g = cls.t["geolocation"]
        cls.dates = cls.o[pipeline.DATES].apply(pd.to_datetime)

    def test_row_counts(self):
        for name, frame in self.raw.items():
            self.assertEqual(len(self.t[name]), 19015 if name=="geolocation" else len(frame))
        self.assertEqual(len(self.s), 99441)

    def test_schema(self):
        for name, raw in self.raw.items():
            if name != "geolocation":
                self.assertTrue(set(raw.columns.str.replace("lenght","length")) <= set(self.t[name]))
        self.assertTrue(set("customer_id customer_unique_id order_status order_purchase_timestamp merchandise_value freight_value order_charge payment_value item_count payment_count review_count average_review_score reconciliation_difference reconciliation_status freight_ratio has_items has_payment has_review is_completed_sales_eligible".split()) <= set(self.s))
        self.assertTrue(set("order_year order_month order_quarter order_day_of_week order_hour order_year_month approval_duration_hours delivery_duration_days estimated_delivery_days delivery_delay_days delivery_status is_delivered is_cancelled is_completed_sales_eligible".split()) <= set(self.o))

    def check_keys(self, composite):
        for name, key in pipeline.KEYS.items():
            if (" " in key) == composite:
                k = self.t[name][key.split()]
                self.assertFalse(k.isna().any().any() or k.duplicated().any(), name)
                if name != "geolocation":
                    pd.testing.assert_frame_equal(k, self.raw[name][key.split()])

    def test_primary_keys(self):
        self.check_keys(False)

    def test_composite_keys(self):
        self.check_keys(True)
        r = self.t["reviews"]
        self.assertEqual(r.review_id.nunique(), 98410)
        self.assertTrue(r.repeated_review_id.eq("True").equals(r.review_id.duplicated(keep=False)))

    def test_foreign_keys(self):
        for name, fields in dict(orders=["customer"], order_items=["order","product","seller"],
                                 payments=["order"], reviews=["order"]).items():
            for role in fields:
                col = role+"_id"
                self.assertTrue(self.t[name][col].isin(self.t[role+"s"][col]).all())

    def test_order_status(self):
        self.assertEqual(set(self.o.order_status), pipeline.STATUS)
        self.assertTrue(self.o.order_status.equals(self.raw["orders"].order_status))
        self.assertTrue(self.o.is_cancelled.eq("True").equals(self.o.order_status.eq("canceled")))

    def test_timestamp_parsing(self):
        for name, cols in dict(orders=pipeline.DATES, reviews=["review_creation_date","review_answer_timestamp"],
                               order_items=["shipping_limit_date"]).items():
            for col in cols:
                dates = pd.to_datetime(self.t[name][col], errors="raise")
                self.assertTrue(dates.equals(pd.to_datetime(self.raw[name][col])))

    def test_sequences(self):
        bad = self.dates.iloc[:, :4].ffill(axis=1).diff(axis=1).lt(pd.Timedelta(0)).any(axis=1)
        self.assertEqual(bad.sum(), 1382)
        self.assertTrue(bad.equals(self.o.invalid_sequence.eq("True")))
        self.assertTrue(self.o.loc[bad, ["delivery_duration_days","approval_duration_hours",
                                        "delivery_delay_days","estimated_delivery_days"]].isna().all().all())
        flagged = read(pipeline.EX / "orders.csv")
        self.assertTrue(self.o.loc[bad,"order_id"].isin(flagged.order_id).all())

    def test_delivery_calendar(self):
        actual, expected = self.dates.iloc[:,3], self.dates.iloc[:,4]
        delta = (actual.dt.normalize()-expected.dt.normalize()).dt.days
        ok = self.o.is_delivered.eq("True") & self.o.invalid_sequence.eq("False")
        self.assertTrue(delta.where(ok).astype("Int64").equals(self.o.delivery_delay_days.astype("Int64")))
        for label, flag in [("Early",delta<0),("Late",delta>0),("On Time",delta==0)]:
            self.assertTrue(self.o.delivery_status.eq(label).equals(ok & flag))

    def test_reviews(self):
        scores = self.t["reviews"].review_score.astype(int)
        self.assertTrue(scores.between(1,5).all())
        mean = scores.groupby(self.t["reviews"].order_id).mean().reindex(self.s.index)
        pd.testing.assert_series_equal(mean, self.s.average_review_score.astype(float), check_names=False)

    def test_values(self):
        for name, col in [("order_items","price"),("order_items","freight_value"),("payments","payment_value")]:
            amounts = as_cents(self.t[name][col])
            self.assertTrue(amounts.notna().all() and amounts.ge(0).all())
            self.assertTrue(amounts.equals(as_cents(self.raw[name][col])))
        p = self.t["payments"]
        self.assertTrue(p.invalid_installments.eq("True").equals(p.payment_installments.astype(int).lt(1)))
        self.assertEqual(p.zero_payment_value.eq("True").sum(), 9)

    def test_categories(self):
        p = self.t["products"]
        tr = self.raw["category_translations"]
        pd.testing.assert_frame_equal(tr,self.t["category_translations"])
        english = p.product_category_name.map(tr.set_index("product_category_name").product_category_name_english)
        self.assertTrue(p.category.equals(english.fillna(p.product_category_name).fillna("Unknown Category")))
        self.assertTrue(p.translation_status.eq("missing").equals(p.product_category_name.isna()))
        self.assertTrue(p.translation_status.eq("translated").equals(english.notna()))
        self.assertEqual(p.translation_status.eq("untranslated").sum(),13)

    def test_prefixes(self):
        for name in ("customers","sellers","geolocation"):
            col = name.rstrip("s")+"_zip_code_prefix"
            self.assertTrue(self.t[name][col].str.fullmatch("[0-9]{5}",na=False).all())
            if name!="geolocation":
                self.assertTrue(self.t[name][col].equals(self.raw[name][col]))

    def test_geo_join(self):
        z = pipeline.Z
        self.assertTrue(self.g[z].is_unique)
        for name, missing in [("customers",278),("sellers",7)]:
            df = self.t[name]
            joined = df.join(self.g.set_index(z),on=name[:-1]+"_zip_code_prefix",validate="many_to_one")
            self.assertEqual(len(joined),len(df))
            self.assertEqual(joined.source_count.isna().sum(),missing)
            self.assertTrue(joined.source_count.isna().equals(df.missing_geolocation.eq("True")))
        self.assertEqual(self.g.source_count.astype(int).sum(),1000163)
        self.assertEqual(self.g.duplicate_count.astype(int).sum(),261831)
        for col in ("city","state"):
            self.assertTrue(self.g[col].isna().equals(self.g[col+"_count"].astype(int).gt(1)))

    def test_summary_key(self):
        self.assertTrue(self.s.index.is_unique)
        self.assertListEqual(list(self.s.index),self.o.order_id.tolist())
        self.assertTrue(self.s.customer_unique_id.equals(self.s.customer_id.map(
            self.raw["customers"].set_index("customer_id").customer_unique_id)))

    def test_no_multiplication(self):
        for table, col in [("order_items","item_count"),("payments","payment_count"),("reviews","review_count")]:
            counts = self.raw[table].order_id.value_counts().reindex(self.s.index,fill_value=0)
            self.assertTrue(self.s[col].astype("int64").equals(counts))

    def check_total(self, table, col, dest):
        raw = self.raw[table]
        expected = as_cents(raw[col]).groupby(raw.order_id).sum().reindex(self.s.index)
        self.assertTrue(expected.equals(as_cents(self.s[dest])))

    def test_merchandise(self):
        self.check_total("order_items","price","merchandise_value")
        self.assertEqual(as_cents(self.s.loc[self.s.order_status=="delivered","merchandise_value"]).sum(),1322149811)

    def test_freight(self):
        self.check_total("order_items","freight_value","freight_value")

    def test_payments(self):
        self.check_total("payments","payment_value","payment_value")

    def test_eligibility(self):
        expected = self.raw["orders"].order_status.eq("delivered")
        self.assertTrue(self.o.is_delivered.eq("True").equals(expected))
        for frame in [self.o,self.s]:
            self.assertTrue(frame.is_completed_sales_eligible.eq("True").reset_index(drop=True).equals(expected))

    def test_presence(self):
        for col, flag, value in [("item_count","has_items","merchandise_value"),
                                  ("payment_count","has_payment","payment_value"),
                                  ("review_count","has_review","average_review_score")]:
            present = self.s[col].astype(int).gt(0)
            self.assertTrue(present.equals(self.s[flag].eq("True")))
            self.assertTrue(present.equals(self.s[value].notna()))

    def test_reconciliation(self):
        s = self.s
        charge = as_cents(s.merchandise_value)+as_cents(s.freight_value)
        paid = as_cents(s.payment_value)
        diff = paid-charge
        self.assertTrue(charge.equals(as_cents(s.order_charge)))
        self.assertTrue(diff.equals(as_cents(s.reconciliation_difference)))
        for label, mask in [("matched",diff.abs()<=1),("mismatched",diff.abs()>1),
                            ("missing_items",charge.isna()),("missing_payment",paid.isna())]:
            self.assertTrue(s.reconciliation_status.eq(label).equals(mask.fillna(False).astype(bool)))


class Synthetic(unittest.TestCase):
    """These fixture rows never enter project data."""

    def test_cents(self):
        amounts = pipeline.cents(pd.Series(["0","1.2","-0.01","9.009","bad",None]))
        self.assertEqual(amounts[:3].tolist(),[0,120,-1])
        self.assertTrue(amounts[3:].isna().all())

    def test_tolerance(self):
        f = pd.DataFrame(dict(reconciliation_difference=[-2,-1,0,1,2],has_items=True,has_payment=True))
        self.assertEqual(pipeline.classify(f).tolist(),["mismatched","matched","matched","matched","mismatched"])

    def test_coordinates(self):
        f = pd.DataFrame({pipeline.Z:["00123"]*4,"geolocation_lat":["1","1","3","91"],
                          "geolocation_lng":["2","2","4","6"],"geolocation_city":["a","a","b","b"],
                          "geolocation_state":["AA"]*4})
        g = pipeline.geography(f).iloc[0]
        self.assertEqual((g.latitude,g.longitude,g.invalid_count,g.duplicate_count),(2,3,1,1))
        self.assertTrue(pd.isna(g.city))


if __name__ == "__main__":
    unittest.main()
