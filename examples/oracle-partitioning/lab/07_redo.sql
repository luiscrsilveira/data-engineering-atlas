-- remove the same slice twice and measure the redo written by your session
VARIABLE before NUMBER
BEGIN
  SELECT m.value INTO :before FROM v$mystat m JOIN v$statname n ON n.statistic# = m.statistic#
  WHERE n.name = 'redo size';
END;
/
DELETE FROM fact_sales SUBPARTITION (q2026_4_amer);
SELECT m.value - :before AS delete_redo_bytes
FROM v$mystat m JOIN v$statname n ON n.statistic# = m.statistic# WHERE n.name = 'redo size';
ROLLBACK;

BEGIN
  SELECT m.value INTO :before FROM v$mystat m JOIN v$statname n ON n.statistic# = m.statistic#
  WHERE n.name = 'redo size';
END;
/
ALTER TABLE fact_sales TRUNCATE SUBPARTITION q2026_4_amer UPDATE INDEXES;
SELECT m.value - :before AS truncate_redo_bytes
FROM v$mystat m JOIN v$statname n ON n.statistic# = m.statistic# WHERE n.name = 'redo size';

SELECT index_name, status, orphaned_entries FROM user_indexes
WHERE index_name = 'IX_ORDER_GLOBAL';

EXEC DBMS_PART.CLEANUP_GIDX(USER, 'FACT_SALES')

SELECT index_name, status, orphaned_entries FROM user_indexes
WHERE index_name = 'IX_ORDER_GLOBAL';
