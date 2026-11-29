select
    artist_id,
    rank,
    page,
    snapshot_date
from {{ source('lastfm', 'weekly_charts') }}
