-- run once; to repeat it, run steps 1 to 6 again
@/sql/scd2.sql

SELECT customer_key, customer_id, country_name, region,
       valid_from, valid_to, is_current
FROM dim_customer
WHERE customer_id = 42
ORDER BY customer_key;

-- customer 42 on the star: each sale keeps the region of its date
SELECT d.year, c.region, SUM(f.amount) AS revenue
FROM fact_sales f
JOIN dim_date d     ON d.date_key = f.date_key
JOIN dim_customer c ON c.customer_key = f.customer_key
WHERE c.customer_id = 42
GROUP BY d.year, c.region
ORDER BY d.year, c.region;

-- the same question on the order system, which only knows the current country
SELECT EXTRACT(YEAR FROM o.order_date) AS year, co.region,
       SUM(i.quantity * i.unit_price) AS revenue
FROM src_order_item i
JOIN src_order o     ON o.order_id = i.order_id
JOIN src_customer cu ON cu.customer_id = o.customer_id
JOIN src_country co  ON co.country_code = cu.country_code
WHERE cu.customer_id = 42
GROUP BY EXTRACT(YEAR FROM o.order_date), co.region
ORDER BY 1, 2;
