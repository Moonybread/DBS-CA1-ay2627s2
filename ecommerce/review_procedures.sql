-- ============================================
-- create_review
-- A member reviews a product they ordered in a COMPLETED order
-- Usage: CALL create_review(member_id, product_id, rating, 'text');
-- ============================================
CREATE OR REPLACE PROCEDURE create_review(
    p_member_id   INT,
    p_product_id  INT,
    p_rating      INT,
    p_review_text VARCHAR
)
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

-- ============================================
-- update_review
-- A member updates their own review
-- Usage: CALL update_review(review_id, member_id, rating, 'text');
-- ============================================
CREATE OR REPLACE PROCEDURE update_review(
    p_review_id   INT,
    p_member_id   INT,
    p_rating      INT,
    p_review_text VARCHAR
)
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


-- ============================================
-- delete_review
-- A member deletes their own review (its comments are deleted too)
-- Usage: CALL delete_review(review_id, member_id);
-- ============================================
CREATE OR REPLACE PROCEDURE delete_review(
    p_review_id INT,
    p_member_id INT
)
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


-- ============================================
-- get_reviews
-- Returns all of one member's reviews, with the product name
-- Usage: SELECT * FROM get_reviews(member_id);
-- ============================================
CREATE OR REPLACE FUNCTION get_reviews(
    p_member_id INT
)
RETURNS TABLE (
    review_id    INT,
    product_id   INT,
    product_name VARCHAR,
    rating       INT,
    review_text  VARCHAR,
    created_at   TIMESTAMP,
    updated_at   TIMESTAMP
)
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
