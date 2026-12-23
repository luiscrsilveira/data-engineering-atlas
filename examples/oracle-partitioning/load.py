"""Creates the schema and generates the synthetic e-commerce data inside the database."""
import atlas

with atlas.connect() as conn, conn.cursor() as cur:
    for script in ("schema.sql", "data.sql", "indexes.sql"):
        atlas.run_script(cur, script)
    cur.execute("SELECT COUNT(*) FROM fact_sales")
    print(f"generated {cur.fetchone()[0]} sales rows")
