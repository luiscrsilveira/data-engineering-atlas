EXEC etl_orders.load_batch(2)

SELECT source_table, status, rows_read, rows_inserted, rows_updated, rows_unchanged, rows_rejected
FROM etl_run WHERE batch_id = 2 AND status = 'SUCCESS' ORDER BY run_no;

SELECT source_table, row_no, reason FROM etl_reject ORDER BY source_table, row_no;
