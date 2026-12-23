-- synthetic and deterministic: ORA_HASH of the row number, no random seed to manage
INSERT INTO src_country VALUES
  ('US', 'United States', 'AMER'), ('BR', 'Brazil', 'AMER'), ('CA', 'Canada', 'AMER'),
  ('GB', 'United Kingdom', 'EMEA'), ('DE', 'Germany', 'EMEA'), ('PT', 'Portugal', 'EMEA'),
  ('JP', 'Japan', 'APAC'), ('AU', 'Australia', 'APAC');

INSERT INTO src_category VALUES
  (1, 'Electronics'), (2, 'Books'), (3, 'Home'), (4, 'Fashion'),
  (5, 'Toys'), (6, 'Sports'), (7, 'Beauty'), (8, 'Grocery');

-- regions: about 50% AMER, 30% EMEA, 20% APAC
INSERT INTO src_customer
SELECT LEVEL, 'Customer ' || LEVEL,
       DECODE(MOD(LEVEL, 10), 3, 'BR', 4, 'CA', 5, 'GB', 6, 'DE', 7, 'PT', 8, 'JP', 9, 'AU', 'US')
FROM dual CONNECT BY LEVEL <= 100000;

INSERT INTO src_product
SELECT LEVEL, 'Product ' || LEVEL, 1 + MOD(LEVEL, 8), 5 + ORA_HASH(LEVEL, 49500, 7) / 100
FROM dual CONNECT BY LEVEL <= 1000;

-- 500,000 orders over 2025 and 2026
INSERT INTO src_order
WITH n AS (
  SELECT (a.i - 1) * 1000 + b.i AS id
  FROM (SELECT LEVEL i FROM dual CONNECT BY LEVEL <= 500) a
  CROSS JOIN (SELECT LEVEL i FROM dual CONNECT BY LEVEL <= 1000) b
)
SELECT id,
       1 + ORA_HASH(id, 99999, 5),
       DATE '2025-01-01' + ORA_HASH(id, 729, 1),
       5 + ORA_HASH(id, 2500, 6) / 100
FROM n;

-- 1 to 7 lines per order
INSERT INTO src_order_item
WITH l AS (SELECT LEVEL line_no FROM dual CONNECT BY LEVEL <= 7)
SELECT o.order_id,
       l.line_no,
       p.product_id,
       1 + ORA_HASH(o.order_id * 10 + l.line_no, 4, 4),
       p.list_price
FROM src_order o
JOIN l ON l.line_no <= 1 + ORA_HASH(o.order_id, 6, 2)
JOIN src_product p ON p.product_id = 1 + ORA_HASH(o.order_id * 10 + l.line_no, 999, 3);

COMMIT;
