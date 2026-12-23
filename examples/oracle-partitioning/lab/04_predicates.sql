-- three predicates, three behaviours: read Operation, Pstart and Pstop
EXPLAIN PLAN FOR
SELECT /*+ full(s) */ SUM(amount) FROM fact_sales s WHERE region = 'AMER';
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(format => 'BASIC +PARTITION'));

EXPLAIN PLAN FOR
SELECT /*+ full(s) */ SUM(amount) FROM fact_sales s WHERE TO_CHAR(sale_date, 'YYYY') = '2026';
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(format => 'BASIC +PARTITION'));

EXPLAIN PLAN FOR
SELECT /*+ full(s) */ SUM(amount) FROM fact_sales s
WHERE sale_date = :sale_day AND region = :sale_region;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(format => 'BASIC +PARTITION'));
