-- ============================================
-- ADMIN DASHBOARD: SALES ORDER SUMMARY
-- Joins member, sale_order, sale_order_item, product
-- Every filter is optional: NULL = no filter
-- Contains: get_sale_order_summary (function)
-- ============================================


-- ============================================
-- get_sale_order_summary
-- p_group_by NULL      -> one row per order item (detail rows for the table)
-- p_group_by given     -> one row per group, with totals (aggregation)
-- p_group_by 'all'     -> one row with the overall totals (used for the dashboard's stat cards)
--
-- Usage:
--   SELECT * FROM get_sale_order_summary();                                  -- everything
--   SELECT * FROM get_sale_order_summary('2025-01-01', '2025-03-31');        -- date range
--   SELECT * FROM get_sale_order_summary(NULL, NULL, 'F', NULL, 'COMPLETED');-- female, completed
--   SELECT * FROM get_sale_order_summary(NULL, NULL, NULL, NULL, NULL, NULL, 'total_amount', 'product_type');
--   SELECT * FROM get_sale_order_summary(NULL, NULL, NULL, NULL, 'COMPLETED', NULL, NULL, 'all');  -- totals
-- ============================================
-- The return columns changed during development, and CREATE OR REPLACE cannot change
-- a function's return columns, so drop the old version first.
DROP FUNCTION IF EXISTS get_sale_order_summary(DATE, DATE, VARCHAR, VARCHAR, VARCHAR, VARCHAR, VARCHAR, VARCHAR);

CREATE OR REPLACE FUNCTION get_sale_order_summary(
    p_start_date   DATE    DEFAULT NULL,
    p_end_date     DATE    DEFAULT NULL,
    p_gender       VARCHAR DEFAULT NULL,   -- 'M' / 'F'
    p_product_type VARCHAR DEFAULT NULL,   -- e.g. 'Tumbler'
    p_status       VARCHAR DEFAULT NULL,   -- 'COMPLETED' / 'PACKING' / 'CANCELLED'
    p_age_group    VARCHAR DEFAULT NULL,   -- 'Under 25' / '25-34' / '35-44' / '45+'
    p_sort_by      VARCHAR DEFAULT 'order_date',
    p_group_by     VARCHAR DEFAULT NULL    -- NULL / 'product_type' / 'gender' / 'status' / 'age_group' / 'month' / 'all'
)
-- Column types match the real table columns, so few conversions are needed below
RETURNS TABLE (
    group_label    TEXT,       -- grouped rows only (e.g. 'Tumbler'); NULL for detail rows
    order_id       INT,
    order_datetime TIMESTAMP,
    customer_name  VARCHAR,
    gender         CHAR(1),
    age_group      TEXT,
    product_name   VARCHAR,
    product_type   VARCHAR,
    quantity       NUMERIC,
    unit_price     NUMERIC,
    total_amount   NUMERIC,
    status         VARCHAR,
    order_count    BIGINT,     -- grouped rows only
    customer_count BIGINT,     -- grouped rows only
    avg_order_value NUMERIC    -- grouped rows only: total_amount / order_count
)
LANGUAGE plpgsql
AS $$
BEGIN
    -- ---------- VALIDATION ----------
    -- no sort chosen -> default to latest orders first
    p_sort_by := COALESCE(p_sort_by, 'order_date');

    -- 1. start date not after end date
    IF p_start_date > p_end_date THEN
        RAISE EXCEPTION 'Start date (%) cannot be after end date (%)', p_start_date, p_end_date;
    END IF;

    -- 2. gender is M or F
    IF p_gender NOT IN ('M', 'F') THEN
        RAISE EXCEPTION 'Invalid gender "%". Use M or F', p_gender;
    END IF;

    -- 3. status is one of the 3 order statuses
    IF p_status NOT IN ('COMPLETED', 'PACKING', 'CANCELLED') THEN
        RAISE EXCEPTION 'Invalid status "%". Use COMPLETED, PACKING or CANCELLED', p_status;
    END IF;

    -- 4. age group is one of the 4 bands
    IF p_age_group NOT IN ('Under 25', '25-34', '35-44', '45+') THEN
        RAISE EXCEPTION 'Invalid age group "%". Use Under 25, 25-34, 35-44 or 45+', p_age_group;
    END IF;

    -- 5. product type is one that exists in the product table
    IF p_product_type IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM public.product pr WHERE pr.product_type = p_product_type) THEN
        RAISE EXCEPTION 'Invalid product category "%"', p_product_type;
    END IF;

    -- 6. sort option matches the page's Sort By dropdown
    IF p_sort_by NOT IN ('order_date', 'total_amount', 'customer_name', 'status') THEN
        RAISE EXCEPTION 'Invalid sort option "%". Use order_date, total_amount, customer_name or status', p_sort_by;
    END IF;

    -- 7. group-by option
    IF p_group_by NOT IN ('product_type', 'gender', 'status', 'age_group', 'month', 'all') THEN
        RAISE EXCEPTION 'Invalid group option "%". Use product_type, gender, status, age_group, month or all', p_group_by;
    END IF;

    -- ---------- QUERY ----------
    -- Both halves read from the same subquery b: it joins the 4 tables,
    -- works out age_group and the line total, and applies the filters.
    -- Only ONE half returns rows: detail when p_group_by IS NULL, grouped otherwise.
    RETURN QUERY
    SELECT u.*
    FROM (
        -- ===== Detail rows: one per order item =====
        SELECT
            NULL::TEXT              AS group_label,     -- not used for detail rows
            b.order_id, b.order_datetime, b.customer_name, b.gender, b.age_group,
            b.product_name, b.product_type, b.quantity, b.unit_price, b.total_amount, b.status,
            NULL::BIGINT            AS order_count,     -- grouped rows only
            NULL::BIGINT            AS customer_count,  -- grouped rows only
            NULL::NUMERIC           AS avg_order_value  -- grouped rows only
        FROM (
            SELECT
                so.id                       AS order_id,
                so.order_datetime           AS order_datetime,
                m.id                        AS member_id,
                m.username                  AS customer_name,
                m.gender                    AS gender,
                CASE
                    WHEN DATE_PART('year', AGE(m.dob)) < 25 THEN 'Under 25'
                    WHEN DATE_PART('year', AGE(m.dob)) < 35 THEN '25-34'
                    WHEN DATE_PART('year', AGE(m.dob)) < 45 THEN '35-44'
                    ELSE '45+'
                END                         AS age_group,
                p.name                      AS product_name,
                p.product_type              AS product_type,
                soi.quantity                AS quantity,
                p.unit_price                AS unit_price,
                soi.quantity * p.unit_price AS total_amount,
                so.status                   AS status
            FROM public.sale_order so
            JOIN public.member m            ON so.member_id = m.id
            JOIN public.sale_order_item soi ON soi.sale_order_id = so.id
            JOIN public.product p           ON soi.product_id = p.id
            WHERE (p_start_date   IS NULL OR so.order_datetime::DATE >= p_start_date)
              AND (p_end_date     IS NULL OR so.order_datetime::DATE <= p_end_date)
              AND (p_gender       IS NULL OR m.gender = p_gender)
              AND (p_product_type IS NULL OR p.product_type = p_product_type)
              AND (p_status       IS NULL OR so.status = p_status)
        ) b
        WHERE p_group_by IS NULL
          -- age_group is calculated inside b, so it is filtered out here
          AND (p_age_group IS NULL OR b.age_group = p_age_group)

        UNION ALL

        -- ===== Grouped rows: one per group, with totals =====
        SELECT
            CASE p_group_by
                WHEN 'product_type' THEN b.product_type
                WHEN 'gender'       THEN b.gender
                WHEN 'status'       THEN b.status
                WHEN 'age_group'    THEN b.age_group
                WHEN 'month'        THEN TO_CHAR(b.order_datetime, 'YYYY-MM')
                WHEN 'all'          THEN 'All orders'     -- every row in one group = overall totals
            END                           AS group_label,     -- e.g. 'Tumbler' or '2025-03'
            NULL::INT                     AS order_id,
            MAX(b.order_datetime)         AS order_datetime,  -- latest order in the group
            NULL::VARCHAR                 AS customer_name,
            NULL::CHAR(1)                 AS gender,
            NULL::TEXT                    AS age_group,
            NULL::VARCHAR                 AS product_name,
            NULL::VARCHAR                 AS product_type,
            SUM(b.quantity)               AS quantity,        -- total items sold
            NULL::NUMERIC                 AS unit_price,
            SUM(b.total_amount)           AS total_amount,    -- total sales value
            NULL::VARCHAR                 AS status,
            COUNT(DISTINCT b.order_id)    AS order_count,     -- DISTINCT: one order has many items
            COUNT(DISTINCT b.member_id)   AS customer_count,
            ROUND(SUM(b.total_amount) / COUNT(DISTINCT b.order_id), 2) AS avg_order_value
        FROM (
            -- same subquery as above
            SELECT
                so.id                       AS order_id,
                so.order_datetime           AS order_datetime,
                m.id                        AS member_id,
                m.username                  AS customer_name,
                m.gender                    AS gender,
                CASE
                    WHEN DATE_PART('year', AGE(m.dob)) < 25 THEN 'Under 25'
                    WHEN DATE_PART('year', AGE(m.dob)) < 35 THEN '25-34'
                    WHEN DATE_PART('year', AGE(m.dob)) < 45 THEN '35-44'
                    ELSE '45+'
                END                         AS age_group,
                p.name                      AS product_name,
                p.product_type              AS product_type,
                soi.quantity                AS quantity,
                p.unit_price                AS unit_price,
                soi.quantity * p.unit_price AS total_amount,
                so.status                   AS status
            FROM public.sale_order so
            JOIN public.member m            ON so.member_id = m.id
            JOIN public.sale_order_item soi ON soi.sale_order_id = so.id
            JOIN public.product p           ON soi.product_id = p.id
            WHERE (p_start_date   IS NULL OR so.order_datetime::DATE >= p_start_date)
              AND (p_end_date     IS NULL OR so.order_datetime::DATE <= p_end_date)
              AND (p_gender       IS NULL OR m.gender = p_gender)
              AND (p_product_type IS NULL OR p.product_type = p_product_type)
              AND (p_status       IS NULL OR so.status = p_status)
        ) b
        WHERE p_group_by IS NOT NULL
          AND (p_age_group IS NULL OR b.age_group = p_age_group)
        GROUP BY 1                                  -- 1 = the first column (group_label)
    ) u
    -- One CASE per sort option, because each CASE can only return one data type.
    -- Only the CASE matching p_sort_by has values; the others are NULL and change nothing.
    ORDER BY
        CASE WHEN p_sort_by = 'order_date'    THEN u.order_datetime END DESC,
        CASE WHEN p_sort_by = 'total_amount'  THEN u.total_amount   END DESC,
        CASE WHEN p_sort_by = 'customer_name' THEN u.customer_name  END ASC,
        CASE WHEN p_sort_by = 'status'        THEN u.status         END ASC,
        u.group_label ASC,          -- tie-breakers so the order is always the same
        u.order_datetime DESC,
        u.order_id ASC;
END;
$$;
