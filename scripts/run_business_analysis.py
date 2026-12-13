"""Export the numbered SQL queries in one read-only PostgreSQL snapshot."""
import argparse
import csv
from decimal import Decimal
import re
from retail_db import ROOT, connect

OUT = ROOT / "outputs/sql"


def run(check_only, retry):
    with connect("retail_reader") as db, db.transaction():
        db.execute("SET TRANSACTION ISOLATION LEVEL REPEATABLE READ, READ ONLY")
        db.execute("SET LOCAL search_path = pg_catalog, analytics")
        controls = db.execute("""SELECT count(*), count(*) FILTER (WHERE is_completed_sales_eligible),
            (SELECT count(*) FROM fact_sales),
            (SELECT sum(merchandise_value) FROM fact_sales WHERE is_completed_sales_eligible)
            FROM fact_orders""").fetchone()
        print("Orders, delivered, items, delivered BRL:", *controls)
        if controls != (99441, 96478, 112650, Decimal("13221498.11")):
            raise SystemExit("Reference mismatch. Stopped before exports.")
        if check_only:
            return
        jobs = []
        for path in sorted((ROOT/"sql").glob("*.sql")):
            parts = re.split(r"^-- Q(\d\d) ",path.read_text(encoding="utf8"),flags=re.M)
            for key, body in zip(parts[1::2],parts[2::2]):
                jobs.append((key,path.name,body.split("\n",1)[1]))
        if [int(job[0]) for job in jobs] != list(range(1,41)):
            raise SystemExit("Expected Q01 through Q40 in order.")
        OUT.mkdir(exist_ok=True,parents=True)
        previous = {}
        if retry:
            with (OUT/"execution.csv").open(encoding="utf8") as old:
                previous = {row[0]:row for row in list(csv.reader(old))[1:]}
        failures = 0
        with (OUT/"execution.csv").open("w",newline="",encoding="utf8") as log:
            audit = csv.writer(log)
            audit.writerow(["query","file","status","rows","error"])
            for key, name, statement in jobs:
                target = OUT/f"Q{key}.csv"
                if key in previous and previous[key][2]=="PASS" and target.exists():
                    audit.writerow(previous[key])
                    continue
                tmp = target.with_suffix(".tmp")
                try:
                    with db.transaction(), tmp.open("w",newline="",encoding="utf8") as f:
                        cursor = db.execute(statement)
                        writer = csv.writer(f)
                        writer.writerow([c.name for c in cursor.description])
                        writer.writerows(cursor)
                        size = cursor.rowcount
                    tmp.replace(target)
                    audit.writerow([key,name,"PASS",size,""])
                except Exception as err:
                    failures += 1
                    reason = f"{type(err).__name__} {getattr(err,'sqlstate','')}"
                    audit.writerow([key,name,"FAIL",0,reason])
                    print(key,reason)
                log.flush()
        print("Passed:",len(jobs)-failures,"Failed:",failures)
        if failures:
            raise SystemExit(1)


if __name__=="__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--check-only",action="store_true")
    try:
        parser.add_argument("--retry-failed",action="store_true")
        args = parser.parse_args()
        run(args.check_only,args.retry_failed)
    except Exception as exc:
        raise SystemExit(type(exc).__name__) from None
