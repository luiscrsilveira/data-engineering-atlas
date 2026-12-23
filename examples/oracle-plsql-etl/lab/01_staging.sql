SET FEEDBACK OFF
@/sql/schema.sql
SET FEEDBACK ON
@/sql/data.sql

SELECT batch_id, COUNT(*) AS customers FROM stg_customer GROUP BY batch_id ORDER BY 1;
SELECT batch_id, COUNT(*) AS order_lines FROM stg_order_line GROUP BY batch_id ORDER BY 1;

-- staging accepted these: the columns are text and have no rules
SELECT row_no, customer_id, customer_name, country_code FROM stg_customer
WHERE batch_id = 2 AND row_no > 350 ORDER BY row_no;

SELECT row_no, order_id, customer_id, product_id, order_date, quantity FROM stg_order_line
WHERE batch_id = 2 AND row_no >= 5203 ORDER BY row_no;
