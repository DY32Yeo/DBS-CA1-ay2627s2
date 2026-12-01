-- ============================================
-- CA1: COMMENT PROCEDURES AND FUNCTIONS
-- Run after review_comment_tables.sql
--
-- Procedures (CALL) change data:  create_comment, delete_comment
-- Functions (SELECT) return data:  get_comments
--
-- A comment belongs to one review. parent_comment_id is NULL for a
-- top-level comment, or the id of the comment being replied to.
-- ============================================


-- ============================================
-- create_comment
-- Top-level comment: pass NULL as p_parent_comment_id.
--   The review's author cannot post a top-level comment on their own review.
-- Reply: pass the id of the comment being replied to.
--   Anyone, including the review's author, can reply.
-- Examples:
--   CALL create_comment(4, 2, NULL, 'Does it fit in a car cup holder?');
--   CALL create_comment(2, 1, 4, 'Yes, I put it in the dishwasher every day.');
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
    -- 1. The member must exist
    SELECT id INTO v_member_id FROM member WHERE id = p_member_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Member does not exist.';
    END IF;

    -- 2. The review must exist (and we find out who wrote it)
    SELECT member_id INTO v_review_author_id FROM review WHERE id = p_review_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review not found.';
    END IF;

    -- 3. Comment text cannot be empty or only spaces
    IF p_comment_text IS NULL OR TRIM(p_comment_text) = '' THEN
        RAISE EXCEPTION 'Comment cannot be empty.';
    END IF;

    -- 4. Comment text cannot be longer than the column allows
    IF LENGTH(TRIM(p_comment_text)) > 300 THEN
        RAISE EXCEPTION 'Comment cannot be longer than 300 characters.';
    END IF;

    IF p_parent_comment_id IS NULL THEN
        -- 5a. Top-level comment: the review's author may not post one
        IF v_review_author_id = p_member_id THEN
            RAISE EXCEPTION 'You cannot add a top-level comment to your own review. You can reply to other members'' comments instead.';
        END IF;
    ELSE
        -- 5b. Reply: the comment being replied to must exist ...
        SELECT review_id, is_deleted INTO v_parent_review_id, v_parent_is_deleted
        FROM comment
        WHERE id = p_parent_comment_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'The comment you are replying to does not exist.';
        END IF;

        -- ... be on the same review ...
        IF v_parent_review_id <> p_review_id THEN
            RAISE EXCEPTION 'The comment you are replying to does not belong to this review.';
        END IF;

        -- ... and not be deleted
        IF v_parent_is_deleted THEN
            RAISE EXCEPTION 'You cannot reply to a deleted comment.';
        END IF;
    END IF;

    -- All checks passed: save the comment
    INSERT INTO comment (review_id, member_id, parent_comment_id, comment_text)
    VALUES (p_review_id, p_member_id, p_parent_comment_id, TRIM(p_comment_text));
END;
$$ LANGUAGE plpgsql;


-- ============================================
-- get_comments
-- All comments on one review, oldest first, with the writer's username.
-- A deleted comment is returned with NULL text so the page can show
-- "This comment was deleted" and keep its replies under it.
-- The page builds the nested tree from parent_comment_id.
-- Example: SELECT * FROM get_comments(1);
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
    -- The review must exist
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
-- A member deletes their OWN comment.
-- * Comment has replies  -> soft delete (is_deleted = TRUE) so the
--                           replies keep their place in the conversation.
-- * Comment has no replies -> hard delete (row removed).
-- After a hard delete, any soft-deleted comments above it that now have
-- no replies left are removed too, so no empty "This comment was deleted"
-- placeholders are left behind.
-- Example: CALL delete_comment(4, 4);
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
BEGIN
    -- 1. The comment must exist and not already be deleted
    SELECT member_id, is_deleted, parent_comment_id
    INTO v_owner_id, v_is_deleted, v_parent_id
    FROM comment
    WHERE id = p_comment_id;
    IF NOT FOUND OR v_is_deleted THEN
        RAISE EXCEPTION 'Comment not found.';
    END IF;

    -- 2. Only the writer can delete it
    IF v_owner_id <> p_member_id THEN
        RAISE EXCEPTION 'You can only delete your own comments.';
    END IF;

    -- 3. Soft delete if it has replies, otherwise hard delete
    IF EXISTS (SELECT id FROM comment WHERE parent_comment_id = p_comment_id) THEN
        UPDATE comment SET is_deleted = TRUE WHERE id = p_comment_id;
    ELSE
        DELETE FROM comment WHERE id = p_comment_id;

        -- 4. Walk up the reply chain and remove soft-deleted parents
        --    that no longer have any replies
        LOOP
            EXIT WHEN v_parent_id IS NULL;

            SELECT is_deleted, parent_comment_id
            INTO v_is_deleted, v_next_parent_id
            FROM comment
            WHERE id = v_parent_id;

            EXIT WHEN NOT v_is_deleted;
            EXIT WHEN EXISTS (SELECT id FROM comment WHERE parent_comment_id = v_parent_id);

            DELETE FROM comment WHERE id = v_parent_id;
            v_parent_id := v_next_parent_id;
        END LOOP;
    END IF;
END;
$$ LANGUAGE plpgsql;
