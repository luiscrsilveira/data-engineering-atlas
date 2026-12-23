"""Connection and SQL script helpers shared by the loader, the tests and the lab."""
import os
import re
from pathlib import Path

import oracledb

HERE = Path(__file__).parent


def connect():
    return oracledb.connect(user="atlas", password=os.environ["ORACLE_PASSWORD"],
                            dsn="localhost:15212/FREEPDB1")


def run_script(cur, name):
    """Runs a .sql file whose statements end with ';'."""
    text = re.sub(r"--.*", "", (HERE / "sql" / name).read_text())
    for statement in filter(None, (s.strip() for s in text.split(";"))):
        cur.execute(statement)


def run_plsql(cur, name):
    """Runs a file of PL/SQL units, each ended by a line with only '/', and fails on compile errors."""
    for unit in filter(str.strip, re.split(r"(?m)^/[ \t]*$", (HERE / "sql" / name).read_text())):
        cur.execute(unit.strip())
    cur.execute("SELECT name, line, text FROM user_errors ORDER BY name, sequence")
    errors = cur.fetchall()
    if errors:
        raise RuntimeError(f"{name} does not compile: {errors}")
