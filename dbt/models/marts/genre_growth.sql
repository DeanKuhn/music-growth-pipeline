with growth as (

    select * from {{ ref('artist_growth_panel') }}

),

genre_artists as (

    select * from {{ ref('int_artist_genres') }}

),

final as (

    select
        ga.genre,
        count(ga.artist_id) as artist_count,

        round(
            avg(gr.pct_growth)::numeric, 2
        ) as avg_total_pct_growth,

        round(
            percentile_cont(0.5) within group
            (order by gr.pct_growth)::numeric, 2
        ) as median_total_pct_growth,

        round(
            avg(gr.end_listeners)::numeric, 2
        ) as avg_listeners

    from growth gr
    join genre_artists ga on gr.artist_id = ga.artist_id

    group by genre
    having count(*) >= 50

)

select * from final
