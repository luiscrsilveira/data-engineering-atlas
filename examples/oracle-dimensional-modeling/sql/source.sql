-- normalized order system (OLTP); children are dropped before parents
DROP TABLE IF EXISTS fact_sales PURGE;
DROP TABLE IF EXISTS dim_date PURGE;
DROP TABLE IF EXISTS dim_customer PURGE;
DROP TABLE IF EXISTS dim_product PURGE;
DROP TABLE IF EXISTS src_order_item PURGE;
DROP TABLE IF EXISTS src_order PURGE;
DROP TABLE IF EXISTS src_product PURGE;
DROP TABLE IF EXISTS src_customer PURGE;
DROP TABLE IF EXISTS src_category PURGE;
DROP TABLE IF EXISTS src_country PURGE;

CREATE TABLE src_country (
  country_code VARCHAR2(2)  PRIMARY KEY,
  country_name VARCHAR2(20) NOT NULL,
  region       VARCHAR2(4)  NOT NULL
);

CREATE TABLE src_category (
  category_id   NUMBER(2)    PRIMARY KEY,
  category_name VARCHAR2(20) NOT NULL
);

CREATE TABLE src_customer (
  customer_id   NUMBER(8)    PRIMARY KEY,
  customer_name VARCHAR2(30) NOT NULL,
  country_code  VARCHAR2(2)  NOT NULL REFERENCES src_country
);

CREATE TABLE src_product (
  product_id   NUMBER(6)    PRIMARY KEY,
  product_name VARCHAR2(30) NOT NULL,
  category_id  NUMBER(2)    NOT NULL REFERENCES src_category,
  list_price   NUMBER(8,2)  NOT NULL
);

CREATE TABLE src_order (
  order_id    NUMBER(10)  PRIMARY KEY,
  customer_id NUMBER(8)   NOT NULL REFERENCES src_customer,
  order_date  DATE        NOT NULL,
  freight     NUMBER(8,2) NOT NULL
);

CREATE TABLE src_order_item (
  order_id   NUMBER(10)  NOT NULL REFERENCES src_order,
  line_no    NUMBER(2)   NOT NULL,
  product_id NUMBER(6)   NOT NULL REFERENCES src_product,
  quantity   NUMBER(3)   NOT NULL,
  unit_price NUMBER(8,2) NOT NULL,
  PRIMARY KEY (order_id, line_no)
);
