# Spec: order ETL in PL/SQL

## Goal

A repeatable incremental load of dirty batches into an SCD type 2 dimension and a sales fact.

## Acceptance criteria

1. Per source and run: rows read = inserted + updated + unchanged + rejected.
2. Each bad row is rejected once, with its reason, including rows only the database refuses.
3. A moved customer gets exactly one new version; periods do not overlap; each sale points to the version
   valid on its date.
4. Running a batch again changes no data; a batch older than one already loaded is refused.
5. A failure in the middle leaves the warehouse untouched and is logged.
6. A rejected row that is fixed loads on the next run.
7. `./run.sh` passes on a clean machine.

## Out of scope

Concurrent loads, source deletes, late changes with an older effective date, product history, timings.
