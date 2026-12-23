@/sql/fact.sql
EXEC DBMS_STATS.GATHER_SCHEMA_STATS(USER)

-- order 1 again, now as facts
SELECT date_key, customer_key, product_key, order_id, line_no, quantity, unit_price, amount
FROM fact_sales
WHERE order_id = 1
ORDER BY line_no;
