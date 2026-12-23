import oracledb
import pytest

import atlas


@pytest.fixture(scope="module")
def cur():
    with atlas.connect() as conn, conn.cursor() as cursor:
        yield cursor


def count(cur, sql):
    cur.execute(sql)
    return cur.fetchone()[0]


def test_all_source_rows_loaded(cur):
    expected = int((atlas.HERE / ".rows").read_text())
    assert count(cur, "SELECT COUNT(*) FROM vote_section") == expected


def test_query_reads_a_single_subpartition(cur):
    plan, _ = atlas.run_with_stats(cur, "vote_section")
    assert "PARTITION RANGE SINGLE" in plan
    assert "PARTITION LIST SINGLE" in plan


def test_pruning_reads_fewer_buffers(cur):
    if count(cur, "SELECT COUNT(*) FROM vote_section") < 100_000:
        pytest.skip("sample data is too small to compare buffers; use ./run.sh --full")
    _, partitioned = atlas.run_with_stats(cur, "vote_section")
    _, heap = atlas.run_with_stats(cur, "vote_section_heap")
    assert partitioned < heap


def test_truncate_invalidates_only_the_global_index_and_exchange_restores(cur):
    subset = "SELECT COUNT(*) FROM vote_section WHERE election_year = 2022 AND state = 'AC'"
    before = count(cur, subset)
    cur.execute("ALTER TABLE vote_section TRUNCATE SUBPARTITION p2022_ac")
    status = atlas.index_status(cur)
    assert status.pop("global") == "UNUSABLE"
    assert set(status.values()) == {"USABLE"}
    cur.execute("ALTER INDEX ix_candidate_global REBUILD")

    atlas.run_script(cur, "exchange.sql")
    assert count(cur, subset) == before
    status = atlas.index_status(cur)
    assert status.pop("global") == "VALID"
    assert set(status.values()) == {"USABLE"}


def error_code(cur, statement):
    with pytest.raises(oracledb.DatabaseError) as raised:
        cur.execute(statement)
    return raised.value.args[0].full_code


def test_bind_variables_prune_at_run_time(cur):
    plan = atlas.bind_variable_plan(cur)
    assert "PARTITION RANGE SINGLE" in plan
    assert "KEY" in plan


def test_key_beyond_the_last_range_is_rejected(cur):
    insert = "INSERT INTO vote_section VALUES (2026, 'AC', 1, 1, 1, 1, 1, 1, 1)"
    assert error_code(cur, insert) == "ORA-14400"


def test_exchange_validation_rejects_rows_of_another_state(cur):
    cur.execute("CREATE TABLE vote_section_stage FOR EXCHANGE WITH TABLE vote_section")
    try:
        cur.execute("""INSERT INTO vote_section_stage SELECT * FROM vote_section_heap
                       WHERE election_year = 2022 AND state = 'AP' FETCH FIRST 10 ROWS ONLY""")
        cur.connection.commit()
        exchange = ("ALTER TABLE vote_section EXCHANGE SUBPARTITION p2022_ac "
                    "WITH TABLE vote_section_stage")
        assert error_code(cur, exchange) == "ORA-14280"
    finally:
        cur.execute("DROP TABLE vote_section_stage PURGE")


def test_truncate_with_update_indexes_leaves_orphaned_entries(cur):
    cur.execute("ALTER TABLE vote_section TRUNCATE SUBPARTITION p2022_ac UPDATE INDEXES")
    cur.execute("SELECT status, orphaned_entries FROM user_indexes "
                "WHERE index_name = 'IX_CANDIDATE_GLOBAL'")
    assert cur.fetchone() == ("VALID", "YES")
    atlas.run_script(cur, "exchange.sql")


def test_truncate_generates_less_redo_than_delete(cur):
    if count(cur, "SELECT COUNT(*) FROM vote_section") < 100_000:
        pytest.skip("sample data is too small to compare redo; use ./run.sh --full")
    delete, truncate = atlas.delete_vs_truncate_redo(cur)
    assert truncate < delete
