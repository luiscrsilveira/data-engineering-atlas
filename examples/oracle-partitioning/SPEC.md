# Node spec: partitioning and indexing (Oracle Database Free)

## Goal
Show, on real public data, what composite partitioning changes in an Oracle fact table.

## Scope
- Range (election year) + list (state) partitioning.
- Partition pruning, compared with an identical non-partitioned table by buffers read.
- Local vs. global indexes and what partition maintenance does to each.
- Partition exchange as a load technique.

## Data
TSE open data, "votacao_secao" (CC BY), states AC, AP and RR, elections of 2018 and 2022.
Only codes and vote counts are loaded: no names, no addresses.

## Acceptance (test_partitioning.py)
1. All source rows are loaded.
2. A query filtered by year and state reads a single subpartition.
3. It reads fewer buffers than the same query on the non-partitioned table.
4. TRUNCATE SUBPARTITION without index maintenance leaves the global index UNUSABLE
   and the local index usable.
5. Partition exchange restores the data with both indexes usable.

## Out of scope
Timings, very large volumes, RAC.
