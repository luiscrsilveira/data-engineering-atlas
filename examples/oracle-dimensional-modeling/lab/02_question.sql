-- revenue by region and category in 2026, on the order system
EXEC DBMS_STATS.GATHER_SCHEMA_STATS(USER)

SELECT /*+ gather_plan_statistics */ co.region, ca.category_name,
       SUM(i.quantity * i.unit_price) AS revenue
FROM src_order_item i
JOIN src_order o     ON o.order_id = i.order_id
JOIN src_customer cu ON cu.customer_id = o.customer_id
JOIN src_country co  ON co.country_code = cu.country_code
JOIN src_product p   ON p.product_id = i.product_id
JOIN src_category ca ON ca.category_id = p.category_id
WHERE o.order_date >= DATE '2026-01-01' AND o.order_date < DATE '2027-01-01'
GROUP BY co.region, ca.category_name
ORDER BY co.region, ca.category_name;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(FORMAT => 'IOSTATS LAST'));
