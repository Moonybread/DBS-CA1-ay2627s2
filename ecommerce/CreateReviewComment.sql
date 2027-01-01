-- ============================================
-- DROP NEW TABLES (for clean re-runs)
-- Drop comment first because it depends on review
-- ============================================
DROP TABLE IF EXISTS public.comment CASCADE;
DROP TABLE IF EXISTS public.review CASCADE;

-- ============================================
-- CREATE REVIEW TABLE
-- ============================================
CREATE TABLE public.review (
    id SERIAL PRIMARY KEY,
    member_id INTEGER NOT NULL,
    product_id INTEGER NOT NULL,
    rating INTEGER NOT NULL,
    review_text VARCHAR(2000),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    -- Links to existing tables
    CONSTRAINT fk_review_member FOREIGN KEY (member_id) REFERENCES public.member(id),
    CONSTRAINT fk_review_product FOREIGN KEY (product_id) REFERENCES public.product(id),

    -- Rating is required and must be 1 to 5
    CONSTRAINT chk_review_rating CHECK (rating BETWEEN 1 AND 5),

    -- One review per member per product
    CONSTRAINT uq_review_member_product UNIQUE (member_id, product_id)
);
-- ============================================
-- CREATE COMMENT TABLE
-- ============================================
CREATE TABLE public.comment (
    id SERIAL PRIMARY KEY,
    review_id INTEGER NOT NULL,
    member_id INTEGER NOT NULL,
    parent_comment_id INTEGER,
    comment_text VARCHAR(500) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    -- Deleting a review deletes all its comments
    CONSTRAINT fk_comment_review FOREIGN KEY (review_id)
        REFERENCES public.review(id) ON DELETE CASCADE,

    -- Any member (including admins) can comment
    CONSTRAINT fk_comment_member FOREIGN KEY (member_id)
        REFERENCES public.member(id),

    -- NULL = top-level comment, otherwise a reply
    -- Deleting a comment deletes all its replies
    CONSTRAINT fk_comment_parent FOREIGN KEY (parent_comment_id)
        REFERENCES public.comment(id) ON DELETE CASCADE,

    -- No blank comments (e.g. just spaces)
    CONSTRAINT chk_comment_not_blank CHECK (LENGTH(TRIM(comment_text)) > 0),

    -- A comment cannot reply to itself
    CONSTRAINT chk_comment_not_self_parent CHECK (parent_comment_id <> id)
);

-- ============================================
-- INDEXES
-- PostgreSQL automatically indexes PRIMARY KEY and UNIQUE columns, but NOT
-- foreign keys. These indexes speed up the lookups the app does most often,
-- so it stays fast as the number of reviews and comments grows.
-- (uq_review_member_product already covers lookups by member_id, e.g. get_reviews)
-- ============================================

-- Product page: find all reviews of one product
CREATE INDEX IF NOT EXISTS idx_review_product_id ON public.review (product_id);

-- get_comments base case: find the comments on one review
CREATE INDEX IF NOT EXISTS idx_comment_review_id ON public.comment (review_id);

-- get_comments recursive step (c.parent_comment_id = ct.comment_id) and
-- ON DELETE CASCADE: find the replies to one comment
CREATE INDEX IF NOT EXISTS idx_comment_parent_comment_id ON public.comment (parent_comment_id);
