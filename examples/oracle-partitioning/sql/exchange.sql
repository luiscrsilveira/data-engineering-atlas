-- reload one subpartition through a staging table: the two data segments are swapped.
-- WITH VALIDATION (the default) still reads the staging rows, and
-- UPDATE GLOBAL INDEXES maintains the global index for them.
CREATE TABLE fact_sales_stage FOR EXCHANGE WITH TABLE fact_sales;
INSERT /*+ APPEND */ INTO fact_sales_stage
  SELECT * FROM fact_sales_heap
  WHERE sale_date >= DATE '2026-10-01' AND sale_date < DATE '2027-01-01' AND region = 'AMER';
COMMIT;
CREATE INDEX ix_stage ON fact_sales_stage (customer_id, sale_date);
ALTER TABLE fact_sales EXCHANGE SUBPARTITION q2026_4_amer WITH TABLE fact_sales_stage
  INCLUDING INDEXES UPDATE GLOBAL INDEXES;
DROP TABLE fact_sales_stage PURGE;
