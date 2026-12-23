SELECT COUNT(*) AS fact_rows, SUM(amount) AS amount FROM fact_sales;

EXEC etl_orders.load_batch(2)

SELECT COUNT(*) AS fact_rows, SUM(amount) AS amount FROM fact_sales;

SELECT source_table, rows_read, rows_inserted, rows_updated, rows_unchanged, rows_rejected
FROM etl_run WHERE run_no IN (SELECT MAX(run_no) FROM etl_run
                              WHERE source_table IS NOT NULL GROUP BY source_table)
ORDER BY source_table;

-- batch 1 is older than what is loaded
EXEC etl_orders.load_batch(1)
