"""Transactional fixed-release COPY loader. An existing verified snapshot is a no-op."""
from datetime import datetime, timezone
from decimal import Decimal
import json
import time
from retail_db import DATA, LOCAL, SQL, KEYS, COUNTS, check, connect, inspect_files, verify_files

REFERENCE = {
    "all": [99441,"13591643.70","2251909.54","15843553.24","16008872.12",98362,303,775,1],
    "delivered": [96478,"13221498.11","2198275.64","15419773.75","15422461.77",96178,299,0,1],
}


def query(conn, name):
    return conn.execute((SQL/"validation"/("validate_"+name+".sql")).read_text()).fetchall()


def check_financials(conn, layer):
    """The constants are assertions only. SQL calculates all measures."""
    sql = (SQL/"validation/validate_financials.sql").read_text().replace("core.",layer+".")
    actual = {}
    for scope,*values in conn.execute(sql):
        actual[scope] = [str(x) if isinstance(x,Decimal) else x for x in values]
    check(actual==REFERENCE, "financial totals "+layer)
    return actual


def validate_rows(conn, layer, spec):
    """Validate PKs and each column's empty field count, including optional timestamps."""
    for table, columns in spec.items():
        fields = ", ".join(f"count(*) - count({col})" for col in columns)
        keys = KEYS[table].replace(" ",",")
        row = conn.execute(f"SELECT count(*),count(distinct ({keys})),{fields} FROM {layer}.{table}").fetchone()
        check(list(row)==[COUNTS[table],COUNTS[table],*columns.values()],layer+"."+table)


def validate_snapshot(conn, spec):
    counts = query(conn,"counts")
    check({name:n for name,m,n in counts if m==n}==COUNTS,"layer counts")
    validate_rows(conn,"core",spec)
    for table in KEYS:
        # A unique key and equal counts make a one-way difference sufficient.
        diff = conn.execute(f"SELECT EXISTS (SELECT * FROM staging.{table} EXCEPT SELECT * FROM core.{table})").fetchone()[0]
        check(not diff,"row difference "+table)
    errors = query(conn,"integrity")[0]
    check(not any(errors),"order or lookup reconciliation")
    return dict(counts=counts,errors=errors,financials=check_financials(conn,"core"))


def load():
    LOCAL.mkdir(exist_ok=True)
    start = time.perf_counter()
    record = dict(utc=datetime.now(timezone.utc).isoformat(),status="failed",rows_inserted=0)
    phase = "files"
    try:
        spec = inspect_files()
        phase = "target"
        with connect("retail_etl") as conn, conn.transaction():
            conn.execute("SELECT pg_advisory_xact_lock(5433,404)")
            conn.execute("SET LOCAL lock_timeout='10s'")
            existing = query(conn,"counts")
            empty = all(a==b==0 for _,a,b in existing)
            check(empty or all(a==b==COUNTS[t] for t,a,b in existing),"partial state")
            record["mode"] = "initial" if empty else "verify-only"
            if empty:
                for table in KEYS:
                    phase = "copy "+table
                    with conn.cursor() as cur, (DATA/(table+".csv")).open("rb") as source:
                        with cur.copy(f"COPY staging.{table} FROM STDIN WITH (FORMAT csv, HEADER MATCH, ENCODING 'UTF8')") as stream:
                            for block in iter(lambda:source.read(1048576),b""):
                                stream.write(block)
                    print(json.dumps({"staged":table,"expected":COUNTS[table]}),flush=True)
            phase = "staging controls"
            validate_rows(conn,"staging",spec)
            check_financials(conn,"staging")
            if empty:
                for table in KEYS:
                    phase = "promote "+table
                    result = conn.execute(f"INSERT INTO core.{table} SELECT * FROM staging.{table}")
                    check(result.rowcount==COUNTS[table],table)
            phase = "core controls"
            record.update(validate_snapshot(conn,spec))
            verify_files()
            if empty:
                phase = "calendar and analyze"
                conn.execute("CALL staging.finish_load()")
            phase = "commit"
        record.update(status="pass",rows_inserted=sum(COUNTS.values()) if empty else 0)
    except Exception as exc:
        record.update(phase=phase,error=type(exc).__name__,sqlstate=getattr(exc,"sqlstate",None))
    record["seconds"] = round(time.perf_counter()-start,3)
    with (LOCAL/"etl.jsonl").open("a",encoding="utf8") as log:
        log.write(json.dumps(record)+"\n")
    print(json.dumps(record))
    return int(record["status"]!="pass")


if __name__=="__main__":
    raise SystemExit(load())
