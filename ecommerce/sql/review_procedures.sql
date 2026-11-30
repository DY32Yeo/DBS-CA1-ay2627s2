-- ============================================
-- CA1: REVIEW PROCEDURES AND FUNCTIONS
-- Run after review_comment_tables.sql
--
-- Procedures (CALL) change data:  create_review, update_review, delete_review
-- Functions (SELECT) return data:  get_reviews
--
-- Every check raises an EXCEPTION with a message. The exception stops the
-- procedure (nothing is saved) and the message is sent back to Node.js,
-- which shows it on the page.
-- ============================================


-- ============================================
-- create_review
-- A member reviews a product they bought in a COMPLETED order.
-- One review per member per product.
-- Example: CALL create_review(2, 11, 4, 'Solid bottle');
-- ============================================
CREATE OR REPLACE PROCEDURE create_review(
    p_member_id INT,
    p_product_id INT,
    p_rating INT,
    p_review_text VARCHAR
)
AS $$
DECLARE
    v_member_id INT;
    v_product_id INT;
    v_review_id INT;
BEGIN
    -- 1. The member must exist
    SELECT id INTO v_member_id FROM member WHERE id = p_member_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Member does not exist.';
    END IF;

    -- 2. The product must exist
    SELECT id INTO v_product_id FROM product WHERE id = p_product_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Product does not exist.';
    END IF;

    -- 3. Rating must be 1 to 5
    IF p_rating IS NULL OR p_rating NOT BETWEEN 1 AND 5 THEN
        RAISE EXCEPTION 'Rating must be between 1 and 5.';
    END IF;

    -- 4. Review text cannot be empty or only spaces
    IF p_review_text IS NULL OR TRIM(p_review_text) = '' THEN
        RAISE EXCEPTION 'Review text cannot be empty.';
    END IF;

    -- 5. Review text cannot be longer than the column allows
    IF LENGTH(TRIM(p_review_text)) > 500 THEN
        RAISE EXCEPTION 'Review text cannot be longer than 500 characters.';
    END IF;

    -- 6. The member must have a COMPLETED order that contains this product
    IF NOT EXISTS (
        SELECT so.id
        FROM sale_order so
        JOIN sale_order_item soi ON soi.sale_order_id = so.id
        WHERE so.member_id = p_member_id
          AND soi.product_id = p_product_id
          AND so.status = 'COMPLETED'
    ) THEN
        RAISE EXCEPTION 'You can only review products from your completed orders.';
    END IF;

    -- 7. Only one review per member per product
    SELECT id INTO v_review_id
    FROM review
    WHERE member_id = p_member_id AND product_id = p_product_id;
    IF FOUND THEN
        RAISE EXCEPTION 'You have already reviewed this product. Update your existing review instead.';
    END IF;

    -- All checks passed: save the review
    INSERT INTO review (member_id, product_id, rating, review_text)
    VALUES (p_member_id, p_product_id, p_rating, TRIM(p_review_text));
END;
$$ LANGUAGE plpgsql;


-- ============================================
-- update_review
-- A member changes the rating and text of their OWN review.
-- Example: CALL update_review(1, 2, 4, 'Still good after a month');
-- ============================================
CREATE OR REPLACE PROCEDURE update_review(
    p_review_id INT,
    p_member_id INT,
    p_rating INT,
    p_review_text VARCHAR
)
AS $$
DECLARE
    v_owner_id INT;
BEGIN
    -- 1. The review must exist (and we find out who wrote it)
    SELECT member_id INTO v_owner_id FROM review WHERE id = p_review_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review not found.';
    END IF;

    -- 2. Only the author can update it
    IF v_owner_id <> p_member_id THEN
        RAISE EXCEPTION 'You can only update your own reviews.';
    END IF;

    -- 3-5. Same rating and text rules as create_review
    IF p_rating IS NULL OR p_rating NOT BETWEEN 1 AND 5 THEN
        RAISE EXCEPTION 'Rating must be between 1 and 5.';
    END IF;

    IF p_review_text IS NULL OR TRIM(p_review_text) = '' THEN
        RAISE EXCEPTION 'Review text cannot be empty.';
    END IF;

    IF LENGTH(TRIM(p_review_text)) > 500 THEN
        RAISE EXCEPTION 'Review text cannot be longer than 500 characters.';
    END IF;

    -- All checks passed: save the changes and record when
    UPDATE review
    SET rating = p_rating,
        review_text = TRIM(p_review_text),
        updated_at = NOW()
    WHERE id = p_review_id;
END;
$$ LANGUAGE plpgsql;


-- ============================================
-- delete_review
-- A member deletes their OWN review.
-- The comments on it are removed by ON DELETE CASCADE (fk_comment_review).
-- Example: CALL delete_review(4, 2);
-- ============================================
CREATE OR REPLACE PROCEDURE delete_review(
    p_review_id INT,
    p_member_id INT
)
AS $$
DECLARE
    v_owner_id INT;
BEGIN
    -- 1. The review must exist
    SELECT member_id INTO v_owner_id FROM review WHERE id = p_review_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review not found.';
    END IF;

    -- 2. Only the author can delete it
    IF v_owner_id <> p_member_id THEN
        RAISE EXCEPTION 'You can only delete your own reviews.';
    END IF;

    -- Delete the review; CASCADE deletes its comments and replies
    DELETE FROM review WHERE id = p_review_id;
END;
$$ LANGUAGE plpgsql;


-- ============================================
-- get_reviews
-- All reviews written by one member, newest change first.
-- Example: SELECT * FROM get_reviews(2);
-- ============================================
CREATE OR REPLACE FUNCTION get_reviews(p_member_id INT)
RETURNS TABLE (
    review_id INT,
    product_id INT,
    product_name VARCHAR,
    rating SMALLINT,
    review_text VARCHAR,
    created_at TIMESTAMP,
    updated_at TIMESTAMP
)
AS $$
DECLARE
    v_member_id INT;
BEGIN
    -- The member must exist
    SELECT id INTO v_member_id FROM member WHERE id = p_member_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Member does not exist.';
    END IF;

    RETURN QUERY
    SELECT r.id, r.product_id, p.name, r.rating, r.review_text, r.created_at, r.updated_at
    FROM review r
    JOIN product p ON p.id = r.product_id
    WHERE r.member_id = p_member_id
    ORDER BY r.updated_at DESC;
END;
$$ LANGUAGE plpgsql;
