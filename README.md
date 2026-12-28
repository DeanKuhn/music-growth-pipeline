# music-growth-pipeline

A data pipeline + dbt project + public web app built on Last.fm data, tracking listener growth for artists over time.

> **Pipeline frozen as of Nov 29, 2026.** Last.fm moved its API behind a paywall, so the weekly snapshot job has been retired. The dataset covers 2026-05-10 → 2026-11-29 and no longer updates; the site and findings reflect that final run.

[![Live Site](https://img.shields.io/badge/live_site-music.deanslist.dev-8b5cf6)](https://music.deanslist.dev)
![Python](https://img.shields.io/badge/Python-3.12-3776AB?logo=python&logoColor=white)
![Postgres](https://img.shields.io/badge/Postgres-18-336791?logo=postgresql&logoColor=white)
![dbt](https://img.shields.io/badge/dbt-postgres-FF694B?logo=dbt&logoColor=white)
![Tailwind CSS](https://img.shields.io/badge/Tailwind_CSS-4-06B6D4?logo=tailwindcss&logoColor=white)
![JavaScript](https://img.shields.io/badge/JavaScript-vanilla-F7DF1E?logo=javascript&logoColor=black)
![Hetzner](https://img.shields.io/badge/hosting-Hetzner-D50C2D)

## The Finding

Across 37,417 artists measured over the same 16-week window (17 weekly snapshots, 2026-08-09 → 2026-11-29), **median listener growth falls as starting audience size rises**, and the **smallest artists have the fattest right tail**:

| Starting-listener quintile (smallest → largest) | Q1 | Q2 | Q3 | Q4 | Q5 |
|---|---|---|---|---|---|
| Median growth | **1.44%** | 1.24% | 1.15% | 1.11% | 1.10% |
| Average growth | **2.96%** | 2.38% | 2.10% | 1.75% | 1.50% |
| P90 growth | **6.27%** | 5.54% | 4.87% | 3.78% | 3.02% |

The 21,707 artists tracked since 2026-05-10 (30 weekly snapshots) show the same pattern: median 4.91% → 2.98%, P90 29.66% → 6.95%. Listener counts only go up, so the longer window shows more total growth in every group. Every artist is compared over an identical window — an earlier version of this table mixed 10- and 23-week histories and reported the opposite (see Issue #9 in `docs/findings.md`). Explore the full breakdown by artist, genre, and size band on the [live site](https://music.deanslist.dev).

<details>
<summary><b>Screenshot: Tableau dashboard</b></summary>
<br>
<a href="https://public.tableau.com/app/profile/dean.kuhn/viz/SmallerartistsgrewfasteronLast_fm/Artistgrowthbysize"><img src="docs/img/tableau.png" alt="Tableau dashboard: median listener growth falls from 4.91% for the smallest artists to 2.98% for the largest, shown as bars by size group and lines by week" width="700"></a>
<br>
Interactive dashboard on Tableau Public: median growth by artist size and week by week, for the 21,707 artists tracked over the full 30 snapshots (2026-05-10 → 2026-11-29). Click the image to open it.
</details>

## Architecture

```mermaid
flowchart LR
    A[Last.fm API] -->|Python| B[(Postgres)]
    B -->|dbt staging → intermediate → marts| C[(Serving layer)]
    C --> D[Static site<br/>Caddy file_server]
    F[Cron<br/>weekly, retired] -.triggered.-> A
    D --> G[music.deanslist.dev]
```

The API only returns cumulative all-time stats, so the pipeline snapshotted each artist weekly (2026-05-10 → 2026-11-29) and built a longitudinal dataset via dbt. The web app reads from a narrow, pre-joined serving layer — never directly from the marts.

## Tech Stack

| Layer | Tool |
|---|---|
| Data source | Last.fm API (read-only, key auth) |
| Ingestion | Python |
| Storage | Postgres (self-hosted) |
| Transformation | dbt (dbt-postgres) |
| Automation | Cron (weekly, on-server; retired 2026-11-29) |
| Reporting | Tableau Public; Power BI (retired; not running) |
| Web app | HTML / Tailwind CSS / vanilla JS |
| Hosting | Hetzner Cloud behind Caddy (auto-HTTPS, static file_server) |

## Data

- **37,435 artists** — 9,807 charted (seeded from Last.fm's top 10,000), 27,628 unranked (seeded via genre tags and the similarity graph)
- **Weekly snapshots** from 2026-05-10 to 2026-11-29 (21.7k artists; expanded to 37.4k on 2026-08-09); frozen after that
- Artists are classified by `size_band` (listener-count buckets from `<10k` to `1M+`), not chart position

## Repository Layout

```
pipeline/   Python ingestion — shared db.py / lastfm.py, seed scripts,
            weekly snapshot job, portfolio stats generator
dbt/        dbt project — models/, analyses/, tests/, seeds/, macros/
sql/        schema.sql (idempotent) + migrations/
docs/       Findings log, web app implementation plan
data/       pipeline_stats.json (consumed by deanslist.dev at build time)
web/        Static site — HTML, Tailwind CSS, vanilla JS
```

## Setup

> Kept for reference. The seed and snapshot scripts call the Last.fm API, which is now paywalled, so a fresh clone can't rebuild the dataset without paid access. dbt also needs a `music_growth` profile in `~/.dbt/profiles.yml`.

```bash
git clone https://github.com/DeanKuhn/music-growth-pipeline
cd music-growth-pipeline
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt

cp .env.example .env   # add LASTFM_API_KEY and DATABASE_URL
psql $DATABASE_URL -f sql/schema.sql

python pipeline/seed_artists.py              # pages 500-2000
python pipeline/seed_artists.py --start 1 --end 50   # mainstream baseline
python pipeline/snapshot_artists.py
python pipeline/seed_genre_artists.py
python pipeline/seed_similar_artists.py

dbt deps --project-dir dbt
dbt seed --project-dir dbt
dbt run --project-dir dbt
```

## Automation

**Retired 2026-11-29.** Until then, a cron job on the Hetzner server ran every Sunday at 9 AM UTC (`weekly_snapshot.sh`):
1. `snapshot_artists.py` — snapshots all artists
2. `dbt seed` and `dbt run` — reload seeds and rebuild all models
3. `generate_stats.py` — writes `data/pipeline_stats.json`
4. `export_json.py` — exports serving-layer data as JSON for the static site
5. `git push` — commits the updated stats JSON

[music.deanslist.dev](https://music.deanslist.dev) is served by Caddy as a static site and shows the data from the final export (2026-11-29). Deploy with `./deploy.sh`.

## Possible Extensions

- **Similarity network vs growth** — do smaller artists with more cross-band connections grow faster? Currently limited by sparse similarity data for the highest-growth artists
