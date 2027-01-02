-- ============================================
-- COMMENT PROCEDURES AND FUNCTIONS
-- Run CreateReviewComment.sql first (creates the comment table)
-- Contains: create_comment, delete_comment (procedures)
--           get_comments (function)
-- ============================================


-- ============================================
-- create_comment
-- Top-level comment (p_parent_comment_id NULL): anyone except the review's author
-- Reply (p_parent_comment_id given): anyone, including the review's author
-- Usage: CALL create_comment(review_id, member_id, 'text');            -- top-level
--        CALL create_comment(review_id, member_id, 'text', parent_id); -- reply
-- ============================================
CREATE OR REPLACE PROCEDURE create_comment(
    p_review_id         INT,
    p_member_id         INT,
    p_comment_text      VARCHAR,
    p_parent_comment_id INT DEFAULT NULL
)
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


-- ============================================
-- delete_comment
-- A member deletes their own comment (its replies are deleted too)
-- Usage: CALL delete_comment(comment_id, member_id);
-- ============================================
CREATE OR REPLACE PROCEDURE delete_comment(
    p_comment_id INT,
    p_member_id  INT
)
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


-- ============================================
-- get_comments
-- Returns all comments on one review as a tree, with depth (0 = top-level)
-- Usage: SELECT * FROM get_comments(review_id);
-- ============================================
CREATE OR REPLACE FUNCTION get_comments(
    p_review_id INT
)
RETURNS TABLE (
    comment_id        INT,
    parent_comment_id INT,
    member_id         INT,
    username          VARCHAR,
    comment_text      VARCHAR,
    created_at        TIMESTAMP,
    depth             INT
)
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
