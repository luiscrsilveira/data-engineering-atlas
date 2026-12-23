-- DML error logging: the built-in alternative for a single SQL statement, on a scratch copy
CREATE TABLE fact_sales_demo AS SELECT order_id, line_no, quantity FROM fact_sales WHERE 1 = 0;
EXEC DBMS_ERRLOG.CREATE_ERROR_LOG('FACT_SALES_DEMO')

INSERT INTO fact_sales_demo
SELECT TO_NUMBER(order_id), TO_NUMBER(line_no), quantity
FROM stg_order_line
WHERE batch_id = 2 AND row_no IN (5201, 5202, 5209)
LOG ERRORS INTO err$_fact_sales_demo ('batch 2') REJECT LIMIT UNLIMITED;

ROLLBACK;

SELECT COUNT(*) AS rows_in_table FROM fact_sales_demo;
SELECT ora_err_tag$, order_id, quantity, ora_err_mesg$ FROM err$_fact_sales_demo;
