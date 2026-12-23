-- generate 2,000,000 sales, then create the indexes, the comparison table and the statistics
@/sql/data.sql
@/sql/indexes.sql

SELECT partition_name, subpartition_name, num_rows
FROM user_tab_subpartitions
WHERE table_name = 'FACT_SALES' AND partition_name = 'Q2026_4'
ORDER BY subpartition_name;
