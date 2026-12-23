-- rows, quantity and amount must match the order system
SELECT 'source' AS table_name, COUNT(*) AS line_count, SUM(quantity) AS quantity,
       SUM(quantity * unit_price) AS revenue
FROM src_order_item
UNION ALL
SELECT 'star', COUNT(*), SUM(quantity), SUM(amount) FROM fact_sales
ORDER BY 1;

-- is the grain respected?
SELECT order_id, line_no, COUNT(*) FROM fact_sales
GROUP BY order_id, line_no
HAVING COUNT(*) > 1;

-- lines of the order system that did not reach the fact table
SELECT COUNT(*) AS missing_lines
FROM src_order_item i
WHERE NOT EXISTS (SELECT 1 FROM fact_sales f
                  WHERE f.order_id = i.order_id AND f.line_no = i.line_no);
