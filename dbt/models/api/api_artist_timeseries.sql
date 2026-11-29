with timeseries as (

    select
        artist_id,
        snapshot_date,
        week_number,
        listeners,
        playcount,
        listener_delta,
        listener_pct_change,
        listeners_indexed

    from {{ ref('int_weekly_snapshots') }}

)

select * from timeseries
