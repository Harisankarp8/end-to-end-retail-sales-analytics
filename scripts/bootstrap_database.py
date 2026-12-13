"""One-time interactive Windows bootstrap. Administrator credentials stay in memory."""
import getpass
import os
import secrets
import subprocess
import sys
import json
from retail_db import ROOT, LOCAL, DB, SQL, connect, check, inspect_files


def private_config():
    """Protect an empty new file before writing either randomly generated login secret."""
    env = ROOT / ".env"
    check(".env" in (ROOT/".gitignore").read_text().splitlines(), "ignore")
    env.touch(exist_ok=False)
    identity = subprocess.check_output(["whoami.exe","/user","/fo","csv","/nh"],text=True)
    sid = identity.strip().split(",")[-1].strip('"')
    subprocess.run(["icacls.exe",str(env),"/inheritance:r","/grant:r",f"*{sid}:F"],
                   check=True,capture_output=True)
    passwords = [secrets.token_urlsafe(36) for _ in range(2)]
    sample = (ROOT/".env.example").read_text()
    env.write_text(sample.replace("YOUR_LOCAL_ETL_PASSWORD",passwords[0])
                   .replace("YOUR_LOCAL_READER_PASSWORD",passwords[1]),encoding="ascii")
    return passwords


def install():
    phase = "file checks"
    status = LOCAL/"bootstrap_status.json"
    info = {}
    def record(label):
        info["phase"] = label
        status.write_text(json.dumps(info,indent=2),encoding="utf8")
        print(label,flush=True)

    try:
        LOCAL.mkdir(exist_ok=True)
        inspect_files()
        check(sys.stdin.isatty(),"private terminal required")
        phase = "administrator login"
        record("Awaiting private local login for PostgreSQL 18 on 5433")
        for attempt in range(3):
            secret = getpass.getpass("Current PostgreSQL 18 postgres password (hidden): ")
            try:
                admin = connect("postgres",secret,"postgres")
                break
            except Exception as err:
                info["login_check"] = type(err).__name__ if not isinstance(err,ValueError) else "target verification"
                if "password authentication failed" in str(err).lower():
                    info["login_check"] = "Password rejected"
                elif "timeout" in str(err).lower():
                    info["login_check"] = "Timeout"
                record("Connection check: "+info["login_check"])
                if not isinstance(err, __import__("psycopg").OperationalError):
                    raise
                print("Check the current password for PostgreSQL 18.")
        else:
            raise RuntimeError("login failed")
        with admin:
            version,encoding,port = admin.execute("select current_setting('server_version'),current_setting('server_encoding'),inet_server_port()").fetchone()
            info.update(version=version,encoding=encoding,port=port)
            phase = "private password precaution"
            record("Verified PostgreSQL 18. If the current password was shared, change it here.")
            print("1 = replace exposed password. 2 = current password was never shared or was already replaced.")
            while True:
                answer = getpass.getpass("Choose 1 or 2 and press Enter (hidden): ").strip().upper()
                if answer in ("1","CHANGE","2","SAFE"):
                    break
                print("Enter only 1 or 2 here.")
            if answer in ("1","CHANGE"):
                while True:
                    new = getpass.getpass("New private password (use a strong unique passphrase): ")
                    repeat = getpass.getpass("Enter the SAME new password again: ")
                    if new and new==repeat and new!=secret:
                        break
                    print("Use a different nonempty password and type it identically twice.")
                admin.pgconn.change_password(b"postgres",new.encode())
                secret = new
                with connect("postgres",secret,"postgres"):
                    pass
            phase = "conflict check"
            check(not admin.execute("SELECT 1 FROM pg_database WHERE datname='retail_analytics'").fetchone(),"existing database")
            check(not admin.execute("SELECT 1 FROM pg_roles WHERE rolname IN ('retail_owner','retail_etl','retail_reader')").fetchone(),"existing roles")
            phase = "local configuration"
            etl, reader = private_config()
            phase = "role creation"
            with admin.transaction():
                admin.execute((SQL/"bootstrap/create_roles.sql").read_text())
                admin.pgconn.change_password(b"retail_etl",etl.encode())
                admin.pgconn.change_password(b"retail_reader",reader.encode())
            phase = "database creation"
            admin.execute((SQL/"bootstrap/create_database.sql").read_text())
            with admin.transaction():
                admin.execute("REVOKE ALL ON DATABASE retail_analytics FROM PUBLIC")
                admin.execute("ALTER DATABASE retail_analytics ALLOW_CONNECTIONS true")
        phase = "schema setup"
        with connect("postgres",secret) as db, db.transaction():
            db.execute("SET LOCAL ROLE retail_owner")
            for path in sorted((SQL/"schema").glob("*.sql")):
                phase = path.name
                db.execute(path.read_text(encoding="utf8"))
        phase = "role login verification"
        for role in ["retail_reader","retail_etl"]:
            with connect(role):
                pass
        record("Provisioned")
    except Exception as exc:
        info.update(error=type(exc).__name__,sqlstate=getattr(exc,"sqlstate",None))
        record("Stopped at "+phase)
        print("No secrets logged. Report only the phase, never a password.")
        return 1
    return 0


if __name__=="__main__":
    raise SystemExit(install())
