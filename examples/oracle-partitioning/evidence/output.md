Database: Oracle AI Database 26ai Free Release 23.26.3.0.0 - Develop, Learn, and Run for Free Version 23.26.3.0.0

Rows loaded: 1549458

| Table | Buffers read |
|---|---|
| Partitioned (range + list) | 1389 |
| Not partitioned | 7711 |

Partitioned table:

```text
SQL_ID  82ptjpfxgyhyd, child number 0
-------------------------------------
SELECT /*+ gather_plan_statistics full(v) */ office_code, vote_number, 
SUM(votes) FROM vote_section v WHERE election_year = 2022 AND state = 
'AC' AND round_no = 1 GROUP BY office_code, vote_number
 
Plan hash value: 3052563591
 
--------------------------------------------------------------------------------------------------------------------------------
| Id  | Operation               | Name         | Starts | E-Rows | Pstart| Pstop | A-Rows | Buffers |  OMem |  1Mem | Used-Mem |
--------------------------------------------------------------------------------------------------------------------------------
|   0 | SELECT STATEMENT        |              |      1 |        |       |       |    539 |    1389 |       |       |          |
|   1 |  HASH GROUP BY          |              |      1 |   1432 |       |       |    539 |    1389 |  1127K|  1127K| 1491K (0)|
|   2 |   PARTITION RANGE SINGLE|              |      1 |    277K|     2 |     2 |    277K|    1389 |       |       |          |
|   3 |    PARTITION LIST SINGLE|              |      1 |    277K|     1 |     1 |    277K|    1389 |       |       |          |
|*  4 |     TABLE ACCESS FULL   | VOTE_SECTION |      1 |    277K|     4 |     4 |    277K|    1389 |       |       |          |
--------------------------------------------------------------------------------------------------------------------------------
 
Predicate Information (identified by operation id):
---------------------------------------------------
 
   4 - filter(("ELECTION_YEAR"=2022 AND "ROUND_NO"=1))
 
```

Not partitioned:

```text
SQL_ID  bg21yt63dqpcp, child number 1
-------------------------------------
SELECT /*+ gather_plan_statistics full(v) */ office_code, vote_number, 
SUM(votes) FROM vote_section_heap v WHERE election_year = 2022 AND 
state = 'AC' AND round_no = 1 GROUP BY office_code, vote_number
 
Plan hash value: 2626074397
 
----------------------------------------------------------------------------------------------------------------
| Id  | Operation          | Name              | Starts | E-Rows | A-Rows | Buffers |  OMem |  1Mem | Used-Mem |
----------------------------------------------------------------------------------------------------------------
|   0 | SELECT STATEMENT   |                   |      1 |        |    539 |    7711 |       |       |          |
|   1 |  HASH GROUP BY     |                   |      1 |    539 |    539 |    7711 |  1127K|  1127K| 1495K (0)|
|*  2 |   TABLE ACCESS FULL| VOTE_SECTION_HEAP |      1 |    277K|    277K|    7711 |       |       |          |
----------------------------------------------------------------------------------------------------------------
 
Predicate Information (identified by operation id):
---------------------------------------------------
 
   2 - filter(("ELECTION_YEAR"=2022 AND "ROUND_NO"=1 AND "STATE"='AC'))
 
Note
-----
   - statistics feedback used for this statement
 
```

Index status after the run: global=VALID, local P2018_AC=USABLE, local P2018_AP=USABLE, local P2018_RR=USABLE, local P2022_AC=USABLE, local P2022_AP=USABLE, local P2022_RR=USABLE
