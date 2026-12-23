-- create the order system and generate its data
@/sql/source.sql
@/sql/data.sql

SELECT 'src_customer' AS table_name, COUNT(*) AS row_count FROM src_customer
UNION ALL SELECT 'src_product', COUNT(*) FROM src_product
UNION ALL SELECT 'src_order', COUNT(*) FROM src_order
UNION ALL SELECT 'src_order_item', COUNT(*) FROM src_order_item
ORDER BY 1;

-- one order and its lines
SELECT o.order_id, o.customer_id, o.order_date, o.freight,
       i.line_no, i.product_id, i.quantity, i.unit_price
FROM src_order o
JOIN src_order_item i ON i.order_id = o.order_id
WHERE o.order_id = 1
ORDER BY i.line_no;
