with final as (

    select
        g.genre_id,
        g.genre,

        count(g.artist_id) as artist_count,
        round(avg(b.latest_listeners, 0), 0) as avg_listeners,
        round(
            avg(nullif(b.latest_playcount::numeric, 0) / b.latest_listeners, 0), 2
        ) as avg_plays_per_listener,
        count(
            distinct case when b.size_band_sort >= 5 then g.artist_id end
        ) as large_count,
        count(
            distinct case when b.size_band_sort < 5 then g.artist_id end
        ) as small_count

    from {{ ref('int_artist_genres') }} g
    join {{ ref('int_artist_base') }} b on g.artist_id = b.artist_id

    group by g.genre_id, g.genre
    order by avg_listeners desc

)

select * from final
