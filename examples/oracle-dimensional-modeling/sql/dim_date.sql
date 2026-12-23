-- one row per calendar day, 2025 to 2027
CREATE TABLE dim_date (
  date_key   NUMBER(8)   PRIMARY KEY,   -- yyyymmdd
  full_date  DATE        NOT NULL,
  year       NUMBER(4)   NOT NULL,
  quarter    NUMBER(1)   NOT NULL,
  month      NUMBER(2)   NOT NULL,
  month_name VARCHAR2(9) NOT NULL,
  day_name   VARCHAR2(9) NOT NULL
);

INSERT INTO dim_date
SELECT TO_NUMBER(TO_CHAR(d, 'YYYYMMDD')),
       d,
       EXTRACT(YEAR FROM d),
       TO_NUMBER(TO_CHAR(d, 'Q')),
       EXTRACT(MONTH FROM d),
       TO_CHAR(d, 'fmMonth', 'NLS_DATE_LANGUAGE=ENGLISH'),
       TO_CHAR(d, 'fmDay', 'NLS_DATE_LANGUAGE=ENGLISH')
FROM (SELECT DATE '2025-01-01' + LEVEL - 1 AS d
      FROM dual CONNECT BY LEVEL <= DATE '2028-01-01' - DATE '2025-01-01');

COMMIT;
