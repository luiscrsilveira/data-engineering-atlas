import pytest

import atlas


@pytest.fixture(scope="module")
def cur():
    with atlas.connect() as conn, conn.cursor() as cursor:
        yield cursor


def rows(cur, sql):
    cur.execute(sql)
    return cur.fetchall()


def value(cur, sql):
    return rows(cur, sql)[0][0]


def test_source_counts(cur):
    expected = {"src_country": 8, "src_category": 8, "src_product": 1000,
                "src_customer": 100_000, "src_order": 500_000}
    for table, count in expected.items():
        assert value(cur, f"SELECT COUNT(*) FROM {table}") == count, table
    lines = rows(cur, """SELECT MIN(n), MAX(n), SUM(n), COUNT(*) FROM
                         (SELECT COUNT(*) n FROM src_order_item GROUP BY order_id)""")[0]
    assert lines[:2] == (1, 7)
    assert 1_900_000 <= lines[2] <= 2_100_000
    assert lines[3] == 500_000
