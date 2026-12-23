"""Creates the warehouse and the staging batches and compiles the load package."""
import atlas

with atlas.connect() as conn, conn.cursor() as cur:
    atlas.run_script(cur, "schema.sql")
    atlas.run_script(cur, "data.sql")
    atlas.run_plsql(cur, "etl_orders.sql")
    cur.execute("SELECT COUNT(*) FROM stg_order_line")
    print(f"staged {cur.fetchone()[0]} order lines")
