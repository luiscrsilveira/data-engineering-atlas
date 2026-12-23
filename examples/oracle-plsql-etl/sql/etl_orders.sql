CREATE OR REPLACE PACKAGE etl_orders AS
  -- loads one staging batch into the warehouse; running the same batch again changes nothing
  PROCEDURE load_batch(p_batch_id IN NUMBER);
END etl_orders;
/
CREATE OR REPLACE PACKAGE BODY etl_orders AS
  c_limit    CONSTANT PLS_INTEGER := 1000;   -- rows held in memory at a time
  c_new_from CONSTANT DATE := DATE '2025-01-01';
  c_open     CONSTANT DATE := DATE '9999-12-31';

  TYPE t_counts IS RECORD (
    rows_read      PLS_INTEGER := 0,
    rows_inserted  PLS_INTEGER := 0,
    rows_updated   PLS_INTEGER := 0,
    rows_unchanged PLS_INTEGER := 0,
    rows_rejected  PLS_INTEGER := 0
  );

  TYPE t_reject IS RECORD (row_no NUMBER, reason VARCHAR2(200));
  TYPE t_rejects IS TABLE OF t_reject INDEX BY PLS_INTEGER;

  PROCEDURE save_rejects(p_batch_id NUMBER, p_source VARCHAR2, p_rejects t_rejects) IS
  BEGIN
    FORALL i IN 1 .. p_rejects.COUNT
      INSERT INTO etl_reject (batch_id, source_table, row_no, reason)
      VALUES (p_batch_id, p_source, p_rejects(i).row_no, p_rejects(i).reason);
  END save_rejects;

  PROCEDURE log_run(p_batch_id NUMBER, p_source VARCHAR2, p_counts t_counts) IS
  BEGIN
    INSERT INTO etl_run (batch_id, source_table, status, rows_read, rows_inserted,
                         rows_updated, rows_unchanged, rows_rejected)
    VALUES (p_batch_id, p_source, 'SUCCESS', p_counts.rows_read, p_counts.rows_inserted,
            p_counts.rows_updated, p_counts.rows_unchanged, p_counts.rows_rejected);
  END log_run;

  -- autonomous: this commit survives the rollback of the load
  PROCEDURE log_failure(p_batch_id NUMBER, p_message VARCHAR2) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    INSERT INTO etl_run (batch_id, status, message) VALUES (p_batch_id, 'FAILED', p_message);
    COMMIT;
  END log_failure;

  -- action: N new customer, C changed (new version), F fix of this batch's version, U unchanged
  PROCEDURE load_customers(p_batch_id NUMBER, p_date DATE) IS
    CURSOR c_rows IS
      WITH parsed AS (
        SELECT row_no,
               TO_NUMBER(customer_id DEFAULT NULL ON CONVERSION ERROR) AS customer_id,
               customer_name, country_code
        FROM stg_customer
        WHERE batch_id = p_batch_id
      ), checked AS (
        SELECT p.*, co.country_name, co.region,
               CASE
                 WHEN p.customer_id IS NULL THEN 'customer id is not a number'
                 WHEN p.customer_id <> TRUNC(p.customer_id) OR p.customer_id NOT BETWEEN 1 AND 99999999
                   THEN 'customer id is not a whole number of up to 8 digits'
                 WHEN p.customer_name IS NULL THEN 'customer name is missing'
                 WHEN LENGTHB(p.customer_name) > 30 THEN 'customer name is longer than 30 bytes'
                 WHEN co.country_code IS NULL THEN 'unknown country code'
               END AS reason
        FROM parsed p
        LEFT JOIN ref_country co ON co.country_code = p.country_code
      ), ranked AS (
        -- among rows of the same customer, a valid one comes first
        SELECT c.*, ROW_NUMBER() OVER (PARTITION BY customer_id
                                       ORDER BY NVL2(reason, 1, 0), row_no) AS rn
        FROM checked c
      )
      SELECT r.row_no, r.customer_id, r.customer_name, r.country_name, r.region,
             NVL(r.reason, CASE WHEN r.rn > 1 THEN 'duplicate customer in the batch' END) AS reason,
             CASE
               WHEN d.customer_key IS NULL THEN 'N'
               -- DECODE treats two NULLs as equal
               WHEN DECODE(d.customer_name, r.customer_name, 0, 1) = 0
                AND DECODE(d.country_name, r.country_name, 0, 1) = 0 THEN 'U'
               WHEN d.valid_from = p_date THEN 'F'
               ELSE 'C'
             END AS action
      FROM ranked r
      LEFT JOIN dim_customer d ON d.customer_id = r.customer_id AND d.is_current = 'Y'
      ORDER BY r.row_no;

    TYPE t_rows IS TABLE OF c_rows%ROWTYPE;
    l_rows    t_rows;
    l_new     t_rows;
    l_changed t_rows;
    l_fixed   t_rows;
    l_rejects t_rejects;
    l_counts  t_counts;
  BEGIN
    OPEN c_rows;
    LOOP
      FETCH c_rows BULK COLLECT INTO l_rows LIMIT c_limit;
      EXIT WHEN l_rows.COUNT = 0;

      l_new := t_rows(); l_changed := t_rows(); l_fixed := t_rows();
      l_rejects.DELETE;
      FOR i IN 1 .. l_rows.COUNT LOOP
        IF l_rows(i).reason IS NOT NULL THEN
          l_rejects(l_rejects.COUNT + 1) := t_reject(l_rows(i).row_no, l_rows(i).reason);
        ELSIF l_rows(i).action = 'N' THEN
          l_new.EXTEND; l_new(l_new.COUNT) := l_rows(i);
        ELSIF l_rows(i).action = 'C' THEN
          l_changed.EXTEND; l_changed(l_changed.COUNT) := l_rows(i);
        ELSIF l_rows(i).action = 'F' THEN
          l_fixed.EXTEND; l_fixed(l_fixed.COUNT) := l_rows(i);
        ELSE
          l_counts.rows_unchanged := l_counts.rows_unchanged + 1;
        END IF;
      END LOOP;

      -- SCD type 2: close the current version first, then add the new one
      FORALL i IN 1 .. l_changed.COUNT
        UPDATE dim_customer SET valid_to = p_date, is_current = 'N'
        WHERE customer_id = l_changed(i).customer_id AND is_current = 'Y';

      FORALL i IN 1 .. l_changed.COUNT
        INSERT INTO dim_customer (customer_id, customer_name, country_name, region,
                                  valid_from, valid_to, is_current)
        VALUES (l_changed(i).customer_id, l_changed(i).customer_name, l_changed(i).country_name,
                l_changed(i).region, p_date, c_open, 'Y');

      FORALL i IN 1 .. l_new.COUNT
        INSERT INTO dim_customer (customer_id, customer_name, country_name, region,
                                  valid_from, valid_to, is_current)
        VALUES (l_new(i).customer_id, l_new(i).customer_name, l_new(i).country_name,
                l_new(i).region, c_new_from, c_open, 'Y');

      FORALL i IN 1 .. l_fixed.COUNT
        UPDATE dim_customer
        SET customer_name = l_fixed(i).customer_name,
            country_name = l_fixed(i).country_name, region = l_fixed(i).region
        WHERE customer_id = l_fixed(i).customer_id AND is_current = 'Y';

      save_rejects(p_batch_id, 'STG_CUSTOMER', l_rejects);

      l_counts.rows_read     := l_counts.rows_read + l_rows.COUNT;
      l_counts.rows_inserted := l_counts.rows_inserted + l_new.COUNT + l_changed.COUNT;
      l_counts.rows_updated  := l_counts.rows_updated + l_fixed.COUNT;
      l_counts.rows_rejected := l_counts.rows_rejected + l_rejects.COUNT;
    END LOOP;
    CLOSE c_rows;
    log_run(p_batch_id, 'STG_CUSTOMER', l_counts);
  END load_customers;

  -- action: I insert, U update, S same as the fact
  PROCEDURE load_lines(p_batch_id NUMBER) IS
    CURSOR c_rows IS
      WITH parsed AS (
        SELECT row_no,
               TO_NUMBER(order_id    DEFAULT NULL ON CONVERSION ERROR) AS order_id,
               TO_NUMBER(line_no     DEFAULT NULL ON CONVERSION ERROR) AS line_no,
               TO_NUMBER(customer_id DEFAULT NULL ON CONVERSION ERROR) AS customer_id,
               TO_NUMBER(product_id  DEFAULT NULL ON CONVERSION ERROR) AS product_id,
               TO_DATE(order_date DEFAULT NULL ON CONVERSION ERROR, 'FXYYYY-MM-DD') AS order_date,
               TO_NUMBER(quantity    DEFAULT NULL ON CONVERSION ERROR) AS quantity,
               TO_NUMBER(unit_price  DEFAULT NULL ON CONVERSION ERROR) AS unit_price
        FROM stg_order_line
        WHERE batch_id = p_batch_id
      ), checked AS (
        SELECT p.row_no, p.order_id, p.line_no, p.quantity, p.unit_price,
               d.date_key, c.customer_key, pr.product_key,
               CASE
                 WHEN p.order_id IS NULL OR p.line_no IS NULL THEN 'order id or line number is not a number'
                 -- the fact columns would round these without an error
                 WHEN p.order_id <> TRUNC(p.order_id) OR p.line_no <> TRUNC(p.line_no)
                   THEN 'order id or line number is not a whole number'
                 WHEN p.order_date IS NULL THEN 'order date is not YYYY-MM-DD'
                 WHEN p.quantity IS NULL OR p.quantity <= 0 OR p.quantity <> TRUNC(p.quantity)
                   THEN 'quantity is not a positive whole number'
                 WHEN p.unit_price IS NULL OR p.unit_price < 0 OR p.unit_price <> ROUND(p.unit_price, 2) THEN 'unit price is not a valid amount'
                 WHEN d.date_key IS NULL THEN 'date outside the date dimension'
                 WHEN c.customer_key IS NULL THEN 'unknown customer'
                 WHEN pr.product_key IS NULL THEN 'unknown product'
               END AS reason
        FROM parsed p
        LEFT JOIN dim_date d     ON d.full_date = p.order_date
        LEFT JOIN dim_customer c ON c.customer_id = p.customer_id
                                AND p.order_date >= c.valid_from AND p.order_date < c.valid_to
        LEFT JOIN dim_product pr ON pr.product_id = p.product_id
      ), ranked AS (
        -- among rows with the same key, a valid one comes first
        SELECT c.*, ROW_NUMBER() OVER (PARTITION BY order_id, line_no
                                       ORDER BY NVL2(reason, 1, 0), row_no) AS rn
        FROM checked c
      )
      SELECT r.row_no, r.order_id, r.line_no, r.date_key, r.customer_key, r.product_key,
             r.quantity, r.unit_price,
             NVL(r.reason, CASE WHEN r.rn > 1 THEN 'duplicate order line in the batch' END) AS reason,
             CASE
               WHEN f.order_id IS NULL THEN 'I'
               WHEN f.date_key = r.date_key AND f.customer_key = r.customer_key
                AND f.product_key = r.product_key AND f.quantity = r.quantity
                AND f.unit_price = r.unit_price THEN 'S'
               ELSE 'U'
             END AS action
      FROM ranked r
      LEFT JOIN fact_sales f ON f.order_id = r.order_id AND f.line_no = r.line_no
      ORDER BY r.row_no;

    TYPE t_rows IS TABLE OF c_rows%ROWTYPE;
    l_rows    t_rows;
    l_load    t_rows;
    l_rejects t_rejects;
    l_counts  t_counts;
    l_failed  PLS_INTEGER;

    e_bulk EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_bulk, -24381);

    PROCEDURE count_action(p_action VARCHAR2, p_step PLS_INTEGER) IS
    BEGIN
      IF p_action = 'I' THEN
        l_counts.rows_inserted := l_counts.rows_inserted + p_step;
      ELSE
        l_counts.rows_updated := l_counts.rows_updated + p_step;
      END IF;
    END count_action;
  BEGIN
    OPEN c_rows;
    LOOP
      FETCH c_rows BULK COLLECT INTO l_rows LIMIT c_limit;
      EXIT WHEN l_rows.COUNT = 0;

      l_load := t_rows();
      l_rejects.DELETE;
      FOR i IN 1 .. l_rows.COUNT LOOP
        IF l_rows(i).reason IS NOT NULL THEN
          l_rejects(l_rejects.COUNT + 1) := t_reject(l_rows(i).row_no, l_rows(i).reason);
        ELSIF l_rows(i).action = 'S' THEN
          l_counts.rows_unchanged := l_counts.rows_unchanged + 1;
        ELSE
          l_load.EXTEND; l_load(l_load.COUNT) := l_rows(i);
          count_action(l_rows(i).action, 1);
        END IF;
      END LOOP;

      BEGIN
        -- SAVE EXCEPTIONS: a row the database refuses does not stop the others
        FORALL i IN 1 .. l_load.COUNT SAVE EXCEPTIONS
          MERGE INTO fact_sales f
          USING (SELECT l_load(i).order_id AS order_id, l_load(i).line_no AS line_no FROM dual) s
          ON (f.order_id = s.order_id AND f.line_no = s.line_no)
          WHEN MATCHED THEN UPDATE SET
            f.date_key = l_load(i).date_key, f.customer_key = l_load(i).customer_key,
            f.product_key = l_load(i).product_key, f.quantity = l_load(i).quantity,
            f.unit_price = l_load(i).unit_price,
            f.amount = l_load(i).quantity * l_load(i).unit_price
          WHEN NOT MATCHED THEN INSERT
            (date_key, customer_key, product_key, order_id, line_no, quantity, unit_price, amount)
          VALUES
            (l_load(i).date_key, l_load(i).customer_key, l_load(i).product_key, s.order_id, s.line_no,
             l_load(i).quantity, l_load(i).unit_price, l_load(i).quantity * l_load(i).unit_price);
      EXCEPTION
        WHEN e_bulk THEN
          FOR j IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
            l_failed := SQL%BULK_EXCEPTIONS(j).ERROR_INDEX;
            count_action(l_load(l_failed).action, -1);
            l_rejects(l_rejects.COUNT + 1) := t_reject(
              l_load(l_failed).row_no, SQLERRM(-SQL%BULK_EXCEPTIONS(j).ERROR_CODE));
          END LOOP;
      END;

      save_rejects(p_batch_id, 'STG_ORDER_LINE', l_rejects);
      l_counts.rows_read     := l_counts.rows_read + l_rows.COUNT;
      l_counts.rows_rejected := l_counts.rows_rejected + l_rejects.COUNT;
    END LOOP;
    CLOSE c_rows;
    log_run(p_batch_id, 'STG_ORDER_LINE', l_counts);
  END load_lines;

  PROCEDURE load_batch(p_batch_id IN NUMBER) IS
    l_date  DATE;
    l_later PLS_INTEGER;
  BEGIN
    SELECT batch_date INTO l_date FROM etl_batch WHERE batch_id = p_batch_id;

    -- an older batch would put old values back
    SELECT COUNT(*) INTO l_later
    FROM etl_run r JOIN etl_batch b ON b.batch_id = r.batch_id
    WHERE r.status = 'SUCCESS' AND b.batch_date > l_date;
    IF l_later > 0 THEN
      RAISE_APPLICATION_ERROR(-20001, 'a later batch is already loaded');
    END IF;

    DELETE FROM etl_reject WHERE batch_id = p_batch_id;
    load_customers(p_batch_id, l_date);   -- dimensions before facts
    load_lines(p_batch_id);
    COMMIT;                               -- one commit: all of the batch or none of it
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      log_failure(p_batch_id, SUBSTR(SQLERRM, 1, 400));
      RAISE;
  END load_batch;
END etl_orders;
/
