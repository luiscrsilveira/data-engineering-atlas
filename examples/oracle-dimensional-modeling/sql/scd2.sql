-- customer 42 moves from the United States to Portugal on 2027-01-01
UPDATE src_customer SET country_code = 'PT' WHERE customer_id = 42;

-- SCD type 2: close the current version ...
UPDATE dim_customer SET valid_to = DATE '2027-01-01', is_current = 'N'
WHERE customer_id = 42 AND is_current = 'Y';

-- ... and add a new one, with a new surrogate key
INSERT INTO dim_customer
SELECT (SELECT MAX(customer_key) + 1 FROM dim_customer),
       cu.customer_id, cu.customer_name, co.country_name, co.region,
       DATE '2027-01-01', DATE '9999-12-31', 'Y'
FROM src_customer cu
JOIN src_country co ON co.country_code = cu.country_code
WHERE cu.customer_id = 42;

-- two orders placed after the move
INSERT INTO src_order VALUES
  (500001, 42, DATE '2027-01-01', 12.50), (500002, 42, DATE '2027-01-15', 7.90);

INSERT INTO src_order_item
SELECT o.order_id, p.product_id, p.product_id, 1, p.list_price
FROM src_order o
CROSS JOIN src_product p
WHERE o.order_id IN (500001, 500002) AND p.product_id IN (1, 2);

INSERT INTO fact_sales
SELECT d.date_key, c.customer_key, p.product_key,
       i.order_id, i.line_no, i.quantity, i.unit_price, i.quantity * i.unit_price
FROM src_order_item i
JOIN src_order o    ON o.order_id = i.order_id
JOIN dim_date d     ON d.full_date = o.order_date
JOIN dim_customer c ON c.customer_id = o.customer_id
                   AND o.order_date >= c.valid_from AND o.order_date < c.valid_to
JOIN dim_product p  ON p.product_id = i.product_id
WHERE o.order_id IN (500001, 500002);

COMMIT;
