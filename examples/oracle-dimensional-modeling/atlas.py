"""Connection and SQL script helpers shared by the loader, the tests and the lab."""
import os
import re
from pathlib import Path

import oracledb

HERE = Path(__file__).parent


def connect():
    return oracledb.connect(user="atlas", password=os.environ["ORACLE_PASSWORD"],
                            dsn="localhost:15211/FREEPDB1")


def run_script(cur, name):
    """Runs a .sql file whose statements end with ';'."""
    text = re.sub(r"--.*", "", (HERE / "sql" / name).read_text())
    for statement in filter(None, (s.strip() for s in text.split(";"))):
        cur.execute(statement)
