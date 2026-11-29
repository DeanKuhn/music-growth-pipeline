with genres as (

  select * from {{ ref('stg_genres') }}

),

genre_artists as (

  select * from {{ ref('stg_genre_artists') }}

),

mapping as (

  select
    a.artist_id,
    a.genre_id,
    a.rank_in_genre,
    g.genre,
    row_number() over (
      partition by a.artist_id order by a.rank_in_genre, a.genre_id
    ) as rn_rank_in_genre

  from genre_artists a

  inner join genres g
    on a.genre_id = g.genre_id

),

final as (

  select
    artist_id,
    genre_id,
    rank_in_genre,
    genre,
    rn_rank_in_genre = 1 as is_primary_genre

  from mapping

)

select * from final
