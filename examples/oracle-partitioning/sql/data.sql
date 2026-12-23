-- synthetic and deterministic: ORA_HASH of the row number, no random seed to manage
INSERT INTO dim_product
SELECT LEVEL,
       DECODE(MOD(LEVEL, 8), 0, 'Electronics', 1, 'Books', 2, 'Home', 3, 'Fashion',
                             4, 'Toys', 5, 'Sports', 6, 'Beauty', 'Grocery'),
       5 + ORA_HASH(LEVEL, 49500, 7) / 100
FROM dual CONNECT BY LEVEL <= 1000;

-- regions: about 50% AMER, 30% EMEA, 20% APAC
INSERT INTO dim_customer
SELECT LEVEL,
       CASE WHEN MOD(LEVEL, 10) < 5 THEN 'AMER' WHEN MOD(LEVEL, 10) < 8 THEN 'EMEA' ELSE 'APAC' END
FROM dual CONNECT BY LEVEL <= 100000;
COMMIT;

-- 2,000,000 order lines over 2025 and 2026
INSERT /*+ APPEND */ INTO fact_sales
WITH n AS (
  SELECT (a.i - 1) * 2000 + b.i AS id
  FROM (SELECT LEVEL i FROM dual CONNECT BY LEVEL <= 1000) a
  CROSS JOIN (SELECT LEVEL i FROM dual CONNECT BY LEVEL <= 2000) b
)
SELECT n.id,
       DATE '2025-01-01' + ORA_HASH(n.id, 729, 1),
       c.region,
       c.customer_id,
       p.product_id,
       1 + ORA_HASH(n.id, 4, 4),
       (1 + ORA_HASH(n.id, 4, 4)) * p.list_price
FROM n
JOIN dim_customer c ON c.customer_id = 1 + ORA_HASH(n.id, 99999, 2)
JOIN dim_product p ON p.product_id = 1 + ORA_HASH(n.id, 999, 3);
COMMIT;
