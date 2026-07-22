-- stg_reviews.sql

with source as (
    select * from {{ source('raw', 'order_reviews') }}
),

renamed as (
    select
        review_id,
        order_id,
        cast(review_score as integer)           as review_score,
        review_comment_title                    as review_title,
        review_comment_message                  as review_body,
        cast(review_creation_date as timestamp) as review_created_at,
        cast(review_answer_timestamp as timestamp) as review_answered_at,

        -- convenience flag: negative if score <= 2
        case when cast(review_score as integer) <= 2 then true else false end as is_negative_review
    from source
)

select * from renamed
