select
    id as artist_id,
    name as artist_name,
    mbid
from {{ source('lastfm', 'artists') }}
