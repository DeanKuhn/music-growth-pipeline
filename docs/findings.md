# Findings & Data-Quality Log

Detail behind the summaries in CLAUDE.md. Not loaded into agent context by default.

## Cross-Sectional Findings (2026-04-27)
- Mainstream artists average 3.6M listeners vs indie 348K (~10x)
- Plays-per-listener ratio: mainstream median 74.76 vs indie 17.69 (~4x gap, consistent across full distribution)
- Listener count distributions do not overlap — indie P90 (782K) is below mainstream P25 (2.3M)
- Caveat: mainstream artists have older catalogues, so accumulated playcounts may partly explain the ratio gap

## Longitudinal Findings
- ⚠ **Retracted:** "growth increases with chart page depth" (underground 2.20% vs mainstream 1.55%, 2026-05-10 to 2026-06-14). Does not survive the full-tier fix — see Issue #1. Do not restate in portfolio copy.
- **Replacement finding — published in README 2026-08-03.** Still holds for this 21.7k panel; for current numbers see Issue #9. Median total growth falls monotonically with artist size, by **starting**-listener quintile: 2.67% / 2.46% / 2.10% / 1.76% / 1.71% (smallest → largest, 4,441/4,440 artists each). Window 2026-05-10 → 2026-08-02, 13 snapshots, 22,201 artists (the 6 short of 22,207 have no snapshot in-window or a zero starting count). Avg growth 7.61% / 4.32% / 3.07% / 2.47% / 2.07%; P90 16.88% / 10.24% / 6.53% / 5.03% / 3.96%. No gaps or reversals.
  - Quintiles cut on **starting** listeners, not latest — cutting on latest lets fast growers migrate upward and flattens the gradient (it yields 2.52 / 2.45 / 2.13 / 1.79 / 1.74).
  - ⚠ These supersede the figures first recorded here (2.60 / 2.51 / 2.16 / 1.81 / 1.79). Neither the starting- nor latest-listener cut reproduces those exactly, and the original query was not saved, so its population or window differed slightly. The direction, monotonicity, and magnitude are unaffected. Query is saved at `dbt/analyses/growth_by_listener_quintile.sql` — rerun it before republishing these numbers. *(2026-10-15: that analysis is deleted — it used the unequal-window method, see Issue #10. Recompute from `artist_growth_panel`.)*
- **Re-verified on the final data (2026-11-29, last snapshot 2026-11-29). Still holds.** Median growth by starting-listener quintile falls monotonically in both equal-window cuts:

  | Window | Q1 | Q2 | Q3 | Q4 | Q5 |
  |---|---|---|---|---|---|
  | Everyone, 08-09 → 11-29, 17 snapshots (n=37,417, `api_growth_by_quintile`) — median | 1.44 | 1.24 | 1.15 | 1.11 | 1.10 |
  | ↳ avg / P90 | 2.96 / 6.27 | 2.38 / 5.54 | 2.10 / 4.87 | 1.75 / 3.78 | 1.50 / 3.02 |
  | Fixed panel, every week 05-10 → 11-29, 30 snapshots (n=21,707, starting > 0) — median | 4.91 | 4.19 | 3.59 | 3.05 | 2.98 |
  | ↳ avg / P90 | 108.75 / 29.66 | 7.25 / 17.24 | 5.21 / 10.97 | 4.27 / 8.55 | 3.65 / 6.95 |

  Q4→Q5 is nearly flat in both (1.11 vs 1.10; 3.05 vs 2.98): the gradient is driven by the smaller three quintiles. Panel Q1's 108.75% average is a few tiny-start outliers — quote medians/P90, not averages.
- P90 growth for underground artists (9.16%) is 3x higher than mainstream (2.75%) — a fat tail of fast-movers
- Both tiers grow ~0.2% per week in aggregate; mainstream adds more listeners in absolute terms due to larger base
- Fastest-growing indie artists (100-400% over 7 weeks) concentrate in pages 1500+; split between viral spikes and steady acceleration
- EDM has the highest median genre growth rate; classical and metal are slowest
- Caveat: Last.fm listener counts are cumulative all-time and can only increase — "growth" reflects new scrobblers, not active monthly listeners

## Data-Quality Issues (all re-measured 2026-08-03)

1. **Resolved (2026-08-05).** Took option 1 below.

   The problem: the weekly workflow ran on 2026-08-02 (commit `27c9aa6`) and pushed a `data/pipeline_stats.json` containing a three-tier `growth_by_tier` block — **indie 3.42% · mainstream 2.76% · unranked 1.42%**. deanslist.dev fetches that file and rebuilds nightly at 3:30am UTC, so those tiers were on the public site, and they **contradicted the README**: the site showed the *smallest* cohort (`unranked`, median listeners 122k, below indie's 322k) growing *slowest*, against the README's monotonic size-quintile finding. Compounding it, `unranked` is not a size band at all but an observation gap (see Issue #2) — presenting it as a peer of indie/mainstream implied a hierarchy that doesn't exist.

   **Fix applied.** `pipeline/generate_stats.py` now emits `growth_by_size_quintile` in place of `growth_by_tier`, reproducing `dbt/analyses/growth_by_listener_quintile.sql` inline against `stg_artist_snapshots` bounded at `SERIES_START_DATE = '2026-05-10'`. Output matches the published README figures exactly: median 2.67 / 2.46 / 2.10 / 1.76 / 1.71, with `band_min`/`band_max` carried through so the site can label rows by listener range rather than by quintile number.

   ⚠ **Do not compute this from `artist_growth_summary`.** It's the tempting shortcut — the mart already has `starting_count` and `total_pct_growth`, so it's a one-line `ntile(5)` — but it inherits `listener_growth`'s window, which keeps the 05-03 snapshot and the 04-27→05-10 13-day delta labelled as a week. It yields 2.77 / 2.52 / 2.14 / 1.79 / 1.77: same direction and monotonicity, but numbers the README doesn't contain, which is a milder version of the bug being fixed here.

   *(2026-10-15: superseded. The inline query was replaced by `api_growth_by_quintile` under Issue #9, and `artist_growth_summary` / `listener_growth` were deleted under Issue #10.)*

   Also dropped in the same change: `min_page` on the `top_growing_artists` rows. It was chart-page depth sitting next to a fastest-growers list, one inference away from the retracted page-depth claim. The list is still filtered to indie artists with >5,000 starting listeners — site copy must say so, or a reader assumes it spans all 22k.

   **Residual, not yet decided.** The README publishes *frozen* numbers verified 2026-08-03; the site now recomputes weekly and will drift (2.67 → 2.68 → …). Not a contradiction — direction and monotonicity are stable — but the site should render the window (`2026-05-10 → {latest_snapshot}, recomputed weekly`) so a reader knows why it doesn't match the README to two decimals.
   **Update (2026-11-29).** Drift has stopped: the pipeline is frozen after the 2026-11-29 run (Last.fm API paywalled), so the site's numbers are now fixed.
2. **Resolved (2026-08-07).** `unranked` spanned 1 → 5,540,679 listeners (median 122k, *below* indie's 322k), confirming it was an observation gap, not a size band. `api_cohort_weekly` already cohorted on `size_band`, never `tier`; see Issue #7 for the project-wide follow-through that removed `tier` entirely.
3. **Open (Stage B).** Similarity coverage is an inverted U, not a decline with depth: pages 1-250 = **0.1%**, 251-750 = 26.6%, 751-1250 = 31.0%, 1251-1750 = 17.4%, 1751-2000 = 12.4%, unranked = 0%. Only 1,986 of 9,808 charted artists have outgoing edges; 7,822 still need seeding. **Display side mitigated 2026-08-05:** `api_artist_similar` unions both edge directions, so 14,325 artists now show a similar-artists table instead of 1,982. The seeding gap itself is unchanged — symmetrising redistributes the edges we have, it does not create new ones.
4. **Open (Stage B).** Genre coverage 6,829 of 22,207 (30.8%). `tags` is still empty (0 rows).
5. **Resolved (2026-08-03).** 8,930 artists lack chart/genre/outgoing-similarity rows, but **7,766 (87%) are the _target_ of a similarity edge** — created by `pipeline/seed_similar_artists.py` as the far side of a pair, with no outgoing edge because that script only queries charted artists. Expected behaviour. Leaves 1,164 true orphans, consistent with the `pipeline/seed_genre_artists.py` partial-failure hypothesis. Harmless.
6. **Fixed (2026-08-03).** `pipeline/snapshot_artists.py` now anchors to the current week's Sunday via `week_anchor()` instead of `date.today()`, with `--date` to pin a resumed run. A run crossing UTC midnight no longer splits the population across two snapshot dates. Unblocks Stage B concurrency.
7. **Resolved (2026-08-07).** `tier` (`mainstream`/`indie`/`unranked`, derived from Last.fm chart page depth) removed project-wide — dbt marts, API layer, web UI, and README — and replaced with `size_band` (listener-count based) as the sole size classification. Chart position reflects recent scrobble activity, not listener count, so a well-known artist could show as `indie` or `unranked` while a currently-buzzing small artist charted high; this had already prompted the `size_band` cohort fix in Issue #2, but `tier` remained live everywhere else. Raw chart-position data (`min_page`, `global_rank`) is preserved in the renamed `artist_chart_position` mart, just no longer packaged as a classification. README's cross-sectional section (previously a mainstream-vs-indie comparison) was recomputed by `size_band`: the old framing implied a monotone ~4x engagement gap between two groups, but the full 7-band breakdown shows plays-per-listener is U-shaped, not monotone — it dips through the middle bands and rises at both the smallest and largest ends.

   **Update (2026-11-29).** `min_page` dropped from `artist_chart_position`, `api_artist_profile` and the per-artist JSON: no page displayed it, and it is derivable from `global_rank` (`ceil(global_rank / 5)`). `global_rank` is now computed per row in `stg_weekly_charts`.
8. **Resolved (2026-09-23, `8aaadf0`).** Last.fm hosts a mojibake duplicate of 照井順政 (Junsei Terui): artist `2552` is named `ç…§äº•é †æ”¿` — the UTF-8 bytes `E7 85 A7 / E4 BA 95 / E9 A0 86 / E6 94 BF` decoded as Windows-1252. It ranked #19 on /leaderboards (Fastest Growing %, All sizes, snapshot 2026-09-13).

   **Cause is Last.fm, not the pipeline.** `artist.getInfo` (`autocorrect=0`, 2026-09-23) returns the garbled name byte-for-byte identical to our stored value (`c3a7e280a6c2a7c3a4c2bae280a2c3a920e280a0c3a6e2809dc2bf`), no mbid, 64,945 listeners, URL slug `…%C3%A9+%E2%80%A0…`. Postgres is UTF8 end to end (server, client, database). The correctly named artist exists separately as `67166` (mbid `ae0e6222-7e5a-4c53-84ff-20f0626d39bf`), so Last.fm treats them as two artists, each with its own scrobbles: the garbled page collects plays from clients sending mis-decoded tags. Listener counts are independent (2026-09-20: 64,662 vs 319,662) and overlap by an unknown amount, so the two cannot be summed.

   **Not reversible.** Last.fm stored the `A0` byte (NBSP, the middle byte of 順) as a plain space (`20`), so re-encoding as Windows-1252 and decoding as UTF-8 yields invalid UTF-8. A generic repair would also fail on UTF-8 bytes `81/8D/8F/90/9D`, which Windows-1252 leaves undefined.

   **Scope: one artist.** A regex scan of `artists` for Windows-1252 renderings of UTF-8 lead + continuation bytes matched 2 of 22k+: this one and `Tomáš Dvořák` (`11468`, false positive — real name with an mbid).

   **Why it matters beyond display:** the duplicate grew +1.24% the week ending 2026-09-13 against +0.27% for the real page — a small, split-off page reads as a growth signal it isn't.

   **Decision:** exclude via a dbt seed (`excluded_artists`: artist_id, reason) filtered in `api_leaderboard`; raw data untouched. No reverse-decoding repair. `weekly_snapshot.sh` now runs `dbt seed` before `dbt run`. Verified: `dbt build --select excluded_artists api_leaderboard` passes and 2552 no longer appears in `api_leaderboard`.
9. **README/site corrected (2026-10-13). Resolved (2026-10-15): `generate_stats.py` now reads `api_growth_by_quintile` and `artist_growth_panel`.** The README and How it works page said median growth *rises* with size (0.63% → 2.12%). That was an unequal-window artefact. ~15.7k artists joined on 2026-08-02/08-09, so they have 10–11 snapshots against 23 for the original 21.7k. The quintile query (`generate_stats.py`, from 2026-05-10, `having count >= 6`) compares total growth over whatever window each artist has. Small artists are mostly late joiners, so they're measured over roughly half the time.

   Example (re-run 2026-10-13, latest snapshot 2026-10-11):

   | Window | Q1 | Q2 | Q3 | Q4 | Q5 |
   |---|---|---|---|---|---|
   | From 05-10, ≥6 weeks (the flawed method) | 0.94 | 1.01 | 1.43 | 2.19 | 2.33 |
   | ↳ late joiners in quintile | 82% | 62% | 41% | 19% | 6% |
   | ↳ avg weeks measured | 12.4 | 14.9 | 17.7 | 20.5 | 22.2 |
   | Fixed panel, all 23 weeks from 05-10 (n=21,717) | 3.99 | 3.44 | 2.94 | 2.52 | 2.45 |
   | Everyone, all 10 weeks from 08-09 (n=37,430) | 0.77 | 0.66 | 0.61 | 0.59 | 0.59 |

   Both equal-window cuts fall monotonically, matching the 2026-08-03 finding. Per-date counts: 21,728–21,732 artists for 05-10 → 07-26, 22,206 on 08-02, 37,431–37,435 from 08-09.

   **Rule:** any cross-artist growth comparison must use one shared window and require every artist to have every week in it. A minimum-weeks filter is not enough.
10. **Resolved (2026-10-15).** dbt model audit: a stale analysis was still encoding the Issue #9 bug after the fix. `dbt/analyses/growth_by_listener_quintile.sql` bounded at 2026-05-10 but never required an artist to be present every week, which is the unequal-window method from the "flawed method" row above. Nothing ran it any more (`generate_stats.py` had moved to `api_growth_by_quintile`), but `findings.md` still said to "rerun it before republishing", so the next person to follow that advice would have republished confounded numbers.

    Deleted with it: `longitudinal_analysis.sql` (stale) and the three marts only it used (`listener_growth`, `artist_growth_summary`, `weekly_growth_by_size_band`), plus `artist_similarity_network` (no consumer; `api_artist_similar` builds from `stg_artist_similarities` directly, and Power BI doesn't read it). `dbt run` does not drop relations it no longer manages, so the four relations were dropped by hand on the box.

    **Rule:** when a fix moves a consumer onto a new model, delete or update the old query in the same change.
11. **Known, handled downstream (found 2026-11-29).** `artist.getSimilar` returned 4 artists as similar to themselves (`artist_id = similar_artist_id`), all fetched 2026-08-08:

    | artist_id | Artist | similarity_score |
    |---|---|---|
    | 9969 | Benny Goodman | 0.932421 |
    | 105129 | Глеб СамойлоFF & The Matrixx | 1.0 |
    | 91427 | Units | 0.62097 |
    | 9952 | SOIL&“PIMP”SESSIONS | 0.206172 |

    **Cause is Last.fm, not the pipeline.** `similar_name` matches the queried artist's own name exactly, so the self-pair is in the API response, not created by name resolution in `seed_similar_artists.py`.

    **Not visible on the site.** `api_artist_similar` already filters `similar_artist_id != artist_id`; none of the 4 appear in it. Raw rows left in place (rule 1). Covered by a `severity: warn` source test on `artist_similarities` so it stays visible without failing the build.
12. **Fixed (2026-11-29, `f53dc72`).** `size_band` was cut on listeners from the two non-weekly snapshot dates (2026-04-27, 2026-05-03) for 12,238 artists. `int_artist_base` read `stg_artist_snapshots` unfiltered, so `starting_listeners` came from each artist's earliest row, while every growth figure starts at `series_start_date` (2026-05-10). **106 artists were one band too low.** Example: The-Dream (`1258`) had 996,852 listeners on 2026-04-27 (`500k-1M`) and 1,000,103 on 2026-05-10 (`1M+`). All 106 moved up exactly one band (36 `10k-50k`→`50k-100k`, 27 `100k-250k`→`250k-500k`, 23 `50k-100k`→`100k-250k`, 14 `250k-500k`→`500k-1M`, 5 `<10k`→`10k-50k`, 1 `500k-1M`→`1M+`). `weeks_tracked` was also 1 too high for all 12,238, though no page read that copy.

    **Fix:** new `int_weekly_snapshots` applies `series_start_date` once; `int_artist_base`, `api_artist_timeseries` and `artist_growth_panel` read it. `api_pipeline_health` still reads `stg_artist_snapshots` on purpose (raw inventory counts).

    **Downstream effect (diffed against pre-fix copies):** `api_artist_profile` `pct_rank_in_size_band` changed for 34,208 of 37,435 artists, since moving artists between bands shifts the percentile of everyone in those bands. `api_cohort_weekly` `artist_count` and percentiles changed in 1,170 rows, and `genre_stats` `large_count`/`small_count` in 23 of 82 genres. `api_artist_timeseries`, `artist_growth_panel` and `genre_growth` were identical.

    **Rule:** anything aggregated across artists reads `int_weekly_snapshots`, never `stg_artist_snapshots`.
13. **Fixed (2026-11-29, `f53dc72`).** `primary_genre` was arbitrary for 40 artists whose best `rank_in_genre` is tied across genres. `api_artist_profile` and `api_cohort_weekly` each took `(array_agg(genre order by rank_in_genre))[1]`, so the tie went to whichever row Postgres returned first, and the two models could disagree. Example: The Weeknd (`7510`) is rank 1 in both `electronic` (`genre_id` 7) and `rnb` (`89`). It showed as `rnb` before the fix and `electronic` after.

    **Fix:** new `int_artist_genres` sets `is_primary_genre` with `row_number()` ordered by `rank_in_genre, genre_id`, and the `genres` array uses the same order, so `genres[1]` always equals `primary_genre`. The tiebreak is deterministic, not meaningful: the lower `genre_id` wins. 23 artists changed `primary_genre` and 33 changed `genres` order. The changed primaries moved artists between genres, which shifted `pct_rank_in_genre` for 9,926 artists.

14. **Open, cause unknown (found 2026-12-28).** Weekly listener growth roughly halved for every size quintile in late July 2026 and never recovered. Fixed 30-snapshot panel (n=21,707), average weekly gain in `median_index` (100 = each artist's 2026-05-10 listeners, from `sql/tableau/export_tableau.sql`):

    | Weeks ending | Q1 | Q5 | Q1–Q5 gap widens by |
    |---|---|---|---|
    | 05-17 → 07-19 | 0.249 | 0.156 | 0.093 |
    | 07-26 (partway) | 0.205 | 0.137 | 0.068 |
    | 08-02 → 11-29 | 0.123 | 0.071 | 0.052 |

    Example: Q1 gained 0.255 in the week ending 07-19 and 0.110 in the week ending 08-02.

    **Unlikely to be the pipeline or the population.** The panel is the same artists every week, and the `snapshot_artists.py` / `lastfm.py` rewrites were committed from 2026-08-03 on, after the slowdown appeared. A change in how Last.fm counts or updates listeners would fit a simultaneous drop at every size, but this is unconfirmed.

    **Impact:** the size finding holds; Q1 outgrew Q5 in every week, before and after. Don't describe the bend as artists losing momentum, and don't compare growth rates from windows on either side of it. Annotated on the Tableau line chart.

## Completed Build Log
Stages A1-A6 of the web app (2026-07-31 → 2026-08-03): pg_trgm/unaccent extensions + 4 indexes, `tags` DDL reconciled; deduped 3,045 artist rows and extracted shared `pipeline/db.py`/`pipeline/lastfm.py`; `artist_tiers` left join and chart pages 51-499 backfilled; marts materialized as tables with `int_artist_base` built; `app_readonly` role created and verified. A4 (genre backfill via `artist.getTopTags`) was deferred to Stage B.
