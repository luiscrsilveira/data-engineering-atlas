-- same query, partitioned table and ordinary table: compare the Buffers column
SET SERVEROUTPUT OFF
SELECT /*+ gather_plan_statistics full(s) */ COUNT(*), SUM(s.amount)
FROM fact_sales s
WHERE s.sale_date >= DATE '2026-10-01' AND s.sale_date < DATE '2027-01-01'
  AND s.region = 'AMER';

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(format => 'ALLSTATS LAST +PARTITION'));

SELECT /*+ gather_plan_statistics full(s) */ COUNT(*), SUM(s.amount)
FROM fact_sales_heap s
WHERE s.sale_date >= DATE '2026-10-01' AND s.sale_date < DATE '2027-01-01'
  AND s.region = 'AMER';

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(format => 'ALLSTATS LAST'));
