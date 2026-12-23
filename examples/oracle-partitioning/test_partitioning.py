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
