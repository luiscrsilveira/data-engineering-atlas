# Node spec: dimensional modeling (Oracle Database Free)

## Goal
Take a normalized order system to a star schema, and prove that the star is right.

## Scope
- Declaring the grain: one row per order line.
- A date dimension and denormalized customer and product dimensions with surrogate keys.
- Loading the fact table and reconciling it with the source.
- One slowly changing dimension, type 2: a customer moves to another region.

## Data
Synthetic order system, generated inside the database with `ORA_HASH`, so every run produces the
same rows: 500,000 orders over 2025 and 2026, about 2,000,000 order lines, 100,000 customers,
1,000 products, three regions.

## Acceptance (test_model.py)
1. The source has the expected row counts and 1 to 7 lines per order.
2. The date dimension covers 2025 to 2027.
3. The fact table has one row per order line and no orphan keys.
4. Rows, quantity and amount match the source.
5. Revenue by region and category in 2026 is the same on the source and on the star.
6. Summing the order freight after joining the lines inflates it.
7. After the change: one current version per customer, no overlapping validity, each sale on the
   version valid on its date, star history unchanged, source history rewritten.

## Out of scope
Incremental loads, `MERGE`, error logging, other SCD types, partitioning, timings.
