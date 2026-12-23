-- freight belongs to the order. What happens to it after a join with the lines?
SELECT SUM(freight) AS freight FROM src_order;

SELECT SUM(o.freight) AS freight
FROM src_order o
JOIN src_order_item i ON i.order_id = o.order_id;

-- order 1: the same freight repeats on every line
SELECT o.order_id, i.line_no, o.freight
FROM src_order o
JOIN src_order_item i ON i.order_id = o.order_id
WHERE o.order_id = 1
ORDER BY i.line_no;
