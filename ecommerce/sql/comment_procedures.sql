-- ============================================
-- create_comment
-- pass NULL as p_parent_comment_id for a top-level comment
-- CALL create_comment(4, 2, NULL, 'Does it fit in a car cup holder?');
-- ============================================
CREATE OR REPLACE PROCEDURE create_comment(
    p_member_id INT,
    p_review_id INT,
    p_parent_comment_id INT,
    p_comment_text VARCHAR
)
AS $$
DECLARE
    v_member_id INT;
    v_review_author_id INT;
    v_parent_review_id INT;
    v_parent_is_deleted BOOLEAN;
BEGIN
    SELECT id INTO v_member_id FROM member WHERE id = p_member_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Member does not exist.';
    END IF;

    SELECT member_id INTO v_review_author_id FROM review WHERE id = p_review_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review not found.';
    END IF;

    IF p_comment_text IS NULL OR TRIM(E' \n\r\t' FROM p_comment_text) = '' THEN
        RAISE EXCEPTION 'Comment cannot be empty.';
    END IF;

    IF LENGTH(TRIM(p_comment_text)) > 300 THEN
        RAISE EXCEPTION 'Comment cannot be longer than 300 characters.';
    END IF;

    IF p_parent_comment_id IS NULL THEN
        -- review owner can only reply, not comment on own review
        IF v_review_author_id = p_member_id THEN
            RAISE EXCEPTION 'You cannot add a top-level comment to your own review. You can reply to other members'' comments instead.';
        END IF;
    ELSE
        -- check the parent comment
        SELECT review_id, is_deleted INTO v_parent_review_id, v_parent_is_deleted
        FROM comment
        WHERE id = p_parent_comment_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'The comment you are replying to does not exist.';
        END IF;

        IF v_parent_review_id <> p_review_id THEN
            RAISE EXCEPTION 'The comment you are replying to does not belong to this review.';
        END IF;

        IF v_parent_is_deleted THEN
            RAISE EXCEPTION 'You cannot reply to a deleted comment.';
        END IF;
    END IF;

    INSERT INTO comment (review_id, member_id, parent_comment_id, comment_text)
    VALUES (p_review_id, p_member_id, p_parent_comment_id, TRIM(p_comment_text));
END;
$$ LANGUAGE plpgsql;


-- ============================================
-- get_comments
-- deleted comments are returned with NULL text
-- SELECT * FROM get_comments(1);
-- ============================================
CREATE OR REPLACE FUNCTION get_comments(p_review_id INT)
RETURNS TABLE (
    comment_id INT,
    parent_comment_id INT,
    member_id INT,
    username VARCHAR,
    comment_text VARCHAR,
    is_deleted BOOLEAN,
    created_at TIMESTAMP
)
AS $$
DECLARE
    v_review_id INT;
BEGIN
    SELECT id INTO v_review_id FROM review WHERE id = p_review_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review not found.';
    END IF;

    RETURN QUERY
    SELECT c.id,
           c.parent_comment_id,
           c.member_id,
           m.username,
           CASE WHEN c.is_deleted THEN NULL ELSE c.comment_text END,
           c.is_deleted,
           c.created_at
    FROM comment c
    JOIN member m ON m.id = c.member_id
    WHERE c.review_id = p_review_id
    ORDER BY c.created_at, c.id;
END;
$$ LANGUAGE plpgsql;


-- ============================================
-- delete_comment
-- soft delete if it has replies, otherwise delete the row
-- CALL delete_comment(4, 4);
-- ============================================
CREATE OR REPLACE PROCEDURE delete_comment(
    p_comment_id INT,
    p_member_id INT
)
AS $$
DECLARE
    v_owner_id INT;
    v_is_deleted BOOLEAN;
    v_parent_id INT;
    v_next_parent_id INT;
    v_reply_count INT;
BEGIN
    SELECT member_id, is_deleted, parent_comment_id
    INTO v_owner_id, v_is_deleted, v_parent_id
    FROM comment
    WHERE id = p_comment_id;
    IF NOT FOUND OR v_is_deleted THEN
        RAISE EXCEPTION 'Comment not found.';
    END IF;

    -- only the owner can delete
    IF p_member_id IS NULL OR v_owner_id <> p_member_id THEN
        RAISE EXCEPTION 'You can only delete your own comments.';
    END IF;

    SELECT COUNT(*) INTO v_reply_count FROM comment WHERE parent_comment_id = p_comment_id;
    IF v_reply_count > 0 THEN
        UPDATE comment SET is_deleted = TRUE WHERE id = p_comment_id;
    ELSE
        DELETE FROM comment WHERE id = p_comment_id;

        -- also remove deleted parents that have no replies left
        LOOP
            EXIT WHEN v_parent_id IS NULL;

            SELECT is_deleted, parent_comment_id
            INTO v_is_deleted, v_next_parent_id
            FROM comment
            WHERE id = v_parent_id;

            EXIT WHEN NOT v_is_deleted;

            SELECT COUNT(*) INTO v_reply_count FROM comment WHERE parent_comment_id = v_parent_id;
            EXIT WHEN v_reply_count > 0;

            DELETE FROM comment WHERE id = v_parent_id;
            v_parent_id := v_next_parent_id;
        END LOOP;
    END IF;
END;
$$ LANGUAGE plpgsql;
