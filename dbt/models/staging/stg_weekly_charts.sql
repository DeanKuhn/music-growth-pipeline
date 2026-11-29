select
    artist_id,
    rank as rank_on_page,
    (page - 1) * 5 + rank as global_rank,
    page,
    snapshot_date
from {{ source('lastfm', 'weekly_charts') }}
