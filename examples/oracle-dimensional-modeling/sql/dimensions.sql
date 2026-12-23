-- denormalized dimensions with surrogate keys, assigned in source key order
CREATE TABLE dim_customer (
  customer_key  NUMBER(8)    PRIMARY KEY,
  customer_id   NUMBER(8)    NOT NULL,
  customer_name VARCHAR2(30) NOT NULL,
  country_name  VARCHAR2(20) NOT NULL,
  region        VARCHAR2(4)  NOT NULL,
  valid_from    DATE         NOT NULL,
  valid_to      DATE         NOT NULL,
  is_current    VARCHAR2(1)  NOT NULL
);

CREATE TABLE dim_product (
  product_key   NUMBER(6)    PRIMARY KEY,
  product_id    NUMBER(6)    NOT NULL,
  product_name  VARCHAR2(30) NOT NULL,
  category_name VARCHAR2(20) NOT NULL,
  list_price    NUMBER(8,2)  NOT NULL
);

INSERT INTO dim_customer
SELECT ROW_NUMBER() OVER (ORDER BY cu.customer_id),
       cu.customer_id, cu.customer_name, co.country_name, co.region,
       DATE '2025-01-01', DATE '9999-12-31', 'Y'
FROM src_customer cu
JOIN src_country co ON co.country_code = cu.country_code;

INSERT INTO dim_product
SELECT ROW_NUMBER() OVER (ORDER BY p.product_id),
       p.product_id, p.product_name, ca.category_name, p.list_price
FROM src_product p
JOIN src_category ca ON ca.category_id = p.category_id;

COMMIT;
