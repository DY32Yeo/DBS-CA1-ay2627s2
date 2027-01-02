-- ============================================
-- create_review
-- CALL create_review(2, 11, 4, 'Solid bottle');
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
    -- check member and product exist
    SELECT id INTO v_member_id FROM member WHERE id = p_member_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Member does not exist.';
    END IF;

    SELECT id INTO v_product_id FROM product WHERE id = p_product_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Product does not exist.';
    END IF;

    IF p_rating IS NULL OR p_rating NOT BETWEEN 1 AND 5 THEN
        RAISE EXCEPTION 'Rating must be between 1 and 5.';
    END IF;

    IF p_review_text IS NULL OR TRIM(E' \n\r\t' FROM p_review_text) = '' THEN
        RAISE EXCEPTION 'Review text cannot be empty.';
    END IF;

    IF LENGTH(TRIM(p_review_text)) > 500 THEN
        RAISE EXCEPTION 'Review text cannot be longer than 500 characters.';
    END IF;

    -- must have bought it in a completed order
    IF p_product_id NOT IN (
        SELECT soi.product_id
        FROM sale_order so
        JOIN sale_order_item soi ON soi.sale_order_id = so.id
        WHERE so.member_id = p_member_id
          AND so.status = 'COMPLETED'
    ) THEN
        RAISE EXCEPTION 'You can only review products from your completed orders.';
    END IF;

    -- one review per product
    SELECT id INTO v_review_id
    FROM review
    WHERE member_id = p_member_id AND product_id = p_product_id;
    IF FOUND THEN
        RAISE EXCEPTION 'You have already reviewed this product. Update your existing review instead.';
    END IF;

    INSERT INTO review (member_id, product_id, rating, review_text)
    VALUES (p_member_id, p_product_id, p_rating, TRIM(p_review_text));
END;
$$ LANGUAGE plpgsql;


-- ============================================
-- update_review
-- CALL update_review(1, 2, 4, 'Still good after a month');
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
    SELECT member_id INTO v_owner_id FROM review WHERE id = p_review_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review not found.';
    END IF;

    -- only the owner can update
    IF p_member_id IS NULL OR v_owner_id <> p_member_id THEN
        RAISE EXCEPTION 'You can only update your own reviews.';
    END IF;

    IF p_rating IS NULL OR p_rating NOT BETWEEN 1 AND 5 THEN
        RAISE EXCEPTION 'Rating must be between 1 and 5.';
    END IF;

    IF p_review_text IS NULL OR TRIM(E' \n\r\t' FROM p_review_text) = '' THEN
        RAISE EXCEPTION 'Review text cannot be empty.';
    END IF;

    IF LENGTH(TRIM(p_review_text)) > 500 THEN
        RAISE EXCEPTION 'Review text cannot be longer than 500 characters.';
    END IF;

    UPDATE review
    SET rating = p_rating,
        review_text = TRIM(p_review_text),
        updated_at = NOW()
    WHERE id = p_review_id;
END;
$$ LANGUAGE plpgsql;


-- ============================================
-- delete_review
-- CALL delete_review(4, 2);
-- ============================================
CREATE OR REPLACE PROCEDURE delete_review(
    p_review_id INT,
    p_member_id INT
)
AS $$
DECLARE
    v_owner_id INT;
BEGIN
    SELECT member_id INTO v_owner_id FROM review WHERE id = p_review_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review not found.';
    END IF;

    -- only the owner can delete
    IF p_member_id IS NULL OR v_owner_id <> p_member_id THEN
        RAISE EXCEPTION 'You can only delete your own reviews.';
    END IF;

    -- comments are deleted by CASCADE
    DELETE FROM review WHERE id = p_review_id;
END;
$$ LANGUAGE plpgsql;


-- ============================================
-- get_reviews
-- SELECT * FROM get_reviews(2);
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
