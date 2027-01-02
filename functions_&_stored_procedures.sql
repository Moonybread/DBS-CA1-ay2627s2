--
-- PostgreSQL database dump
--

\restrict nxQv0cQbZOV3xDV0eD6Wbwys67ZpzbFXThQBjqEcHSflygOBGHbhr4icvYaiLFx

-- Dumped from database version 18.3
-- Dumped by pg_dump version 18.3

-- Started on 2027-01-03 00:52:04

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- TOC entry 249 (class 1255 OID 67050)
-- Name: create_comment(integer, integer, character varying, integer); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.create_comment(IN p_review_id integer, IN p_member_id integer, IN p_comment_text character varying, IN p_parent_comment_id integer DEFAULT NULL::integer)
    LANGUAGE plpgsql
    AS $$
BEGIN
    -- 1. review exists
    IF NOT EXISTS (SELECT 1 FROM public.review WHERE id = p_review_id) THEN
        RAISE EXCEPTION 'This review does not exist (it may have been deleted)';
    END IF;

    -- 2. text not NULL or blank
    IF p_comment_text IS NULL OR LENGTH(TRIM(p_comment_text)) = 0 THEN
        RAISE EXCEPTION 'Comment cannot be empty';
    END IF;

    -- 3. text <= 500 characters
    IF LENGTH(p_comment_text) > 500 THEN
        RAISE EXCEPTION 'Comment cannot exceed 500 characters';
    END IF;

    IF p_parent_comment_id IS NULL THEN
        -- 4a. top-level comment: the review's author cannot comment on their own review
        IF EXISTS (SELECT 1 FROM public.review WHERE id = p_review_id AND member_id = p_member_id) THEN
            RAISE EXCEPTION 'You cannot comment on your own review, but you can reply to comments on it';
        END IF;
    ELSE
        -- 4b. reply: the parent comment must exist AND be on the same review
        IF NOT EXISTS (SELECT 1 FROM public.comment WHERE id = p_parent_comment_id AND review_id = p_review_id) THEN
            RAISE EXCEPTION 'The comment you are replying to does not exist on this review';
        END IF;
    END IF;

    -- 5. INSERT (created_at is filled in by its DEFAULT)
    INSERT INTO public.comment (review_id, member_id, comment_text, parent_comment_id)
    VALUES (p_review_id, p_member_id, p_comment_text, p_parent_comment_id);
END;
$$;


--
-- TOC entry 247 (class 1255 OID 67038)
-- Name: create_review(integer, integer, integer, character varying); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.create_review(IN p_member_id integer, IN p_product_id integer, IN p_rating integer, IN p_review_text character varying)
    LANGUAGE plpgsql
    AS $$
BEGIN
    
    -- 1. a product was chosen, and it exists
    IF p_product_id IS NULL THEN
        RAISE EXCEPTION 'Please choose a product to review';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM public.product WHERE id = p_product_id) THEN
        RAISE EXCEPTION 'The selected product does not exist';
    END IF;
    
    -- 2. member has a COMPLETED order containing this product
    IF NOT EXISTS (
    SELECT 1
    FROM public.sale_order so
    JOIN public.sale_order_item soi ON so.id = soi.sale_order_id
    WHERE so.member_id = p_member_id
      AND soi.product_id = p_product_id
      AND so.status = 'COMPLETED'
    ) THEN
    RAISE EXCEPTION 'You can only review products from your completed orders';
    END IF;

    -- 3. rating not NULL
    IF p_rating IS NULL THEN
        RAISE EXCEPTION 'Please give a rating from 1 to 5 stars';
    END IF;

    -- 4. rating 1-5
    IF p_rating < 1 OR p_rating > 5 THEN
        RAISE EXCEPTION 'Rating must be between 1 and 5';
    END IF;

    -- 5. text <= 2000 characters
    IF LENGTH(p_review_text) > 2000 THEN
        RAISE EXCEPTION 'Your review is too long (maximum 2000 characters)';
    END IF;

    -- 6. not already reviewed
    IF EXISTS (SELECT 1 FROM public.review WHERE member_id = p_member_id AND product_id = p_product_id)
    THEN
        RAISE EXCEPTION 'You have already reviewed this product. You can edit your review on the My Reviews page';
    END IF;

    -- 7. INSERT
    INSERT INTO public.review (member_id, product_id, rating, review_text)
    VALUES (p_member_id, p_product_id, p_rating, p_review_text);
