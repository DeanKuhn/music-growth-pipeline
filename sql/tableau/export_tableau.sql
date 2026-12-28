-- Two CSVs for Tableau, from the fixed 30-week panel (2026-05-10 to 2026-11-29).
-- Run from the repo root on the server:
--   set -a; source .env; set +a
--   psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f sql/tableau/export_tableau.sql
-- Only reads your tables. The temp tables disappear when psql exits.

-- One row per artist per week, inside the window.
create temp table w as (
  select 
    artist_id, 
    snapshot_date, 
    listeners
  from int_weekly_snapshots
  where snapshot_date between '2026-05-10' and '2026-11-29'
);

-- File 1: one row per artist.
create temp table tableau_artists as (
  with bounds as (
    select min(snapshot_date) as d0, max(snapshot_date) as d1,
    count(distinct snapshot_date) as n_weeks
    from w
  ),
  per_artist as (
    select
      w.artist_id,
      max(w.listeners) filter (where w.snapshot_date = b.d0) as start_listeners,
      max(w.listeners) filter (where w.snapshot_date = b.d1) as end_listeners,
      count(distinct w.snapshot_date) as weeks_present
    from w cross join bounds b
    group by w.artist_id
  ),
  panel as (
    -- Same rule as artist_growth_panel: present every week, nonzero start.
    select p.*, ntile(5) over (order by p.start_listeners, p.artist_id) as size_quintile
    from per_artist p cross join bounds b
    where p.weeks_present = b.n_weeks and p.start_listeners > 0
  )
  select
    p.artist_id,
    a.display_name as artist,
    coalesce(a.primary_genre, 'Untagged') as genre,
    p.size_quintile,
    p.start_listeners,
    p.end_listeners,
    round((p.end_listeners - p.start_listeners)::numeric / p.start_listeners * 100, 2) 
      as pct_growth
  from panel p
  join api_artist_profile a using (artist_id)
);

-- File 2: one row per quintile per week. 100 = where each artist started.
create temp table tableau_weekly as (
  select
    t.size_quintile,
    w.snapshot_date,
    round(percentile_cont(0.5) within group (
      order by 100.0 * w.listeners / t.start_listeners)::numeric, 3
    ) as median_index
  from w join tableau_artists t using (artist_id)
  group by 1, 2
);

\copy (select * from tableau_artists order by artist_id) to 'tableau_artists.csv' csv header
\copy (select * from tableau_weekly order by 1, 2) to 'tableau_weekly.csv' csv header

-- Check: compare this to the 30-snapshot row in docs/findings.md.
select 
  size_quintile, 
  count(*) as artists,
  round(percentile_cont(0.5) within group (order by pct_growth)::numeric, 2) 
    as median_growth
from tableau_artists group by 1 order by 1;
