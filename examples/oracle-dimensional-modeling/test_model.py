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


def test_dim_date_covers_three_years(cur):
    assert rows(cur, "SELECT COUNT(*), MIN(date_key), MAX(date_key) FROM dim_date") == [
        (1095, 20250101, 20271231)]


def test_fact_grain_is_one_row_per_order_line(cur):
    total, distinct = rows(cur, """SELECT COUNT(*), COUNT(DISTINCT order_id || '-' || line_no)
                                   FROM fact_sales""")[0]
    assert total == distinct > 0


@pytest.mark.parametrize("dimension, key", [("dim_date", "date_key"),
                                            ("dim_customer", "customer_key"),
                                            ("dim_product", "product_key")])
def test_fact_has_no_orphan_keys(cur, dimension, key):
    assert value(cur, f"""SELECT COUNT(*) FROM fact_sales f WHERE NOT EXISTS
                          (SELECT 1 FROM {dimension} d WHERE d.{key} = f.{key})""") == 0


def test_totals_match_source(cur):
    totals = "SELECT COUNT(*), SUM(quantity), SUM({amount}) FROM {table}"
    assert (rows(cur, totals.format(amount="amount", table="fact_sales"))
            == rows(cur, totals.format(amount="quantity * unit_price", table="src_order_item")))


SOURCE_REVENUE = """
SELECT co.region, ca.category_name, SUM(i.quantity * i.unit_price)
FROM src_order_item i
JOIN src_order o     ON o.order_id = i.order_id
JOIN src_customer cu ON cu.customer_id = o.customer_id
JOIN src_country co  ON co.country_code = cu.country_code
JOIN src_product p   ON p.product_id = i.product_id
JOIN src_category ca ON ca.category_id = p.category_id
WHERE o.order_date >= DATE '2026-01-01' AND o.order_date < DATE '2027-01-01'
GROUP BY co.region, ca.category_name
ORDER BY 1, 2"""

STAR_REVENUE = """
SELECT c.region, p.category_name, SUM(f.amount)
FROM fact_sales f
JOIN dim_date d     ON d.date_key = f.date_key
JOIN dim_customer c ON c.customer_key = f.customer_key
JOIN dim_product p  ON p.product_key = f.product_key
WHERE d.year = 2026
GROUP BY c.region, p.category_name
ORDER BY 1, 2"""


def test_business_question_matches_source(cur):
    star = rows(cur, STAR_REVENUE)
    assert len(star) == 24
    assert star == rows(cur, SOURCE_REVENUE)


def test_freight_inflates_after_joining_items(cur):
    once = value(cur, "SELECT SUM(freight) FROM src_order")
    joined = value(cur, """SELECT SUM(o.freight) FROM src_order o
                           JOIN src_order_item i ON i.order_id = o.order_id""")
    assert joined > once


# The tests below change the model (a customer moves), so they stay at the end of the file.

HISTORY = """
SELECT c.region, SUM(f.amount)
FROM fact_sales f
JOIN dim_date d     ON d.date_key = f.date_key
JOIN dim_customer c ON c.customer_key = f.customer_key
WHERE d.year IN (2025, 2026)
GROUP BY c.region
ORDER BY 1"""


@pytest.fixture(scope="module")
def changed(cur):
    """Applies the SCD type 2 change once and returns the revenue by region from before it."""
    before = rows(cur, HISTORY)
    atlas.run_script(cur, "scd2.sql")
    return before


def test_one_current_version_per_customer(cur, changed):
    assert value(cur, """SELECT COUNT(*) FROM
                         (SELECT customer_id FROM dim_customer GROUP BY customer_id
                          HAVING COUNT(CASE is_current WHEN 'Y' THEN 1 END) <> 1)""") == 0
    assert value(cur, "SELECT COUNT(*) FROM dim_customer WHERE customer_id = 42") == 2


def test_validity_ranges_do_not_overlap(cur, changed):
    assert value(cur, """SELECT COUNT(*) FROM dim_customer a JOIN dim_customer b
                         ON b.customer_id = a.customer_id AND b.customer_key > a.customer_key
                         AND a.valid_from < b.valid_to AND b.valid_from < a.valid_to""") == 0


def test_each_sale_points_to_the_version_valid_on_its_date(cur, changed):
    assert value(cur, """SELECT COUNT(*) FROM fact_sales f
                         JOIN dim_date d     ON d.date_key = f.date_key
                         JOIN dim_customer c ON c.customer_key = f.customer_key
                         WHERE d.full_date < c.valid_from OR d.full_date >= c.valid_to""") == 0


def test_sale_on_change_date_uses_new_version(cur, changed):
    assert rows(cur, """SELECT DISTINCT date_key, customer_key FROM fact_sales
                        WHERE order_id = 500001""") == [(20270101, 100001)]


def test_star_history_is_unchanged(cur, changed):
    assert rows(cur, HISTORY) == changed


def test_source_query_rewrites_history(cur, changed):
    moved = rows(cur, """SELECT co.region, SUM(i.quantity * i.unit_price)
                         FROM src_order_item i
                         JOIN src_order o     ON o.order_id = i.order_id
                         JOIN src_customer cu ON cu.customer_id = o.customer_id
                         JOIN src_country co  ON co.country_code = cu.country_code
                         WHERE cu.customer_id = 42 AND o.order_date < DATE '2027-01-01'
                         GROUP BY co.region""")
    assert [region for region, _ in moved] == ["EMEA"]
    assert moved[0][1] > 0
