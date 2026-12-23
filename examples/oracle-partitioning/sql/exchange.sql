-- reload one subpartition through a staging table: the two data segments are swapped.
-- WITH VALIDATION (the default) still reads the staging rows, and
-- UPDATE GLOBAL INDEXES maintains the global index for them.
CREATE TABLE vote_section_stage FOR EXCHANGE WITH TABLE vote_section;
INSERT /*+ APPEND */ INTO vote_section_stage
  SELECT * FROM vote_section_heap WHERE election_year = 2022 AND state = 'AC';
COMMIT;
CREATE INDEX ix_stage ON vote_section_stage (city_code, zone_no, section_no);
ALTER TABLE vote_section EXCHANGE SUBPARTITION p2022_ac WITH TABLE vote_section_stage
  INCLUDING INDEXES UPDATE GLOBAL INDEXES;
DROP TABLE vote_section_stage PURGE;
