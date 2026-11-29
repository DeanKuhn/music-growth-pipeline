select
    artist_id,
    similar_artist_id,
    similarity_score
from {{ source('lastfm', 'artist_similarities') }}
