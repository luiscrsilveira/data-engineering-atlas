# Node spec: partitioning and indexing (Oracle Database Free)

## Goal
Show, on real public data, what composite partitioning changes in an Oracle fact table.

## Scope
- Range (quarter of the sale date) + list (region) partitioning.
- Partition pruning, compared with an identical non-partitioned table by buffers read.
- Local vs. global indexes and what partition maintenance does to each.
- Partition exchange as a load technique.

## Data
Synthetic e-commerce data warehouse, generated inside the database with `ORA_HASH`, so every run
produces the same rows: 2,000,000 sales over 2025 and 2026, three regions, 1,000 products and
100,000 customers.

## Acceptance (test_partitioning.py)
1. All 2,000,000 rows are generated.
2. A query filtered by quarter and region reads a single subpartition.
3. It reads fewer buffers than the same query on the non-partitioned table.
4. TRUNCATE SUBPARTITION without index maintenance leaves the global index UNUSABLE
   and the local index usable.
5. Partition exchange restores the data with both indexes usable.

## Out of scope
Timings, very large volumes, RAC.
