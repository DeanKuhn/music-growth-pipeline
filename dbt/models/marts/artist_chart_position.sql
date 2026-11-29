with final as (

    select
        a.artist_id,
        a.artist_name,
        a.mbid,
        min(wc.global_rank) as global_rank

    from {{ ref('stg_artists') }} a
    left join {{ ref('stg_weekly_charts') }} wc on a.artist_id = wc.artist_id
    group by a.artist_id, a.artist_name, a.mbid

)

select * from final
