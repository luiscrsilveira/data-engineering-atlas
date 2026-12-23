SELECT customer_key, country_name, valid_from, valid_to, is_current
FROM dim_customer WHERE customer_id = 1 ORDER BY valid_from;

-- one order before the move and one on the day of the move
SELECT f.order_id AS order_no, d.full_date, f.customer_key, c.country_name
FROM fact_sales f
JOIN dim_date d     ON d.date_key = f.date_key
JOIN dim_customer c ON c.customer_key = f.customer_key
WHERE f.order_id IN (30001, 30002) ORDER BY 1;