END;
$$;


--
-- TOC entry 248 (class 1255 OID 67051)
-- Name: delete_comment(integer, integer); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.delete_comment(IN p_comment_id integer, IN p_member_id integer)
    LANGUAGE plpgsql
    AS $$
BEGIN
    -- 1. comment exists
    IF NOT EXISTS (SELECT 1 FROM public.comment WHERE id = p_comment_id) THEN
        RAISE EXCEPTION 'This comment does not exist (it may have been deleted)';
    END IF;

    -- 2. comment belongs to this member
    IF NOT EXISTS (SELECT 1 FROM public.comment WHERE id = p_comment_id AND member_id = p_member_id) THEN
        RAISE EXCEPTION 'You can only delete your own comments';
    END IF;

    -- 3. DELETE (its replies are deleted automatically by ON DELETE CASCADE on fk_comment_parent)
    DELETE FROM public.comment WHERE id = p_comment_id;
END;
$$;


--
-- TOC entry 250 (class 1255 OID 67040)
-- Name: delete_review(integer, integer); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.delete_review(IN p_review_id integer, IN p_member_id integer)
    LANGUAGE plpgsql
    AS $$
BEGIN
    -- 1. review exists
    IF NOT EXISTS (SELECT 1 FROM public.review WHERE id = p_review_id) THEN
        RAISE EXCEPTION 'This review does not exist (it may have been deleted)';
    END IF;
    -- 2. review belongs to this member
    IF NOT EXISTS (SELECT 1 FROM public.review WHERE id = p_review_id AND member_id = p_member_id) THEN
        RAISE EXCEPTION 'You can only delete your own reviews';
    END IF;
    -- 3. DELETE (its comments are deleted automatically by ON DELETE CASCADE on fk_comment_review)
    DELETE FROM public.review WHERE id = p_review_id;

END;
$$;


