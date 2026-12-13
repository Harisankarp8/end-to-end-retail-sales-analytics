"""Run only against the guarded retail instance after provisioning and loading."""
import sys
import json
import unittest
from pathlib import Path

sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"scripts"))
from retail_db import connect, LOCAL, inspect_files, COUNTS
from load_database import query, check_financials, validate_rows, validate_snapshot
from validate_database import inventory, dimensions, facts, permissions


class DatabaseQuality(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.spec = inspect_files()
        cls.etl = connect("retail_etl")
        cls.addClassCleanup(cls.etl.close)
        cls.reader = connect("retail_reader")
        cls.addClassCleanup(cls.reader.close)

    def test_target_and_catalog(self):
        version,encoding,port,size,*counts = inventory(self.etl)
        self.assertTrue(version.startswith("18.") and size>0)
        self.assertEqual((encoding,port,counts),("UTF8",5433,[10,8,12,9]))

    def test_staging_keys_and_nulls(self):
        validate_rows(self.etl,"staging",self.spec)

    def test_core_and_staging_equal(self):
        self.assertEqual(len(validate_snapshot(self.etl,self.spec)["counts"]),10)

    def test_money(self):
        self.assertEqual(check_financials(self.etl,"core"),check_financials(self.etl,"staging"))

    def test_foreign_keys(self):
        for child,parent,key in [("orders","customers","customer_id"),("order_items","products","product_id"),
                                 ("order_items","sellers","seller_id"),("order_summary","customers","customer_id"),
                                 *[(c,"orders","order_id") for c in ("order_items","payments","reviews","order_summary")]]:
            self.assertEqual(self.etl.execute(f"SELECT count(*) FROM core.{child} c LEFT JOIN core.{parent} p USING({key}) WHERE p.{key} IS NULL").fetchone()[0],0)

    def test_reconciliation_flags(self):
        self.assertEqual(query(self.etl,"integrity")[0],(0,0,0,0))

    def test_unmatched_records(self):
        self.assertEqual(self.etl.execute("""SELECT
           (SELECT count(*) FROM core.products WHERE translation_status='missing'),
           (SELECT count(*) FROM core.products WHERE translation_status='untranslated'),
           (SELECT count(*) FROM core.customers WHERE missing_geolocation),
           (SELECT count(*) FROM core.sellers WHERE missing_geolocation),
           (SELECT count(*) FROM core.orders WHERE invalid_sequence)""").fetchone(),(610,13,278,7,1382))

    def test_analytics_keys_and_calendar(self):
        dimensions(self.reader)

    def test_independent_facts(self):
        facts(self.reader)

    def test_reader_isolation(self):
        permissions(self.reader,True)

    def test_etl_isolation(self):
        permissions(self.etl,False)

    def test_repeat_run(self):
        logs = [json.loads(line) for line in (LOCAL/"etl.jsonl").read_text().splitlines()]
        a,b = logs[-2:]
        self.assertEqual((a["status"],b["status"],b["mode"],b["rows_inserted"]),("pass","pass","verify-only",0))
        self.assertEqual(a["counts"],b["counts"])
        self.assertEqual(sum(c for _,_,c in b["counts"]),sum(COUNTS.values()))


if __name__=="__main__":
    unittest.main()
