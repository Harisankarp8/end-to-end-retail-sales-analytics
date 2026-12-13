"""Pinned input contract and guarded loopback connections for Stage 4C."""
from pathlib import Path
from hashlib import sha256
import csv
import psycopg
from dotenv import dotenv_values

ROOT = Path(__file__).resolve().parents[1]
SQL = ROOT / "database"
DATA = ROOT / "data/processed"
LOCAL = ROOT / ".runtime"
DB = "retail_analytics"
KEYS = dict(category_translations="product_category_name", geolocation="geolocation_zip_code_prefix",
            customers="customer_id", sellers="seller_id", products="product_id", orders="order_id",
            order_items="order_id order_item_id", payments="order_id payment_sequential",
            reviews="review_id order_id", order_summary="order_id")
COUNTS = dict(zip(KEYS, [71,19015,99441,3095,32951,99441,112650,103886,99224,99441]))
MONEY = {"price","merchandise_value","freight_value","order_charge","payment_value","reconciliation_difference"}


def check(ok, label):
    if not ok:
        raise ValueError(label)


def verify_files():
    """Reject changed archives, manifests and CSV bytes before opening a transaction."""
    check(sha256((ROOT/"data/raw/olist.zip").read_bytes()).hexdigest() ==
          "967e41e04fc306fe604e2a693f488995a8b41e5047418f8a5c8e4abd6deca784", "archive")
    manifest = (DATA/"checksums.txt").read_bytes()
    check(sha256(manifest).hexdigest() ==
          "f91489623f3f37f1c08994916a9de634c0030dbcd617a580b3dece5ee5bd08de", "manifest")
    hashes = {p:h for h,p in (line.split() for line in manifest.decode().splitlines())}
    for name in KEYS:
        path = DATA / (name+".csv")
        check(sha256(path.read_bytes()).hexdigest() == hashes[path.relative_to(ROOT).as_posix()], name)


def inspect_files():
    """Read the real CSVs. Count nulls per column and verify each proposed key."""
    verify_files()
    result = {}
    for table, key in KEYS.items():
        with (DATA/(table+".csv")).open(encoding="utf8", newline="") as stream:
            rows = csv.reader(stream)
            cols = next(rows)
            positions = [cols.index(k) for k in key.split()]
            missing = [0]*len(cols)
            distinct = set()
            for row in rows:
                pk = tuple(row[i] for i in positions)
                check(all(pk) and pk not in distinct and len(row)==len(cols), table)
                distinct.add(pk)
                for i,value in enumerate(row):
                    if not value:
                        missing[i] += 1
            check(len(distinct)==COUNTS[table], table)
            result[table] = dict(zip(cols, missing))
    return result


def connect(role, password=None, database=DB):
    """Only permit explicit PostgreSQL 18 loopback targets. Never log a DSN."""
    check(psycopg.pq.__impl__=="binary", "driver")
    check(role in ("postgres","retail_reader","retail_etl"), "role")
    if role != "postgres":
        cfg = dotenv_values(ROOT/".env",interpolate=False)
        check((cfg["DB_HOST"],cfg["DB_PORT"],cfg["DB_NAME"],cfg["DB_USER"],cfg["READER_USER"]) ==
              ("127.0.0.1","5433",DB,"retail_etl","retail_reader"),"environment")
        password = cfg["DB_PASSWORD" if role=="retail_etl" else "READER_PASSWORD"]
    check(password and (database==DB or (role=="postgres" and database=="postgres")), "target")
    conn = psycopg.connect(host="127.0.0.1",hostaddr="127.0.0.1",port=5433,dbname=database,
                           user=role,password=password,autocommit=True,connect_timeout=5,
                           options="-c search_path=pg_catalog -c datestyle=ISO,YMD")
    row = conn.execute("""SELECT host(inet_server_addr()), inet_server_port(),current_database(),
        current_user,current_setting('server_version_num')::int/10000,current_setting('server_encoding')""").fetchone()
    check(row==("127.0.0.1",5433,database,role,18,"UTF8"),"server identity")
    if role=="postgres":
        path = conn.execute("SHOW data_directory").fetchone()[0]
        check(Path(path)==Path(r"D:\RetailPostgres18\data"),"cluster path")
    else:
        check(conn.execute("SELECT pg_get_userbyid(datdba) FROM pg_database WHERE datname=current_database()").fetchone()==("retail_owner",),"database owner")
    return conn
