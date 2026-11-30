# Architecture & Reference

Deep reference for the music-growth-pipeline. CLAUDE.md has the short version.

## Schema

```
artists              — artist metadata (name, mbid, created_at)
weekly_charts        — chart appearances (artist_id, rank, page, snapshot_date)
artist_snapshots     — listener/playcount over time (artist_id, listeners, playcount, snapshot_date)
genres               — genre/tag list
genre_artists        — artist-to-genre with rank within genre
artist_similarities  — similar pairs + score, from artist.getSimilar
tags                 — per-artist tags with weight. EMPTY — Stage B.
```

- Extensions: `pg_trgm` (fuzzy search); `unaccent` (build-time normalisation only — STABLE, not IMMUTABLE, cannot appear in an index expression).
- Key index: `ux_artists_name_norm` on `lower(btrim(name))` — makes duplicate names impossible and is the conflict target for `db.get_or_create_artist`.

## API constraints

- `artist.getInfo` returns cumulative all-time listeners/playcount — no built-in time series, so we snapshot repeatedly.
- `chart.getTopArtists` is the current global chart only (no date param). 10,000 artists / 2,000 pages; deep pages = indie.
- Global weekly charts don't exist — `user.getWeeklyArtistChart` is per-user only.

## Data as of 2026-08-03 (history)

- **37,436 artists**; 9,808 charted (250 in pages 1-50, 9,558 in pages 51-2000); **27,628 unranked** — seeded via genre tags or the similarity graph.
- 15 snapshot dates 2026-04-27 → 2026-08-02; 37,435 artists have all 13 of the true weekly runs.
- `weekly_charts` holds two snapshot_dates: 2026-04-27 (pages 1-50, 500-2000) and 2026-07-31 (pages 51-499). 192 artists appear on two pages — the chart shifted between scrapes.
- Postgres self-hosted on Hetzner (no storage limit).

## Data history — read before aggregating

The first two snapshot dates are **not** weekly runs and must be excluded from anything aggregated across artists:

- `2026-04-27` — 7,751 artists, all charted; a different population than later weeks.
- `2026-05-03` — 4,487 artists, **disjoint** from 04-27; only artists seeded in between.
- `2026-05-10` onward — first runs over a stable ~21.7k population.

Models bound their windows with `var('series_start_date')` (per-artist series) or `var('panel_start_date')` (cross-artist comparisons), never the global min date.

## dbt layers

```
lastfm sources (6) → stg_* (6 views) → int_* (3 views) → marts (4 tables) → api_* (8 tables) → export_json.py → web/data/*.json
```

