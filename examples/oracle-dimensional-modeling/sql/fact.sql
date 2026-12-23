-- grain: one row per order line
CREATE TABLE fact_sales (
  date_key     NUMBER(8)    NOT NULL REFERENCES dim_date,
  customer_key NUMBER(8)    NOT NULL REFERENCES dim_customer,
  product_key  NUMBER(6)    NOT NULL REFERENCES dim_product,
  order_id     NUMBER(10)   NOT NULL,   -- degenerate dimension
  line_no      NUMBER(2)    NOT NULL,
  quantity     NUMBER(3)    NOT NULL,
  unit_price   NUMBER(8,2)  NOT NULL,
  amount       NUMBER(12,2) NOT NULL,
  PRIMARY KEY (order_id, line_no)
);

-- look up the surrogate keys; the customer version is the one valid on the order date
INSERT INTO fact_sales
SELECT d.date_key, c.customer_key, p.product_key,
       i.order_id, i.line_no, i.quantity, i.unit_price, i.quantity * i.unit_price
FROM src_order_item i
JOIN src_order o    ON o.order_id = i.order_id
JOIN dim_date d     ON d.full_date = o.order_date
JOIN dim_customer c ON c.customer_id = o.customer_id
                   AND o.order_date >= c.valid_from AND o.order_date < c.valid_to
JOIN dim_product p  ON p.product_id = i.product_id;

COMMIT;
