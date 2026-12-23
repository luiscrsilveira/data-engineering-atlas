-- local: one index segment per subpartition, maintained together with it
CREATE INDEX ix_customer_local ON fact_sales (customer_id, sale_date) LOCAL;
-- global: a single B-tree over all subpartitions, to find an order without knowing its date
CREATE INDEX ix_order_global ON fact_sales (order_id) GLOBAL;
-- same rows without partitioning, for comparison
CREATE TABLE fact_sales_heap AS SELECT * FROM fact_sales;
BEGIN
  DBMS_STATS.GATHER_SCHEMA_STATS(USER);
END;
/
