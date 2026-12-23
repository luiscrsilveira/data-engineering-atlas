-- staging, warehouse and control tables; children are dropped before parents
DROP TABLE IF EXISTS fact_sales_demo PURGE;
DROP TABLE IF EXISTS err$_fact_sales_demo PURGE;
DROP TABLE IF EXISTS fact_sales PURGE;
DROP TABLE IF EXISTS dim_date PURGE;
DROP TABLE IF EXISTS dim_customer PURGE;
DROP TABLE IF EXISTS dim_product PURGE;
DROP TABLE IF EXISTS ref_country PURGE;
DROP TABLE IF EXISTS stg_customer PURGE;
DROP TABLE IF EXISTS stg_order_line PURGE;
DROP TABLE IF EXISTS etl_reject PURGE;
DROP TABLE IF EXISTS etl_run PURGE;
DROP TABLE IF EXISTS etl_batch PURGE;

-- staging takes whatever arrives: text columns, no constraint on the content
CREATE TABLE stg_customer (
  batch_id      NUMBER(4)     NOT NULL,
  row_no        NUMBER(8)     NOT NULL,
  customer_id   VARCHAR2(40),
  customer_name VARCHAR2(40),
  country_code  VARCHAR2(40),
  PRIMARY KEY (batch_id, row_no)
);

CREATE TABLE stg_order_line (
  batch_id    NUMBER(4)     NOT NULL,
  row_no      NUMBER(8)     NOT NULL,
  order_id    VARCHAR2(40),
  line_no     VARCHAR2(40),
  customer_id VARCHAR2(40),
  product_id  VARCHAR2(40),
  order_date  VARCHAR2(40),
  quantity    VARCHAR2(40),
  unit_price  VARCHAR2(40),
  PRIMARY KEY (batch_id, row_no)
);

CREATE TABLE ref_country (
  country_code VARCHAR2(2)  PRIMARY KEY,
  country_name VARCHAR2(20) NOT NULL,
  region       VARCHAR2(4)  NOT NULL
);

CREATE TABLE dim_date (
  date_key  NUMBER(8) PRIMARY KEY,   -- yyyymmdd
  full_date DATE      NOT NULL UNIQUE
);

CREATE TABLE dim_product (
  product_key  NUMBER(6)    PRIMARY KEY,
  product_id   NUMBER(6)    NOT NULL UNIQUE,
  product_name VARCHAR2(30) NOT NULL,
  list_price   NUMBER(8,2)  NOT NULL
);

-- SCD type 2: one row per version of a customer
CREATE TABLE dim_customer (
  customer_key  NUMBER(8)    GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  customer_id   NUMBER(8)    NOT NULL,
  customer_name VARCHAR2(30) NOT NULL,
  country_name  VARCHAR2(20) NOT NULL,
  region        VARCHAR2(4)  NOT NULL,
  valid_from    DATE         NOT NULL,
  valid_to      DATE         NOT NULL,
  is_current    VARCHAR2(1)  NOT NULL,
  UNIQUE (customer_id, valid_from)
);

CREATE TABLE fact_sales (
  date_key     NUMBER(8)    NOT NULL REFERENCES dim_date,
  customer_key NUMBER(8)    NOT NULL REFERENCES dim_customer,
  product_key  NUMBER(6)    NOT NULL REFERENCES dim_product,
  order_id     NUMBER(10)   NOT NULL,
  line_no      NUMBER(2)    NOT NULL,
  quantity     NUMBER(3)    NOT NULL,
  unit_price   NUMBER(8,2)  NOT NULL,
  amount       NUMBER(12,2) NOT NULL,
  PRIMARY KEY (order_id, line_no)
);

-- the date a batch was extracted: changes in it take effect on this day
CREATE TABLE etl_batch (
  batch_id   NUMBER(4) PRIMARY KEY,
  batch_date DATE      NOT NULL
);

-- one row per rejected staging row
CREATE TABLE etl_reject (
  batch_id     NUMBER(4)      NOT NULL,
  source_table VARCHAR2(20)   NOT NULL,
  row_no       NUMBER(8)      NOT NULL,
  reason       VARCHAR2(200)  NOT NULL,
  PRIMARY KEY (batch_id, source_table, row_no)
);

-- one row per source and run, or one row for a run that failed
CREATE TABLE etl_run (
  run_no         NUMBER(6) GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  batch_id       NUMBER(4)    NOT NULL,
  source_table   VARCHAR2(20),
  status         VARCHAR2(7)  NOT NULL,
  rows_read      NUMBER(8),
  rows_inserted  NUMBER(8),
  rows_updated   NUMBER(8),
  rows_unchanged NUMBER(8),
  rows_rejected  NUMBER(8),
  message        VARCHAR2(400)
);
