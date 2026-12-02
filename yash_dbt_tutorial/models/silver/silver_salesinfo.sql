{{ config(
    materialized='table'
) }}

WITH sales AS
(
    SELECT
        sales_id,
        product_sk,
        customer_sk,
        date_sk,
        CAST(gross_amount AS DECIMAL(18, 2)) AS gross_amount,
        UPPER(TRIM(payment_method)) AS payment_method
    FROM
        {{ ref('bronze_sales') }}
    WHERE
        sales_id IS NOT NULL
),

products AS
(
    SELECT
        product_sk,
        INITCAP(TRIM(category)) AS category
    FROM
        {{ ref('bronze_product') }}
),

customer AS
(
    SELECT
        customer_sk,
        UPPER(TRIM(gender)) AS gender
    FROM
        {{ ref('bronze_customer') }}
),

enriched_sales AS
(
    SELECT
        sales.sales_id,
        sales.product_sk,
        sales.customer_sk,
        sales.date_sk,
        sales.gross_amount,

        COALESCE(
            sales.payment_method, 'UNKNOWN'
        ) AS payment_method,

        COALESCE(
            products.category, 'Unknown'
        ) AS category,

        COALESCE(
            customer.gender, 'UNKNOWN'
        ) AS gender,

        CASE
            WHEN sales.gross_amount IS NULL THEN 'UNKNOWN'
            WHEN sales.gross_amount < 0 THEN 'NEGATIVE'
            WHEN sales.gross_amount = 0 THEN 'ZERO'
            ELSE 'POSITIVE'
        END AS amount_status,

        CASE
            WHEN sales.gross_amount IS NULL THEN 'Unknown'
            WHEN sales.gross_amount < 0 THEN 'Negative'
            WHEN sales.gross_amount < 1000 THEN 'Low'
            WHEN sales.gross_amount < 5000 THEN 'Medium'
            ELSE 'High'
        END AS sales_value_category,

        CASE
            WHEN products.product_sk IS NULL THEN FALSE
            ELSE TRUE
        END AS is_valid_product,

        CASE
            WHEN customer.customer_sk IS NULL THEN FALSE
            ELSE TRUE
        END AS is_valid_customer,

        CURRENT_TIMESTAMP() AS processed_at

    FROM sales

    LEFT JOIN products
        ON sales.product_sk = products.product_sk

    LEFT JOIN customer
        ON sales.customer_sk = customer.customer_sk
)

SELECT * FROM enriched_sales