import oracledb
import pytest

import atlas

SUBSET = f"SELECT COUNT(*) FROM fact_sales WHERE {atlas.SLICE}"


@pytest.fixture(scope="module")
def cur():
    with atlas.connect() as conn, conn.cursor() as cursor:
        yield cursor


def count(cur, sql):
    cur.execute(sql)
    return cur.fetchone()[0]


def error_code(cur, statement):
    with pytest.raises(oracledb.DatabaseError) as raised:
        cur.execute(statement)
    return raised.value.args[0].full_code


def test_all_rows_generated(cur):
    assert count(cur, "SELECT COUNT(*) FROM fact_sales") == 2_000_000


def test_query_reads_a_single_subpartition(cur):
    plan, _ = atlas.run_with_stats(cur, "fact_sales")
    assert "PARTITION RANGE SINGLE" in plan
    assert "PARTITION LIST SINGLE" in plan


def test_pruning_reads_fewer_buffers(cur):
    _, partitioned = atlas.run_with_stats(cur, "fact_sales")
    _, heap = atlas.run_with_stats(cur, "fact_sales_heap")
    assert partitioned < heap


def test_truncate_invalidates_only_the_global_index_and_exchange_restores(cur):
    before = count(cur, SUBSET)
    cur.execute("ALTER TABLE fact_sales TRUNCATE SUBPARTITION q2026_4_amer")
    status = atlas.index_status(cur)
    assert status.pop("global") == "UNUSABLE"
    assert set(status.values()) == {"USABLE"}
    cur.execute("ALTER INDEX ix_order_global REBUILD")

    atlas.run_script(cur, "exchange.sql")
    assert count(cur, SUBSET) == before
    status = atlas.index_status(cur)
    assert status.pop("global") == "VALID"
    assert set(status.values()) == {"USABLE"}


def test_bind_variables_prune_at_run_time(cur):
    plan = atlas.bind_variable_plan(cur)
    assert "PARTITION RANGE SINGLE" in plan
    assert "KEY" in plan


def test_key_beyond_the_last_range_is_rejected(cur):
    insert = "INSERT INTO fact_sales VALUES (0, DATE '2027-01-01', 'AMER', 1, 1, 1, 1)"
    assert error_code(cur, insert) == "ORA-14400"


def test_exchange_validation_rejects_rows_of_another_region(cur):
    cur.execute("CREATE TABLE fact_sales_stage FOR EXCHANGE WITH TABLE fact_sales")
    try:
        cur.execute("""INSERT INTO fact_sales_stage SELECT * FROM fact_sales_heap
                       WHERE region = 'EMEA' FETCH FIRST 10 ROWS ONLY""")
        cur.connection.commit()
        exchange = ("ALTER TABLE fact_sales EXCHANGE SUBPARTITION q2026_4_amer "
                    "WITH TABLE fact_sales_stage")
        assert error_code(cur, exchange) == "ORA-14280"
    finally:
        cur.execute("DROP TABLE fact_sales_stage PURGE")


def test_truncate_with_update_indexes_leaves_orphaned_entries(cur):
    cur.execute("ALTER TABLE fact_sales TRUNCATE SUBPARTITION q2026_4_amer UPDATE INDEXES")
    cur.execute("SELECT status, orphaned_entries FROM user_indexes "
                "WHERE index_name = 'IX_ORDER_GLOBAL'")
    assert cur.fetchone() == ("VALID", "YES")
    atlas.run_script(cur, "exchange.sql")


def test_truncate_generates_less_redo_than_delete(cur):
    delete, truncate = atlas.delete_vs_truncate_redo(cur)
    assert truncate < delete
