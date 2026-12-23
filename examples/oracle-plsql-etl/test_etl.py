import oracledb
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


def load(cur, batch):
    cur.callproc("etl_orders.load_batch", [batch])


def last_runs(cur):
    """(source, read, inserted, updated, unchanged, rejected) of the latest run of each source."""
    return rows(cur, """SELECT source_table, rows_read, rows_inserted, rows_updated,
                               rows_unchanged, rows_rejected
                        FROM etl_run WHERE run_no IN
                          (SELECT MAX(run_no) FROM etl_run
                           WHERE source_table IS NOT NULL GROUP BY source_table)
                        ORDER BY source_table""")


def snapshot(cur):
    return [rows(cur, f"SELECT * FROM {table} ORDER BY {order}") for table, order in (
        ("dim_customer", "customer_key"), ("fact_sales", "order_id, line_no"),
        ("etl_reject", "batch_id, source_table, row_no"))]


# The tests share one database and run in order: batch 1, a failed batch 2, batch 2, reruns.

@pytest.fixture(scope="module")
def first(cur):
    atlas.run_script(cur, "schema.sql")
    atlas.run_script(cur, "data.sql")
    atlas.run_plsql(cur, "etl_orders.sql")
    load(cur, 1)
    return last_runs(cur)


def test_initial_load(first):
    assert first == [("STG_CUSTOMER", 10000, 10000, 0, 0, 0),
                     ("STG_ORDER_LINE", 100000, 100000, 0, 0, 0)]


def test_failure_in_the_middle_leaves_the_warehouse_untouched(cur, first):
    before = snapshot(cur)
    # the check refuses the new version of a customer who moves to AMER, after the old one is closed
    cur.execute("""ALTER TABLE dim_customer ADD CONSTRAINT test_fail
                   CHECK (region <> 'AMER' OR valid_from < DATE '2026-08-01')""")
    try:
        with pytest.raises(oracledb.DatabaseError, match="ORA-02290"):
            load(cur, 2)
    finally:
        cur.execute("ALTER TABLE dim_customer DROP CONSTRAINT test_fail")
    assert snapshot(cur) == before
    assert rows(cur, """SELECT batch_id, status FROM etl_run
                        WHERE run_no = (SELECT MAX(run_no) FROM etl_run)""") == [(2, "FAILED")]


@pytest.fixture(scope="module")
def second(cur, first):
    load(cur, 2)
    return last_runs(cur)


def test_incremental_counts(second):
    assert second == [("STG_CUSTOMER", 353, 250, 0, 100, 3),
                      ("STG_ORDER_LINE", 5210, 5002, 100, 100, 8)]


def test_every_row_read_is_accounted_for(cur, second):
    assert value(cur, """SELECT COUNT(*) FROM etl_run WHERE status = 'SUCCESS' AND rows_read <>
                         rows_inserted + rows_updated + rows_unchanged + rows_rejected""") == 0


def test_each_bad_row_has_its_reason(cur, second):
    found = rows(cur, """SELECT source_table, row_no, reason FROM etl_reject
                         ORDER BY source_table, row_no""")
    assert [(s, n) for s, n, _ in found] == (
        [("STG_CUSTOMER", n) for n in (351, 352, 353)]
        + [("STG_ORDER_LINE", n) for n in range(5203, 5211)])
    expected = ["unknown country code", "customer name is missing", "customer id is not a number",
                "order date is not YYYY-MM-DD", "quantity is not a positive whole number",
                "unknown customer", "unknown product", "date outside the date dimension",
                "duplicate order line in the batch", "ORA-01438", "unknown customer"]
    for (source, row_no, reason), text in zip(found, expected):
        assert text in reason, (source, row_no)


def test_one_new_version_per_moved_customer(cur, second):
    assert rows(cur, """SELECT COUNT(*), COUNT(DISTINCT customer_id) FROM dim_customer
                        WHERE valid_from = DATE '2026-08-01'""") == [(200, 200)]
    assert value(cur, """SELECT COUNT(*) FROM dim_customer
                         WHERE customer_id BETWEEN 201 AND 300""") == 100
    assert value(cur, """SELECT COUNT(*) FROM
                         (SELECT customer_id FROM dim_customer GROUP BY customer_id
                          HAVING COUNT(CASE is_current WHEN 'Y' THEN 1 END) <> 1)""") == 0
    assert value(cur, """SELECT COUNT(*) FROM dim_customer a JOIN dim_customer b
                         ON b.customer_id = a.customer_id AND b.customer_key > a.customer_key
                         AND a.valid_from < b.valid_to AND b.valid_from < a.valid_to""") == 0


