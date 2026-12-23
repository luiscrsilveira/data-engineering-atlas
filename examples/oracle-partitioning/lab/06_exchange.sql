-- the truncated quarter is empty: reload it with partition exchange
CREATE TABLE fact_sales_stage FOR EXCHANGE WITH TABLE fact_sales;

-- first, a wrong load on purpose: rows from another region
INSERT INTO fact_sales_stage
SELECT * FROM fact_sales_heap WHERE region = 'EMEA' FETCH FIRST 10 ROWS ONLY;
COMMIT;
ALTER TABLE fact_sales EXCHANGE SUBPARTITION q2026_4_amer WITH TABLE fact_sales_stage;

-- now the right load
TRUNCATE TABLE fact_sales_stage;
INSERT /*+ APPEND */ INTO fact_sales_stage
SELECT * FROM fact_sales_heap
WHERE sale_date >= DATE '2026-10-01' AND sale_date < DATE '2027-01-01' AND region = 'AMER';
COMMIT;
CREATE INDEX ix_stage ON fact_sales_stage (customer_id, sale_date);
ALTER TABLE fact_sales EXCHANGE SUBPARTITION q2026_4_amer WITH TABLE fact_sales_stage
  INCLUDING INDEXES UPDATE GLOBAL INDEXES;

SELECT COUNT(*) AS rows_back FROM fact_sales SUBPARTITION (q2026_4_amer);
SELECT COUNT(*) AS rows_left_in_stage FROM fact_sales_stage;
SELECT index_name, status FROM user_indexes WHERE index_name = 'IX_ORDER_GLOBAL';
DROP TABLE fact_sales_stage PURGE;
