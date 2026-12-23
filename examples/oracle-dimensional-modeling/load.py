"""Creates the source schema and generates the synthetic orders inside the database."""
import atlas

with atlas.connect() as conn, conn.cursor() as cur:
    for script in ("source.sql", "data.sql", "dim_date.sql", "dimensions.sql", "fact.sql"):
        atlas.run_script(cur, script)
    cur.execute("BEGIN DBMS_STATS.GATHER_SCHEMA_STATS(USER); END;")
    cur.execute("SELECT COUNT(*) FROM fact_sales")
    print(f"loaded {cur.fetchone()[0]} fact rows")
