-- local: one index segment per subpartition, maintained together with it
CREATE INDEX ix_section_local ON vote_section (city_code, zone_no, section_no) LOCAL;
-- global: a single B-tree over all subpartitions
CREATE INDEX ix_candidate_global ON vote_section (vote_number, office_code) GLOBAL;
-- same rows without partitioning, for comparison
CREATE TABLE vote_section_heap AS SELECT * FROM vote_section;
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'VOTE_SECTION');
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'VOTE_SECTION_HEAP');
END;
/
