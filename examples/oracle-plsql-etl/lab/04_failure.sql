-- on purpose: this rule refuses the new version of a customer who moves to AMER
ALTER TABLE dim_customer ADD CONSTRAINT lab_fail
  CHECK (region <> 'AMER' OR valid_from < DATE '2026-08-01');

EXEC etl_orders.load_batch(2)

ALTER TABLE dim_customer DROP CONSTRAINT lab_fail;

SELECT COUNT(*) AS versions, COUNT(CASE is_current WHEN 'N' THEN 1 END) AS closed FROM dim_customer;
SELECT batch_id, status, message FROM etl_run WHERE status = 'FAILED';