def test_each_sale_points_to_the_version_of_its_date(cur, second):
    assert value(cur, """SELECT COUNT(*) FROM fact_sales f
                         JOIN dim_date d     ON d.date_key = f.date_key
                         JOIN dim_customer c ON c.customer_key = f.customer_key
                         WHERE d.full_date < c.valid_from OR d.full_date >= c.valid_to""") == 0
    assert rows(cur, """SELECT f.order_id, c.country_name FROM fact_sales f
                        JOIN dim_customer c ON c.customer_key = f.customer_key
                        WHERE f.order_id IN (30001, 30002) ORDER BY 1""") == [
        (30001, "United States"), (30002, "Portugal")]


def test_fact_totals_match_accepted_rows(cur, second):
    # the latest accepted version of each line across both batches
    accepted = """SELECT COUNT(*), SUM(quantity), SUM(quantity * unit_price) FROM (
                    SELECT TO_NUMBER(quantity) AS quantity, TO_NUMBER(unit_price) AS unit_price,
                           ROW_NUMBER() OVER (PARTITION BY order_id, line_no
                                              ORDER BY batch_id DESC) AS rn
                    FROM stg_order_line s
                    WHERE NOT EXISTS (SELECT 1 FROM etl_reject r WHERE r.batch_id = s.batch_id
                                      AND r.source_table = 'STG_ORDER_LINE' AND r.row_no = s.row_no))
                  WHERE rn = 1"""
    assert rows(cur, "SELECT COUNT(*), SUM(quantity), SUM(amount) FROM fact_sales") == rows(cur, accepted)


def test_running_the_batch_again_changes_nothing(cur, second):
    before = snapshot(cur)
    load(cur, 2)
    assert snapshot(cur) == before
    assert last_runs(cur) == [("STG_CUSTOMER", 353, 0, 0, 350, 3),
                              ("STG_ORDER_LINE", 5210, 0, 0, 5202, 8)]


def test_older_batch_is_refused(cur, second):
    before = snapshot(cur)
    with pytest.raises(oracledb.DatabaseError, match="ORA-20001"):
        load(cur, 1)
    assert snapshot(cur) == before


def test_fixed_row_loads_on_the_next_run(cur, second):
    cur.execute("UPDATE stg_order_line SET quantity = '2' WHERE batch_id = 2 AND row_no = 5204")
    load(cur, 2)
    assert last_runs(cur)[1] == ("STG_ORDER_LINE", 5210, 1, 0, 5202, 7)
    assert value(cur, "SELECT COUNT(*) FROM etl_reject WHERE row_no = 5204") == 0


def test_correcting_this_batch_version_updates_it_in_place(cur, second):
    # customer 1 got a new version from batch 2; the source now says it was another country
    cur.execute("UPDATE stg_customer SET country_code = 'DE' WHERE batch_id = 2 AND row_no = 1")
    load(cur, 2)
    assert last_runs(cur)[0] == ("STG_CUSTOMER", 353, 0, 1, 349, 3)
    assert rows(cur, """SELECT country_name, is_current FROM dim_customer
                        WHERE customer_id = 1 ORDER BY valid_from""") == [
        ("United States", "N"), ("Germany", "Y")]


def test_values_that_do_not_fit_are_rejected_not_fatal(cur, second):
    cur.execute(f"""INSERT INTO stg_customer VALUES
        (2, 401, '10061', '{"x" * 31}', 'US'), (2, 402, '123456789', 'Customer', 'US'),
        (2, 403, '1.5', 'Customer', 'US'),     (2, 404, '10062', NULL, 'US'),
        (2, 405, '10062', 'Customer 10062', 'US')""")
    cur.execute("""INSERT INTO stg_order_line VALUES
        (2, 5301, '40010', '1.5', '1', '1', '2026-07-10', '1', '10.00'),
        (2, 5302, '40011', '1',   '1', '1', '2026-07-10', '1', '10.005')""")
    load(cur, 2)
    found = dict(rows(cur, """SELECT row_no, reason FROM etl_reject
                              WHERE row_no BETWEEN 401 AND 405 OR row_no IN (5301, 5302)"""))
    assert found == {
        401: "customer name is longer than 30 bytes",
        402: "customer id is not a whole number of up to 8 digits",
        403: "customer id is not a whole number of up to 8 digits",
        404: "customer name is missing",   # the valid row 405 of the same customer loads
        5301: "order id or line number is not a whole number",
        5302: "unit price is not a valid amount"}
    assert value(cur, "SELECT COUNT(*) FROM dim_customer WHERE customer_id = 10062") == 1
    assert value(cur, """SELECT COUNT(*) FROM etl_run WHERE status = 'SUCCESS' AND rows_read <>
                         rows_inserted + rows_updated + rows_unchanged + rows_rejected""") == 0
