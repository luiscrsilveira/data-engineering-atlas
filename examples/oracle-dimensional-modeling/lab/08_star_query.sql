-- the question of step 2, on the star
SELECT /*+ gather_plan_statistics */ c.region, p.category_name, SUM(f.amount) AS revenue
FROM fact_sales f
JOIN dim_date d     ON d.date_key = f.date_key
JOIN dim_customer c ON c.customer_key = f.customer_key
JOIN dim_product p  ON p.product_key = f.product_key
WHERE d.year = 2026
GROUP BY c.region, p.category_name
ORDER BY c.region, p.category_name;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(FORMAT => 'IOSTATS LAST'));