| Layer | Models | Rule |
|---|---|---|
| staging | `stg_*` | Rename/type raw columns, keep only what downstream reads. No tests (the sources carry them). |
| intermediate | `int_weekly_snapshots`, `int_artist_genres`, `int_artist_base` | Shared logic, computed once. `int_weekly_snapshots` is the only model that reads `var('series_start_date')`; `int_artist_base` holds every per-artist aggregate (latest/starting listeners, size band, growth). |
| marts | `artist_growth_panel`, `genre_growth`, `genre_stats`, `artist_chart_position` | Named analysis entities at a stable grain, kept even with one consumer. `generate_stats.py` and analyses read these directly. |
| api | `api_*` | Thin serving layer: read only int/mart models, never another api model. Exception: `api_pipeline_health` reads api models (to count what's served) and staging (raw inventory) on purpose. |

`dbt run` does not drop relations for deleted models — drop them by hand on the box (Issue #10 in `docs/findings.md`).

## Portfolio stats block

`pipeline/generate_stats.py` publishes `growth_by_size_quintile` from `api_growth_by_quintile` and `top_growing_artists` from `artist_growth_panel`, both on the equal-window panel (Issue #9 in `docs/findings.md`). The README's 30-week figures come from the same panel with `--vars '{panel_start_date: 2026-05-10}'`.

The earlier `growth_by_tier` block contradicted the README and was removed 2026-08-05; see Issue #1 in `docs/findings.md`. `min_page` was dropped from `top_growing_artists` at the same time.

## File guide

Only entries with something non-obvious about them.

| File | Note |
|---|---|
| `pipeline/db.py` | **Shared** — `get_conn()`, `get_or_create_artist()`. All seed scripts import this; do not reimplement the upsert. |
| `pipeline/lastfm.py` | **Shared** — `get(params, timeout=10)`, `BASE_URL`, `COMMON_PARAMS`. Stage B rate limiting/retry lands here. |
| `pipeline/seed_artists.py` | Chart is fully seeded (pages 1-2000 = all 10,000 artists). Accepts `--start`/`--end`. |
| `pipeline/seed_genre_artists.py` | No argparse and no dry-run — running it calls the API and writes immediately. Inserts are `ON CONFLICT DO NOTHING`. |
| `pipeline/seed_similar_artists.py` | Only queries *charted* artists. Resumable via `NOT EXISTS`. One-directional by design. |
| `pipeline/snapshot_artists.py` | Anchors snapshot date to current week's Sunday (`week_anchor()`); `--date YYYY-MM-DD` pins it when resuming. |
| `pipeline/generate_stats.py` | Writes `data/pipeline_stats.json` at **repo root** via `REPO_ROOT`. deanslist.dev depends on that path. |
| `sql/schema.sql` | Idempotent, safe to re-run. `sql/migrations/` holds one-offs meaningless on a fresh DB. |
| `pipeline/export_json.py` | Reads the `api_*` models and writes `web/data/` (per-artist files, search index, leaderboards, genres, health, growth_by_quintile). `generate_stats.py` also reads `api_growth_by_quintile` and `api_pipeline_health`. |
| `dbt/models/api/` | Serving layer — narrow, pre-joined, pre-indexed tables. **Never export from the marts.** |
| `dbt/models/intermediate/int_weekly_snapshots.sql` | Only reader of `var('series_start_date')` (2026-05-10); owns the per-artist window columns. `api_artist_timeseries` is a pass-through of it. |
| `dbt/macros/profanity.sql` | Reads `PROFANITY_PATTERN`. Provides `is_display_safe()` / `display_name()`; **fails build** if env var unset (override: `--vars 'allow_unfiltered_names: true'`). Compiled SQL inlines the full pattern, so **dbt docs must never include compiled code**: on the box, `rm -rf dbt/target && dbt parse && dbt docs generate --static --no-compile` (all with `--project-dir dbt`), then publish `static_index.html` to `/var/www/dbt-docs/index.html` only if `grep -qF "$PROFANITY_PATTERN"` finds nothing. ~4 regex hits inside base64 blobs are expected noise. |
| `dbt/models/intermediate/int_artist_base.sql` | Applies profanity macros once at source: emits `display_name` and `<id>-redacted` slug. |
| `dbt/models/api/api_artist_similar.sql` | Symmetrises one-directional similarity edges (max score wins). 14,325 artists show neighbours vs 1,982 without. |
| `dbt/models/api/api_leaderboard.sql` | Requires the full tracked window (max `weeks_tracked`) and ≥1,000 starting listeners. |
| `dbt/models/api/api_pipeline_health.sql` | Freshness from `latest_snapshot_date`, not dbt run time. |
| `dbt/models/api/api_artist_search.sql` | Excludes unsafe artists. |
| `dbt/models/api/api_genres.sql` | Left-joins `genre_growth` onto `genre_stats`. Growth columns nullable (needs ≥50 artists in `artist_growth_panel`). |
| `web/` | Static pages + `lib.js` (shared `loadJSON`/`formatNum`, loaded before each page script) + `app.js` (home) / per-page `index.js`. No server; fetches `web/data/*.json`. `styles.css` is built from `input.css` — commit the rebuilt file. |
| `deploy.sh` | SSHes into Hetzner (`bibba@music.deanslist.dev`) and `git pull --ff-only`. No build or restart — Caddy serves `web/` directly. `DEPLOY_HOST` overridable. |
| `weekly_snapshot.sh` | Snapshot → dbt seed/run → generate_stats → export_json → push `pipeline_stats.json`. Ran via crontab Sundays 9am UTC until 2026-11-29 (retired; Last.fm API paywalled). Logs to `logs/`. |

## Where the work is

The pipeline (ingestion, marts, analyses, weekly automation, Power BI) is complete and **frozen as of 2026-11-29**: Last.fm paywalled its API, the cron job is removed, and the last snapshot is 2026-11-29. The Next.js app was replaced by a static site on 2026-09-22 (Next.js preserved on the `legacy` branch); `docs/webapp-implementation-plan.md` is now history for Stages A–E. dbt cleanup (staging → int → marts → api → export) done 2026-11-29: shared logic lives once in `int_*`, api models read only int/mart models (except `api_pipeline_health`, by design), unused `api_cohort_weekly` dropped. Size-quintile finding re-verified on the final data 2026-11-29 (see `docs/findings.md`).

Open, not scheduled:
- Artist page: artists with < 2 weekly snapshots have a null `pct_rank_in_size_band`, and the page renders "grew faster than 0% of its peers". Hide the sentence when it's null.
- Export trim: `export_json.py` writes ~20 columns no page reads. Biggest win is the 37k artist files: `timeseries[]` only needs `snapshot_date`, `listeners`; `similar[]` only `slug`, `display_name`, `latest_listeners`, `total_pct_growth` (already ordered by rank in SQL).
