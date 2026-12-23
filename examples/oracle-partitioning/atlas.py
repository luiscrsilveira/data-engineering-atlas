"""Connection and SQL script helpers shared by the loader, the tests and the report."""
import datetime
import os
import re
from pathlib import Path

import oracledb

HERE = Path(__file__).parent


def connect():
    return oracledb.connect(user="atlas", password=os.environ["ORACLE_PASSWORD"],
                            dsn="localhost:15210/FREEPDB1")


def run_script(cur, name):
    """Runs a .sql file: statements end with ';', PL/SQL blocks end with a '/' line."""
    text = (HERE / "sql" / name).read_text()
    text = re.sub(r"--.*", "", text)
    blocks = re.split(r"^/\s*$", text, flags=re.M)
    for i, block in enumerate(blocks):
        start = block.find("BEGIN")
        plsql = block[start:].strip() if start >= 0 and i < len(blocks) - 1 else ""
        plain = block[:start] if plsql else block
        for statement in filter(None, (s.strip() for s in plain.split(";"))):
            cur.execute(statement)
        if plsql:
            cur.execute(plsql)


SLICE = "sale_date >= DATE '2026-10-01' AND sale_date < DATE '2027-01-01' AND region = 'AMER'"

# revenue by category for the Americas in the last quarter of 2026
QUERY = """SELECT /*+ gather_plan_statistics full(s) */ p.category, SUM(s.amount)
FROM {table} s JOIN dim_product p ON p.product_id = s.product_id
WHERE s.sale_date >= DATE '2026-10-01' AND s.sale_date < DATE '2027-01-01' AND s.region = 'AMER'
GROUP BY p.category"""


def run_with_stats(cur, table):
    """Executes the query and returns (plan text, buffers read by the whole statement)."""
    cur.execute(QUERY.format(table=table))
    cur.fetchall()
    cur.execute("SELECT prev_sql_id, prev_child_number FROM v$session "
                "WHERE sid = SYS_CONTEXT('USERENV', 'SID')")
    sql_id, child = cur.fetchone()
    cur.execute("SELECT last_cr_buffer_gets + last_cu_buffer_gets FROM v$sql_plan_statistics_all "
                "WHERE sql_id = :1 AND child_number = :2 AND id = 0", [sql_id, child])
    buffers = cur.fetchone()[0]
    cur.execute("SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(:1, :2, 'ALLSTATS LAST +PARTITION'))",
                [sql_id, child])
    return "\n".join(row[0] or "" for row in cur.fetchall()), buffers


def index_status(cur):
    cur.execute("""SELECT 'global', status FROM user_indexes WHERE index_name = 'IX_ORDER_GLOBAL'
                   UNION ALL
                   SELECT 'local ' || subpartition_name, status FROM user_ind_subpartitions
                   WHERE index_name = 'IX_CUSTOMER_LOCAL' ORDER BY 1""")
    return dict(cur.fetchall())


def redo_size(cur, statement):
    """Bytes of redo this session generates while running the statement."""
    query = ("SELECT m.value FROM v$mystat m JOIN v$statname n ON n.statistic# = m.statistic# "
             "WHERE n.name = 'redo size'")
    cur.execute(query)
    before = cur.fetchone()[0]
    cur.execute(statement)
    cur.execute(query)
    return cur.fetchone()[0] - before


def delete_vs_truncate_redo(cur):
    """Redo of removing 2026-Q4/AMER row by row (rolled back) and by TRUNCATE (then reloaded)."""
    delete = redo_size(cur, f"DELETE FROM fact_sales WHERE {SLICE}")
    cur.connection.rollback()
    truncate = redo_size(cur, "ALTER TABLE fact_sales TRUNCATE SUBPARTITION q2026_4_amer UPDATE INDEXES")
    run_script(cur, "exchange.sql")
    return delete, truncate


def bind_variable_plan(cur):
    cur.execute("SELECT COUNT(*) FROM fact_sales WHERE sale_date = :d AND region = :r",
                d=datetime.date(2026, 11, 15), r="AMER")
    cur.fetchall()
    cur.execute("SELECT prev_sql_id FROM v$session WHERE sid = SYS_CONTEXT('USERENV', 'SID')")
    sql_id = cur.fetchone()[0]
    cur.execute("SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(:1, NULL, 'BASIC +PARTITION'))", [sql_id])
    return "\n".join(row[0] or "" for row in cur.fetchall())
