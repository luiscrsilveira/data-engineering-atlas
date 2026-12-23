DROP TABLE IF EXISTS vote_section PURGE;
DROP TABLE IF EXISTS vote_section_heap PURGE;
DROP TABLE IF EXISTS vote_section_stage PURGE;

CREATE TABLE vote_section (
  election_year NUMBER(4) NOT NULL,
  state         CHAR(2)   NOT NULL,
  round_no      NUMBER(1) NOT NULL,
  office_code   NUMBER(2) NOT NULL,
  city_code     NUMBER(5) NOT NULL,
  zone_no       NUMBER(4) NOT NULL,
  section_no    NUMBER(4) NOT NULL,
  vote_number   NUMBER(6) NOT NULL,
  votes         NUMBER(6) NOT NULL
)
PARTITION BY RANGE (election_year)
SUBPARTITION BY LIST (state)
SUBPARTITION TEMPLATE (
  SUBPARTITION ac VALUES ('AC'),
  SUBPARTITION ap VALUES ('AP'),
  SUBPARTITION rr VALUES ('RR')
) (
  PARTITION p2018 VALUES LESS THAN (2019),
  PARTITION p2022 VALUES LESS THAN (2023)
);
