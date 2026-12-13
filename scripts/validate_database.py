"""Read-only checks plus rolled-back negative permission probes."""
import json
import psycopg
from retail_db import LOCAL, connect, inspect_files, check
from load_database import validate_snapshot, validate_rows, check_financials


def denied(conn, statement):
    """Require an actual insufficient_privilege response with no lasting changes."""
    try:
        with conn.transaction(force_rollback=True):
            conn.execute(statement)
    except psycopg.errors.InsufficientPrivilege:
        return
    raise ValueError("permission unexpectedly allowed")


def permissions(conn, reader):
    check(conn.execute("""SELECT NOT (rolsuper OR rolcreatedb OR rolcreaterole OR rolreplication OR rolbypassrls)
        AND NOT pg_has_role(current_user,'retail_owner','MEMBER')
        AND NOT has_database_privilege(current_database(),'CREATE,TEMP')
        AND NOT has_schema_privilege('public','CREATE,USAGE')
        FROM pg_roles WHERE rolname=current_user""").fetchone()[0],"role privileges")
    denied(conn,"CREATE TABLE public.permission_probe (id integer)")
    denied(conn,"DELETE FROM core.orders WHERE false")
    denied(conn,"CREATE TEMP TABLE permission_probe (id integer)")
    if reader:
        denied(conn,"SELECT * FROM staging.orders LIMIT 0")
        denied(conn,"SELECT * FROM core.orders LIMIT 0")
        denied(conn,"DELETE FROM analytics.dim_date WHERE false")
        denied(conn,"INSERT INTO staging.orders SELECT * FROM staging.orders WHERE false")
    else:
        denied(conn,"SELECT * FROM analytics.fact_orders LIMIT 0")
        denied(conn,"CREATE TABLE staging.permission_probe(id integer)")
        denied(conn,"UPDATE core.orders SET order_id=order_id WHERE false")


def inventory(conn):
    return conn.execute("""SELECT current_setting('server_version'), current_setting('server_encoding'),
        inet_server_port(),pg_database_size(current_database()),
        (SELECT count(*) FROM pg_constraint c JOIN pg_namespace n ON c.connamespace=n.oid
          WHERE n.nspname='core' AND contype='p'),
        (SELECT count(*) FROM pg_constraint c JOIN pg_namespace n ON c.connamespace=n.oid
          WHERE n.nspname='core' AND contype='f' AND convalidated),
        (SELECT count(*) FROM pg_indexes WHERE schemaname='core' AND indexname LIKE 'ix_%'),
        (SELECT count(*) FROM pg_views WHERE schemaname='analytics')""").fetchone()


def dimensions(conn):
    results = {}
    for table,key in dict(dim_customer="customer_id",dim_product="product_id",dim_seller="seller_id",
                          dim_order_status="order_status",dim_geography="geography_key",
                          fact_orders="order_id",fact_sales="order_id,order_item_id",
                          fact_reviews="review_id,order_id",fact_payments="order_id,payment_sequential").items():
        n,keys = conn.execute(f"SELECT count(*),count(distinct ({key})) FROM analytics.{table}").fetchone()
        check(n==keys,table)
        results[table]=n
    check(list(results.values())==[99441,32951,3095,8,19015,99441,112650,99224,103886],"view sizes")
    dates = conn.execute("""SELECT min(full_date),max(full_date),count(*),
        count(*) FILTER (WHERE is_weekend<>(extract(isodow from full_date)>5)) FROM analytics.dim_date""").fetchone()
    check(dates[2]==(dates[1]-dates[0]).days+1 and dates[3]==0,"calendar")
    check(conn.execute("""SELECT count(*) FROM analytics.fact_orders f
        LEFT JOIN analytics.dim_date d ON d.full_date=f.purchase_date WHERE d.full_date IS NULL""").fetchone()[0]==0,"calendar coverage")
    return results, dates


def facts(conn):
    for delivered in (False,True):
        clause = " WHERE is_completed_sales_eligible" if delivered else ""
        measures = conn.execute("SELECT sum(merchandise_value),sum(freight_value),sum(payment_value) FROM analytics.fact_orders"+clause).fetchone()
        items = conn.execute("SELECT sum(merchandise_value),sum(freight_value) FROM analytics.fact_sales"+clause).fetchone()
        paid = conn.execute("SELECT sum(payment_value) FROM analytics.fact_payments"+clause).fetchone()
        check(measures==items+paid,"fact totals")


def validate():
    spec = inspect_files()
    with connect("retail_etl") as etl:
        permissions(etl,False)
        info = inventory(etl)
        check(info[4:]==(10,8,12,9),"inventory")
        validate_rows(etl,"staging",spec)
        check_financials(etl,"staging")
        result = validate_snapshot(etl,spec)
        result["inventory"] = info
    with connect("retail_reader") as reader:
        permissions(reader,True)
        result["views"],result["dates"] = dimensions(reader)
        facts(reader)
    return result


if __name__=="__main__":
    try:
        result = validate()
    except Exception as err:
        print("FAIL",type(err).__name__,getattr(err,"sqlstate",None))
        raise SystemExit(1)
    payload = json.dumps(result,default=str,indent=2)
    (LOCAL/"validation.json").write_text(payload,encoding="utf8")
    print(payload)
