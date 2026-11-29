select
    id as genre_id,
    genre
from {{ source('lastfm', 'genres') }}
