@/sql/dim_date.sql

SELECT date_key, full_date, year, quarter, month, month_name, day_name
FROM dim_date
WHERE date_key BETWEEN 20261230 AND 20270102
ORDER BY date_key;
