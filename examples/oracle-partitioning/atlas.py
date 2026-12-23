"""Connection and SQL script helpers shared by the loader, the tests and the report."""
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


QUERY = """SELECT /*+ gather_plan_statistics full(v) */ office_code, vote_number, SUM(votes)
FROM {table} v
WHERE election_year = 2022 AND state = 'AC' AND round_no = 1
GROUP BY office_code, vote_number"""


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
    cur.execute("""SELECT 'global', status FROM user_indexes WHERE index_name = 'IX_CANDIDATE_GLOBAL'
                   UNION ALL
                   SELECT 'local ' || subpartition_name, status FROM user_ind_subpartitions
                   WHERE index_name = 'IX_SECTION_LOCAL' ORDER BY 1""")
    return dict(cur.fetchall())
