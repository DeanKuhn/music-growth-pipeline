select
    artist_id,
    listeners,
    playcount,
    snapshot_date
from {{ source('lastfm', 'artist_snapshots') }}
