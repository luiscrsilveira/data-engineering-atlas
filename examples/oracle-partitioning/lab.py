"""Runs the lab steps in SQL*Plus inside the container and records what each one prints.

Fails if a step raises an Oracle error other than the ones it is meant to show.
"""
import re
import subprocess
import sys

import atlas

EXPECTED_ERRORS = {"06_exchange": {"ORA-14280"}, "08_new_quarter": {"ORA-14400"}}
SQLPLUS = ["docker", "compose", "exec", "-T", "db", "bash", "-c",
           'sqlplus -s -L "atlas/$APP_USER_PASSWORD@localhost/FREEPDB1"']


def without_timings(text):
    """Drops the A-Time column: this project publishes buffers, not timings."""
    text = re.sub(r"\|(?: +A-Time +|\d\d:\d\d:\d\d\.\d\d +)(?=\|)", "", text)
    width = max((len(line) for line in text.splitlines() if line.startswith("|")), default=0)
    return re.sub(r"^-{60,}$", lambda m: "-" * width if width else m.group(), text, flags=re.M)


failed = False
for script in sorted((atlas.HERE / "lab").glob("[0-9]*.sql")):
    commands = f"@/lab/setup.sql\n@/lab/{script.name}\nEXIT\n"
    result = subprocess.run(SQLPLUS, input=commands, text=True, capture_output=True,
                            cwd=atlas.HERE, check=True)
    output = re.sub(r"\n(?:[ \t]*\n)+", "\n\n", without_timings(result.stdout)).strip() + "\n"
    output = re.sub(r"(\.)\n\n(?=(?:Table|Index|Commit|[0-9]+ rows?) )", r"\1\n", output)
    (atlas.HERE / "lab" / "out" / f"{script.stem}.txt").write_text(output)
    errors = set(re.findall(r"^(?:ORA|SP2)-\d+", output, flags=re.M))
    expected = EXPECTED_ERRORS.get(script.stem, set())
    ok = errors == expected
    failed |= not ok
    print(f"{script.stem}: {'ok' if ok else f'UNEXPECTED {sorted(errors)} expected {sorted(expected)}'}")
sys.exit(failed)
