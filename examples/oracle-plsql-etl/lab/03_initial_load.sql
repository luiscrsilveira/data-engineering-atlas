EXEC etl_orders.load_batch(1)

SELECT source_table, status, rows_read, rows_inserted, rows_updated, rows_unchanged, rows_rejected
FROM etl_run ORDER BY run_no;

SELECT COUNT(*) AS fact_rows, SUM(amount) AS amount FROM fact_sales;
