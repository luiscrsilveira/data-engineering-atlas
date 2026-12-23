"""Writes evidence/output.md with the plans and index status of this run."""
import re

import atlas


def without_timings(plan):
    """Drops the A-Time column: this project publishes buffers, not timings."""
    plan, removed = re.subn(r"\|(?: +A-Time +|\d\d:\d\d:\d\d\.\d\d +)(?=\|)", "", plan)
    width = max((len(line) for line in plan.splitlines() if line.startswith("|")), default=0)
    return re.sub(r"^-{80,}$", "-" * width, plan, flags=re.M) if removed else plan


with atlas.connect() as conn, conn.cursor() as cur:
    cur.execute("SELECT banner_full FROM v$version")
    version = cur.fetchone()[0].replace("\n", " ")
    rows = (atlas.HERE / ".rows").read_text()
    partitioned_plan, partitioned = atlas.run_with_stats(cur, "vote_section")
    heap_plan, heap = atlas.run_with_stats(cur, "vote_section_heap")
    status = atlas.index_status(cur)

out = atlas.HERE / "evidence" / "output.md"
out.write_text(f"""Database: {version}

Rows loaded: {rows}

| Table | Buffers read |
|---|---|
| Partitioned (range + list) | {partitioned} |
| Not partitioned | {heap} |

Partitioned table:

```text
{without_timings(partitioned_plan)}
```

Not partitioned:

```text
{without_timings(heap_plan)}
```

Index status after the run: {", ".join(f"{k}={v}" for k, v in status.items())}
""")
print(out.read_text())
