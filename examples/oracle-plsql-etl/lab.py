"""Runs the lab steps in SQL*Plus inside the container and records what each one prints.

Fails if a step raises an Oracle error other than the ones it is meant to show.
"""
import re
import subprocess
import sys

import atlas

# the failure and the refused batch are part of the lesson
EXPECTED_ERRORS = {"04_failure": {"ORA-02290", "ORA-06512"}, "07_rerun": {"ORA-20001", "ORA-06512"}}
SQLPLUS = ["docker", "compose", "exec", "-T", "db", "bash", "-c",
           'sqlplus -s -L "atlas/$APP_USER_PASSWORD@localhost/FREEPDB1"']

failed = False
for script in sorted((atlas.HERE / "lab").glob("[0-9]*.sql")):
    commands = f"@/lab/setup.sql\n@/lab/{script.name}\nEXIT\n"
    result = subprocess.run(SQLPLUS, input=commands, text=True, capture_output=True,
                            cwd=atlas.HERE, check=True)
    output = re.sub(r"\n(?:[ \t]*\n)+", "\n\n", result.stdout).strip() + "\n"
    (atlas.HERE / "lab" / "out" / f"{script.stem}.txt").write_text(output)
    errors = set(re.findall(r"^(?:ORA|SP2)-\d+", output, flags=re.M))
    expected = EXPECTED_ERRORS.get(script.stem, set())
    broken = "compilation errors" in output
    ok = errors == expected and not broken
    failed |= not ok
    print(f"{script.stem}: {'ok' if ok else 'COMPILATION ERRORS' if broken else f'UNEXPECTED {sorted(errors)} expected {sorted(expected)}'}")
sys.exit(failed)
