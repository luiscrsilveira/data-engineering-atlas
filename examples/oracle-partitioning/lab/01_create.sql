-- create the empty warehouse: two dimensions and the partitioned fact table
@/sql/schema.sql

SELECT partition_name, subpartition_name
FROM user_tab_subpartitions
WHERE table_name = 'FACT_SALES' AND partition_name IN ('Q2025_1', 'Q2026_4')
ORDER BY partition_name, subpartition_name;

SELECT COUNT(*) AS segments_of_fact_sales
FROM user_tab_subpartitions WHERE table_name = 'FACT_SALES';
