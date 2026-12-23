"""Loads the TSE CSV files of a directory (.csv or .zip) into vote_section."""
import csv
import io
import sys
import zipfile
from pathlib import Path

import atlas

COLUMNS = ["ANO_ELEICAO", "SG_UF", "NR_TURNO", "CD_CARGO", "CD_MUNICIPIO",
           "NR_ZONA", "NR_SECAO", "NR_VOTAVEL", "QT_VOTOS"]
INSERT = "INSERT INTO vote_section VALUES (:1, :2, :3, :4, :5, :6, :7, :8, :9)"


def open_csv(path):
    if path.suffix == ".zip":
        archive = zipfile.ZipFile(path)
        name = next(n for n in archive.namelist() if n.endswith(".csv"))
        return io.TextIOWrapper(archive.open(name), encoding="latin-1", newline="")
    return path.open(encoding="latin-1", newline="")


def rows(path):
    with open_csv(path) as handle:
        for record in csv.DictReader(handle, delimiter=";"):
            yield tuple(record[c] if c == "SG_UF" else int(record[c]) for c in COLUMNS)


def main(directory):
    files = sorted(p for p in Path(directory).iterdir() if p.suffix in (".csv", ".zip"))
    if not files:
        sys.exit(f"no .csv or .zip files in {directory}")
    with atlas.connect() as conn, conn.cursor() as cur:
        atlas.run_script(cur, "schema.sql")
        total = 0
        for path in files:
            batch = []
            for row in rows(path):
                batch.append(row)
                if len(batch) == 50_000:
                    cur.executemany(INSERT, batch)
                    total += len(batch)
                    batch = []
            if batch:
                cur.executemany(INSERT, batch)
                total += len(batch)
            conn.commit()
        atlas.run_script(cur, "indexes.sql")
    (atlas.HERE / ".rows").write_text(str(total))
    print(f"loaded {total} rows from {len(files)} files")


if __name__ == "__main__":
    main(sys.argv[1])