--
-- TOC entry 251 (class 1255 OID 67052)
-- Name: get_comments(integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_comments(p_review_id integer) RETURNS TABLE(comment_id integer, parent_comment_id integer, member_id integer, username character varying, comment_text character varying, created_at timestamp without time zone, depth integer)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    WITH RECURSIVE comment_tree AS (
        -- Base case: top-level comments on this review (depth 0)
        SELECT
            c.id AS comment_id,
            c.parent_comment_id,
            c.member_id,
            m.username,
            c.comment_text,
            c.created_at,
            0 AS depth
        FROM public.comment c
        JOIN public.member m ON c.member_id = m.id
        WHERE c.review_id = p_review_id
          AND c.parent_comment_id IS NULL

        UNION ALL

        -- Recursive step: comments whose parent is already in the tree (one level deeper)
        SELECT
            c.id AS comment_id,
            c.parent_comment_id,
            c.member_id,
            m.username,
            c.comment_text,
            c.created_at,
            ct.depth + 1 AS depth
        FROM public.comment c
        JOIN public.member m ON c.member_id = m.id
        JOIN comment_tree ct ON c.parent_comment_id = ct.comment_id
    )
    SELECT ct.comment_id, ct.parent_comment_id, ct.member_id, ct.username,
           ct.comment_text, ct.created_at, ct.depth
    FROM comment_tree ct
    ORDER BY ct.created_at;
END;
$$;


--
-- TOC entry 235 (class 1255 OID 67041)
-- Name: get_reviews(integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_reviews(p_member_id integer) RETURNS TABLE(review_id integer, product_id integer, product_name character varying, rating integer, review_text character varying, created_at timestamp without time zone, updated_at timestamp without time zone)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT r.id, r.product_id, p.name, r.rating, r.review_text, r.created_at, r.updated_at
    FROM public.review r
    JOIN public.product p ON r.product_id = p.id
    WHERE r.member_id = p_member_id
    ORDER BY r.created_at DESC;

END;
$$;


--
-- TOC entry 253 (class 1255 OID 67084)
-- Name: get_sale_order_summary(date, date, character varying, character varying, character varying, character varying, character varying, character varying); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_sale_order_summary(p_start_date date DEFAULT NULL::date, p_end_date date DEFAULT NULL::date, p_gender character varying DEFAULT NULL::character varying, p_product_type character varying DEFAULT NULL::character varying, p_status character varying DEFAULT NULL::character varying, p_age_group character varying DEFAULT NULL::character varying, p_sort_by character varying DEFAULT 'order_date'::character varying, p_group_by character varying DEFAULT NULL::character varying) RETURNS TABLE(group_label text, order_id integer, order_datetime timestamp without time zone, customer_name character varying, gender character, age_group text, product_name character varying, product_type character varying, quantity numeric, unit_price numeric, total_amount numeric, status character varying, order_count bigint, customer_count bigint, avg_order_value numeric)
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


--
-- TOC entry 252 (class 1255 OID 67039)
-- Name: update_review(integer, integer, integer, character varying); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.update_review(IN p_review_id integer, IN p_member_id integer, IN p_rating integer, IN p_review_text character varying)
    LANGUAGE plpgsql
    AS $$
BEGIN

    -- 1. review exists
    IF NOT EXISTS (SELECT 1 FROM public.review WHERE id = p_review_id) THEN
        RAISE EXCEPTION 'This review does not exist (it may have been deleted)';
    END IF;
    
    -- 2. review belongs to this member
    IF NOT EXISTS (SELECT 1 FROM public.review WHERE id = p_review_id AND member_id = p_member_id) THEN
        RAISE EXCEPTION 'You can only edit your own reviews';
    END IF;

    -- 3. rating not NULL
    IF p_rating IS NULL THEN
        RAISE EXCEPTION 'Please give a rating from 1 to 5 stars';
    END IF;
    -- 4. rating 1-5
    IF p_rating < 1 OR p_rating > 5 THEN
        RAISE EXCEPTION 'Rating must be between 1 and 5';
    END IF;
    -- 5. text <= 2000 characters
    IF LENGTH(p_review_text) > 2000 THEN
        RAISE EXCEPTION 'Your review is too long (maximum 2000 characters)';
    END IF;
    -- 6. UPDATE ... (don't forget updated_at)
    UPDATE public.review
    SET rating = p_rating,
        review_text = p_review_text,
        updated_at = CURRENT_TIMESTAMP
    WHERE id = p_review_id;
END;
$$;


--
-- TOC entry 234 (class 1259 OID 67008)
-- Name: comment; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.comment (
    id integer NOT NULL,
    review_id integer NOT NULL,
    member_id integer NOT NULL,
    parent_comment_id integer,
    comment_text character varying(500) NOT NULL,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_comment_not_blank CHECK ((length(TRIM(BOTH FROM comment_text)) > 0)),
    CONSTRAINT chk_comment_not_self_parent CHECK ((parent_comment_id <> id))
);


--
-- TOC entry 233 (class 1259 OID 67007)
-- Name: comment_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.comment_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5095 (class 0 OID 0)
-- Dependencies: 233
-- Name: comment_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.comment_id_seq OWNED BY public.comment.id;


--
-- TOC entry 221 (class 1259 OID 58318)
-- Name: member; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.member (
    id integer NOT NULL,
    username character varying(50) NOT NULL,
    email character varying(50) NOT NULL,
    dob date NOT NULL,
    password character varying(255) NOT NULL,
    role integer NOT NULL,
    gender character(1) NOT NULL
);


--
-- TOC entry 222 (class 1259 OID 58328)
-- Name: member_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.member_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5096 (class 0 OID 0)
-- Dependencies: 222
-- Name: member_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.member_id_seq OWNED BY public.member.id;


--
-- TOC entry 223 (class 1259 OID 58329)
-- Name: member_role; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.member_role (
    id integer NOT NULL,
    name character varying(25)
);


--
-- TOC entry 224 (class 1259 OID 58333)
-- Name: member_role_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.member_role_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5097 (class 0 OID 0)
-- Dependencies: 224
-- Name: member_role_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.member_role_id_seq OWNED BY public.member_role.id;


--
-- TOC entry 225 (class 1259 OID 58334)
-- Name: product; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.product (
    id integer NOT NULL,
    name character varying(255),
    description text,
    unit_price numeric NOT NULL,
    stock_quantity numeric DEFAULT 0 NOT NULL,
    country character varying(100),
    product_type character varying(50),
    image_url character varying(255) DEFAULT '/images/product.png'::character varying,
    manufactured_on timestamp without time zone
);


--
-- TOC entry 226 (class 1259 OID 58344)
-- Name: product_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.product_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5098 (class 0 OID 0)
-- Dependencies: 226
-- Name: product_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.product_id_seq OWNED BY public.product.id;


--
-- TOC entry 232 (class 1259 OID 66980)
-- Name: review; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.review (
    id integer NOT NULL,
    member_id integer NOT NULL,
    product_id integer NOT NULL,
    rating integer NOT NULL,
    review_text character varying(2000),
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_review_rating CHECK (((rating >= 1) AND (rating <= 5)))
);


--
-- TOC entry 231 (class 1259 OID 66979)
-- Name: review_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.review_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5099 (class 0 OID 0)
-- Dependencies: 231
-- Name: review_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.review_id_seq OWNED BY public.review.id;


--
-- TOC entry 227 (class 1259 OID 58345)
-- Name: sale_order; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sale_order (
    id integer NOT NULL,
    member_id integer,
    order_datetime timestamp without time zone NOT NULL,
    status character varying(10)
);


--
-- TOC entry 228 (class 1259 OID 58350)
-- Name: sale_order_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.sale_order_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5100 (class 0 OID 0)
-- Dependencies: 228
-- Name: sale_order_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.sale_order_id_seq OWNED BY public.sale_order.id;


--
-- TOC entry 229 (class 1259 OID 58351)
-- Name: sale_order_item; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sale_order_item (
    id integer NOT NULL,
    sale_order_id integer NOT NULL,
    product_id integer NOT NULL,
    quantity numeric NOT NULL
);


--
-- TOC entry 230 (class 1259 OID 58360)
-- Name: sale_order_item_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.sale_order_item_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5101 (class 0 OID 0)
-- Dependencies: 230
-- Name: sale_order_item_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.sale_order_item_id_seq OWNED BY public.sale_order_item.id;


--
-- TOC entry 4906 (class 2604 OID 67011)
-- Name: comment id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment ALTER COLUMN id SET DEFAULT nextval('public.comment_id_seq'::regclass);


--
-- TOC entry 4896 (class 2604 OID 58361)
-- Name: member id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member ALTER COLUMN id SET DEFAULT nextval('public.member_id_seq'::regclass);


--
-- TOC entry 4897 (class 2604 OID 58362)
-- Name: member_role id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member_role ALTER COLUMN id SET DEFAULT nextval('public.member_role_id_seq'::regclass);


--
-- TOC entry 4898 (class 2604 OID 58363)
-- Name: product id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.product ALTER COLUMN id SET DEFAULT nextval('public.product_id_seq'::regclass);


--
-- TOC entry 4903 (class 2604 OID 66983)
-- Name: review id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review ALTER COLUMN id SET DEFAULT nextval('public.review_id_seq'::regclass);


--
-- TOC entry 4901 (class 2604 OID 58364)
-- Name: sale_order id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order ALTER COLUMN id SET DEFAULT nextval('public.sale_order_id_seq'::regclass);


--
-- TOC entry 4902 (class 2604 OID 58365)
-- Name: sale_order_item id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item ALTER COLUMN id SET DEFAULT nextval('public.sale_order_item_id_seq'::regclass);


--
-- TOC entry 4931 (class 2606 OID 67022)
-- Name: comment comment_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment
    ADD CONSTRAINT comment_pkey PRIMARY KEY (id);


--
-- TOC entry 4912 (class 2606 OID 58367)
-- Name: member member_email_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT member_email_key UNIQUE (email);


--
-- TOC entry 4914 (class 2606 OID 58369)
-- Name: member member_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT member_pkey PRIMARY KEY (id);


--
-- TOC entry 4918 (class 2606 OID 58371)
-- Name: member_role member_role_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member_role
    ADD CONSTRAINT member_role_pkey PRIMARY KEY (id);


--
-- TOC entry 4916 (class 2606 OID 58373)
-- Name: member member_username_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT member_username_key UNIQUE (username);


--
-- TOC entry 4920 (class 2606 OID 58375)
-- Name: product product_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.product
    ADD CONSTRAINT product_pkey PRIMARY KEY (id);


--
-- TOC entry 4927 (class 2606 OID 66994)
-- Name: review review_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT review_pkey PRIMARY KEY (id);


--
-- TOC entry 4924 (class 2606 OID 58377)
-- Name: sale_order_item sale_order_item_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item
    ADD CONSTRAINT sale_order_item_pkey PRIMARY KEY (id);


--
-- TOC entry 4922 (class 2606 OID 58379)
-- Name: sale_order sale_order_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order
    ADD CONSTRAINT sale_order_pkey PRIMARY KEY (id);


--
-- TOC entry 4929 (class 2606 OID 66996)
-- Name: review uq_review_member_product; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT uq_review_member_product UNIQUE (member_id, product_id);


--
-- TOC entry 4932 (class 1259 OID 67079)
-- Name: idx_comment_parent_comment_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_comment_parent_comment_id ON public.comment USING btree (parent_comment_id);


--
-- TOC entry 4933 (class 1259 OID 67078)
-- Name: idx_comment_review_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_comment_review_id ON public.comment USING btree (review_id);


--
-- TOC entry 4925 (class 1259 OID 67077)
-- Name: idx_review_product_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_review_product_id ON public.review USING btree (product_id);


--
-- TOC entry 4940 (class 2606 OID 67028)
-- Name: comment fk_comment_member; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment
    ADD CONSTRAINT fk_comment_member FOREIGN KEY (member_id) REFERENCES public.member(id);


--
-- TOC entry 4941 (class 2606 OID 67033)
-- Name: comment fk_comment_parent; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment
    ADD CONSTRAINT fk_comment_parent FOREIGN KEY (parent_comment_id) REFERENCES public.comment(id) ON DELETE CASCADE;


--
-- TOC entry 4942 (class 2606 OID 67023)
-- Name: comment fk_comment_review; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment
    ADD CONSTRAINT fk_comment_review FOREIGN KEY (review_id) REFERENCES public.review(id) ON DELETE CASCADE;


--
-- TOC entry 4934 (class 2606 OID 58380)
-- Name: member fk_member_role_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT fk_member_role_id FOREIGN KEY (role) REFERENCES public.member_role(id);


--
-- TOC entry 4938 (class 2606 OID 66997)
-- Name: review fk_review_member; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT fk_review_member FOREIGN KEY (member_id) REFERENCES public.member(id);


--
-- TOC entry 4939 (class 2606 OID 67002)
-- Name: review fk_review_product; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT fk_review_product FOREIGN KEY (product_id) REFERENCES public.product(id);


--
-- TOC entry 4936 (class 2606 OID 58385)
-- Name: sale_order_item fk_sale_order_item_product; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item
    ADD CONSTRAINT fk_sale_order_item_product FOREIGN KEY (product_id) REFERENCES public.product(id);


--
-- TOC entry 4937 (class 2606 OID 58390)
-- Name: sale_order_item fk_sale_order_item_sale_order; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item
    ADD CONSTRAINT fk_sale_order_item_sale_order FOREIGN KEY (sale_order_id) REFERENCES public.sale_order(id);


--
-- TOC entry 4935 (class 2606 OID 58395)
-- Name: sale_order fk_sale_order_member; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order
    ADD CONSTRAINT fk_sale_order_member FOREIGN KEY (member_id) REFERENCES public.member(id);


-- Completed on 2027-01-03 00:52:04

--
-- PostgreSQL database dump complete
--

\unrestrict nxQv0cQbZOV3xDV0eD6Wbwys67ZpzbFXThQBjqEcHSflygOBGHbhr4icvYaiLFx

