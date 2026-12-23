-- a sale of 2027 arrives and there is no partition for it
INSERT INTO fact_sales VALUES (2000001, DATE '2027-01-15', 'AMER', 1, 1, 1, 10);

ALTER TABLE fact_sales ADD PARTITION q2027_1 VALUES LESS THAN (DATE '2027-04-01');

SELECT subpartition_name FROM user_tab_subpartitions
WHERE table_name = 'FACT_SALES' AND partition_name = 'Q2027_1' ORDER BY subpartition_name;

INSERT INTO fact_sales VALUES (2000001, DATE '2027-01-15', 'AMER', 1, 1, 1, 10);
ROLLBACK;
