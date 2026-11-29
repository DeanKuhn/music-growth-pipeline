with base as (

    select * from {{ ref('int_artist_base') }}

),

artist_genres as (

    select
        artist_id,
        array_agg(genre order by rank_in_genre, genre_id) as genres,
        max(genre) filter (where is_primary_genre) as primary_genre

    from {{ ref('int_artist_genres') }}

    group by artist_id

),

joined as (

    select
        b.artist_id,
        b.display_name,
        b.mbid,
        b.name_norm,
        b.slug,
        b.is_display_safe,

        t.global_rank,

        b.size_band,
        b.size_band_sort,
        b.listener_percentile,

        coalesce(ag.genres, array[]::text[]) as genres,
        ag.primary_genre,

        b.weeks_tracked,
        b.first_snapshot_date as series_start_date,
        b.latest_snapshot_date as series_end_date,
        b.starting_listeners,
        b.latest_listeners,
        b.latest_playcount,
        b.total_listener_delta,
        b.total_pct_growth,
        b.avg_weekly_pct_change

    from base b
    left join {{ ref('artist_chart_position') }} t using (artist_id)
    left join artist_genres ag using (artist_id)

),

ranked as (

    select
        artist_id,
        round(percent_rank() over (
            partition by size_band order by total_pct_growth
        )::numeric, 4) as pct_rank_in_size_band,
        round(percent_rank() over (
            partition by primary_genre order by total_pct_growth
        )::numeric, 4) as pct_rank_in_genre
    from joined
    where total_pct_growth is not null

),

final as (

    select
        j.*,
        r.pct_rank_in_size_band,
        case when j.primary_genre is not null
             then r.pct_rank_in_genre end as pct_rank_in_genre
    from joined j
    left join ranked r using (artist_id)

)

select * from final
