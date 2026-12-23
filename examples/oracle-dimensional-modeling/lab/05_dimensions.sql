@/sql/dimensions.sql

SELECT customer_key, customer_id, customer_name, country_name, region, is_current
FROM dim_customer
WHERE customer_id IN (41, 42, 43)
ORDER BY customer_key;

SELECT product_key, product_id, product_name, category_name, list_price
FROM dim_product
WHERE product_id <= 3
ORDER BY product_key;
