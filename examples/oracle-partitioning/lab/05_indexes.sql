-- local and global indexes, then what a TRUNCATE without index maintenance does to them
SELECT index_name, partitioned, status FROM user_indexes
WHERE table_name = 'FACT_SALES' ORDER BY index_name;

ALTER TABLE fact_sales TRUNCATE SUBPARTITION q2026_4_amer;

SELECT index_name, status FROM user_indexes
WHERE index_name = 'IX_ORDER_GLOBAL';
SELECT status, COUNT(*) AS local_index_segments FROM user_ind_subpartitions
WHERE index_name = 'IX_CUSTOMER_LOCAL' GROUP BY status;

ALTER INDEX ix_order_global REBUILD;
SELECT index_name, status FROM user_indexes WHERE index_name = 'IX_ORDER_GLOBAL';
