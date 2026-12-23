-- synthetic and deterministic: ORA_HASH of the row number, no random seed to manage
INSERT INTO ref_country VALUES
  ('US', 'United States', 'AMER'), ('BR', 'Brazil', 'AMER'), ('CA', 'Canada', 'AMER'),
  ('GB', 'United Kingdom', 'EMEA'), ('DE', 'Germany', 'EMEA'), ('PT', 'Portugal', 'EMEA'),
  ('JP', 'Japan', 'APAC'), ('AU', 'Australia', 'APAC');

INSERT INTO dim_date
SELECT TO_NUMBER(TO_CHAR(d, 'YYYYMMDD')), d
FROM (SELECT DATE '2025-01-01' + LEVEL - 1 AS d
      FROM dual CONNECT BY LEVEL <= DATE '2028-01-01' - DATE '2025-01-01');

INSERT INTO dim_product
SELECT LEVEL, LEVEL, 'Product ' || LEVEL, 5 + ORA_HASH(LEVEL, 49500, 7) / 100
FROM dual CONNECT BY LEVEL <= 100;

INSERT INTO etl_batch VALUES (1, DATE '2026-07-01'), (2, DATE '2026-08-01');

-- batch 1, the initial load: 10,000 customers and 100,000 lines of orders from January to June
INSERT INTO stg_customer
SELECT 1, LEVEL, LEVEL, 'Customer ' || LEVEL,
       DECODE(MOD(LEVEL, 10), 3, 'BR', 4, 'CA', 5, 'GB', 6, 'DE', 7, 'PT', 8, 'JP', 9, 'AU', 'US')
FROM dual CONNECT BY LEVEL <= 10000;

INSERT INTO stg_order_line
WITH n AS (
  SELECT LEVEL AS row_no, TRUNC((LEVEL - 1) / 4) + 1 AS order_id, MOD(LEVEL - 1, 4) + 1 AS line_no
  FROM dual CONNECT BY LEVEL <= 100000
)
SELECT 1, n.row_no, n.order_id, n.line_no,
       1 + ORA_HASH(n.order_id, 9999, 5),
       p.product_id,
       TO_CHAR(DATE '2026-01-01' + ORA_HASH(n.order_id, 180, 1), 'YYYY-MM-DD'),
       1 + ORA_HASH(n.row_no, 4, 4),
       TO_CHAR(p.list_price, 'FM99990.00')
FROM n
JOIN dim_product p ON p.product_id = 1 + ORA_HASH(n.row_no, 99, 3);

-- batch 2, customers: 200 moved, 100 sent again unchanged, 50 new ones
INSERT INTO stg_customer
SELECT 2, row_no, customer_id, customer_name,
       CASE WHEN row_no > 200 THEN country_code WHEN country_code = 'US' THEN 'PT' ELSE 'US' END
FROM stg_customer
WHERE batch_id = 1 AND row_no <= 300;

INSERT INTO stg_customer
SELECT 2, 300 + LEVEL, 10000 + LEVEL, 'Customer ' || (10000 + LEVEL), 'BR'
FROM dual CONNECT BY LEVEL <= 50;

-- batch 2, customers that must be rejected
INSERT INTO stg_customer VALUES
  (2, 351, '10051', 'Customer 10051', 'XX'),
  (2, 352, '10052', NULL,             'US'),
  (2, 353, 'ABC',   'Customer ABC',   'US');

-- batch 2, lines: 5,000 new ones from July
INSERT INTO stg_order_line
WITH n AS (
  SELECT LEVEL AS row_no, TRUNC((LEVEL - 1) / 4) + 25001 AS order_id, MOD(LEVEL - 1, 4) + 1 AS line_no
  FROM dual CONNECT BY LEVEL <= 5000
)
SELECT 2, n.row_no, n.order_id, n.line_no,
       1 + ORA_HASH(n.order_id, 10049, 5),
       p.product_id,
       TO_CHAR(DATE '2026-07-01' + ORA_HASH(n.order_id, 30, 1), 'YYYY-MM-DD'),
       1 + ORA_HASH(n.row_no, 4, 4),
       TO_CHAR(p.list_price, 'FM99990.00')
FROM n
JOIN dim_product p ON p.product_id = 1 + ORA_HASH(n.row_no, 99, 3);

-- 100 lines of batch 1 with a corrected quantity and 100 sent again as they were
INSERT INTO stg_order_line
SELECT 2, 5000 + row_no, order_id, line_no, customer_id, product_id, order_date,
       CASE WHEN row_no <= 100 THEN TO_CHAR(TO_NUMBER(quantity) + 1) ELSE quantity END,
       unit_price
FROM stg_order_line
WHERE batch_id = 1 AND row_no <= 200;

-- customer 1 moves on 2026-08-01: one order the day before, one on the day
INSERT INTO stg_order_line VALUES
  (2, 5201, '30001', '1', '1', '1', '2026-07-31', '1', '10.00'),
  (2, 5202, '30002', '1', '1', '1', '2026-08-01', '1', '10.00');

-- lines that must be rejected, one reason each
INSERT INTO stg_order_line VALUES
  (2, 5203, '40001', '1', '1',      '1',   '2026-13-45', '1',    '10.00'),
  (2, 5204, '40002', '1', '1',      '1',   '2026-07-10', 'two',  '10.00'),
  (2, 5205, '40003', '1', '999999', '1',   '2026-07-10', '1',    '10.00'),
  (2, 5206, '40004', '1', '1',      '999', '2026-07-10', '1',    '10.00'),
  (2, 5207, '40005', '1', '1',      '1',   '2031-01-01', '1',    '10.00'),
  (2, 5208, '25001', '1', '1',      '1',   '2026-07-10', '1',    '10.00'),
  (2, 5209, '40006', '1', '1',      '1',   '2026-07-10', '1000', '10.00'),
  (2, 5210, '40007', '1', '10051',  '1',   '2026-07-10', '1',    '10.00');

COMMIT;
