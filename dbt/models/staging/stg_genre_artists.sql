select
    genre_id,
    artist_id,
    rank_in_genre
from {{ source('lastfm', 'genre_artists') }}
