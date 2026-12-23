# Data Engineering Atlas

A reference catalog of data engineering techniques, on premises and in the cloud, with runnable
code and evidence. It is not a course.

## Layout

| Path | Contents |
|---|---|
| `map.yaml` | the topic map; the home page is generated from it |
| `examples/<node>/` | spec, code, tests and recorded output of one technique |
| `site/` | Astro Starlight site |

## Status labels

- **tested**: has automated tests that pass in GitHub Actions.
- **lab-verified**: run by hand, output recorded in the repository.
- **reference**: described, not executed.

## Method

Specification-driven, with AI coding agents: each node starts from a short `SPEC.md` with
acceptance criteria, and the tests check them.

## Run locally

```bash
cd examples/oracle-partitioning && ./run.sh --full   # Docker and uv
cd site && npm ci && npm run dev                     # Node 24
```

## Data

TSE (Brazilian Superior Electoral Court) open data, CC BY:
<https://dadosabertos.tse.jus.br/>.
