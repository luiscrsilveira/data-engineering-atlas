"""Runs the lab steps in SQL*Plus inside the container and records what each one prints.

Fails if a step raises an Oracle error other than the ones it is meant to show.
"""
import re
import subprocess
import sys

import atlas

EXPECTED_ERRORS = {}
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
    # DBMS_XPLAN now and then no longer finds the cursor it was asked about (seen on reruns
    # against the same database). The two steps that show a plan only read data: run them again.
    for attempt in range(3):
        result = subprocess.run(SQLPLUS, input=commands, text=True, capture_output=True,
                                cwd=atlas.HERE, check=True)
        output = re.sub(r"\n(?:[ \t]*\n)+", "\n\n", without_timings(result.stdout)).strip() + "\n"
        output = re.sub(r"(\.)\n\n(?=(?:Table|Index|Commit|[0-9]+ rows?) )", r"\1\n", output)
        if "cannot fetch plan" not in output:
            break
        print(f"{script.stem}: plan not captured, attempt {attempt + 1} of 3")
    (atlas.HERE / "lab" / "out" / f"{script.stem}.txt").write_text(output)
    errors = set(re.findall(r"^(?:ORA|SP2)-\d+", output, flags=re.M))
    expected = EXPECTED_ERRORS.get(script.stem, set())
    no_plan = "cannot fetch plan" in output
    ok = errors == expected and not no_plan
    failed |= not ok
    print(f"{script.stem}: {'ok' if ok else 'PLAN NOT CAPTURED' if no_plan else f'UNEXPECTED {sorted(errors)} expected {sorted(expected)}'}")
sys.exit(failed)
