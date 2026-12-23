-- the source confirms the quantity was 2
UPDATE stg_order_line SET quantity = '2' WHERE batch_id = 2 AND row_no = 5204;
COMMIT;

EXEC etl_orders.load_batch(2)

SELECT source_table, rows_read, rows_inserted, rows_updated, rows_unchanged, rows_rejected
FROM etl_run WHERE run_no IN (SELECT MAX(run_no) FROM etl_run
                              WHERE source_table IS NOT NULL GROUP BY source_table)
ORDER BY source_table;
