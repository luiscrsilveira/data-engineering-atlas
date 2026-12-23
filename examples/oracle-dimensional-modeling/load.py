"""Creates the source schema and generates the synthetic orders inside the database."""
import atlas

with atlas.connect() as conn, conn.cursor() as cur:
    for script in ("source.sql", "data.sql"):
        atlas.run_script(cur, script)
