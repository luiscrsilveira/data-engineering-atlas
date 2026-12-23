@/sql/etl_orders.sql

SHOW ERRORS PACKAGE BODY etl_orders
SELECT object_name, object_type, status FROM user_objects
WHERE object_name = 'ETL_ORDERS' ORDER BY object_type;
