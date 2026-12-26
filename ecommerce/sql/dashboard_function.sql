-- ============================================
-- get_age_group
-- SELECT get_age_group('1995-06-20');
-- ============================================
CREATE OR REPLACE FUNCTION get_age_group(p_dob DATE)
RETURNS VARCHAR
AS $$
DECLARE
    v_age INT;
    v_age_group VARCHAR;
BEGIN
    v_age := EXTRACT(YEAR FROM CURRENT_DATE) - EXTRACT(YEAR FROM p_dob);

    -- minus 1 if birthday has not passed this year
    IF EXTRACT(MONTH FROM p_dob) > EXTRACT(MONTH FROM CURRENT_DATE) THEN
        v_age := v_age - 1;
    ELSIF EXTRACT(MONTH FROM p_dob) = EXTRACT(MONTH FROM CURRENT_DATE)
        AND EXTRACT(DAY FROM p_dob) > EXTRACT(DAY FROM CURRENT_DATE) THEN
        v_age := v_age - 1;
    END IF;

    v_age_group := CASE
        WHEN v_age < 25 THEN 'Under 25'
        WHEN v_age < 35 THEN '25-34'
        WHEN v_age < 45 THEN '35-44'
        ELSE '45 and above'
    END;
    RETURN v_age_group;
END;
$$ LANGUAGE plpgsql;


-- ============================================
-- get_sale_order_items
-- one row per order item
-- NULL for a filter means no filter
-- p_sort_by: order_date, total_amount, customer_name, status
-- SELECT * FROM get_sale_order_items(NULL, NULL, NULL, NULL, NULL, NULL, 'order_date');
-- ============================================
CREATE OR REPLACE FUNCTION get_sale_order_items(
    p_start_date DATE,
    p_end_date DATE,
    p_gender CHAR,
    p_product_type VARCHAR,
    p_status VARCHAR,
    p_age_group VARCHAR,
    p_sort_by VARCHAR
)
RETURNS TABLE (
    order_id INT,
    order_datetime TIMESTAMP,
    customer_name VARCHAR,
    gender CHAR,
    age_group VARCHAR,
    product_name VARCHAR,
    category VARCHAR,
    quantity NUMERIC,
    unit_price NUMERIC,
    status VARCHAR,
    total_amount NUMERIC
)
AS $$
BEGIN
    IF p_start_date > p_end_date THEN
        RAISE EXCEPTION 'Start date cannot be after end date.';
    END IF;

    IF p_sort_by IS NULL OR p_sort_by NOT IN ('order_date', 'total_amount', 'customer_name', 'status') THEN
        RAISE EXCEPTION 'Invalid sort option.';
    END IF;

    RETURN QUERY
    SELECT so.id, so.order_datetime, m.username, m.gender, get_age_group(m.dob),
           p.name, p.product_type, soi.quantity, p.unit_price, so.status,
           soi.quantity * p.unit_price
    FROM member m
    JOIN sale_order so ON so.member_id = m.id
    JOIN sale_order_item soi ON soi.sale_order_id = so.id
    JOIN product p ON p.id = soi.product_id
    WHERE (p_start_date IS NULL OR so.order_datetime >= p_start_date)
      AND (p_end_date IS NULL OR so.order_datetime < p_end_date + 1)
      AND (p_gender IS NULL OR m.gender = p_gender)
      AND (p_product_type IS NULL OR p.product_type = p_product_type)
      AND (p_status IS NULL OR so.status = p_status)
      AND (p_age_group IS NULL OR get_age_group(m.dob) = p_age_group)
    ORDER BY
        CASE WHEN p_sort_by = 'total_amount' THEN soi.quantity * p.unit_price END DESC,
        CASE WHEN p_sort_by = 'customer_name' THEN m.username END,
        CASE WHEN p_sort_by = 'status' THEN so.status END,
        so.order_datetime DESC, soi.id;
END;
$$ LANGUAGE plpgsql;


-- ============================================
-- get_sale_order_summary
-- one row per group
-- NULL for a filter means no filter
-- p_group_by: product, member, age_group, overall
-- p_sort_by: order_date, total_amount, customer_name, status
-- SELECT * FROM get_sale_order_summary(NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'product', 'total_amount');
-- ============================================
-- drop first because the returned columns changed
DROP FUNCTION IF EXISTS get_sale_order_summary;

CREATE OR REPLACE FUNCTION get_sale_order_summary(
    p_start_date DATE,
    p_end_date DATE,
    p_gender CHAR,
    p_product_type VARCHAR,
    p_status VARCHAR,
    p_age_group VARCHAR,
    p_min_spent NUMERIC,
    p_group_by VARCHAR,
    p_sort_by VARCHAR
)
RETURNS TABLE (
    group_label VARCHAR,
    order_count BIGINT,
    customer_count BIGINT,
    total_quantity NUMERIC,
    total_amount NUMERIC,
    avg_order_value NUMERIC
)
AS $$
BEGIN
    IF p_start_date > p_end_date THEN
        RAISE EXCEPTION 'Start date cannot be after end date.';
    END IF;

    IF p_min_spent < 0 THEN
        RAISE EXCEPTION 'Minimum spending cannot be negative.';
    END IF;

    IF p_group_by IS NULL OR p_group_by NOT IN ('product', 'member', 'age_group', 'overall') THEN
        RAISE EXCEPTION 'Invalid group by option.';
    END IF;

    IF p_sort_by IS NULL OR p_sort_by NOT IN ('order_date', 'total_amount', 'customer_name', 'status') THEN
        RAISE EXCEPTION 'Invalid sort option.';
    END IF;

    RETURN QUERY
    SELECT sales.label,
           COUNT(DISTINCT sales.order_id),
           COUNT(DISTINCT sales.member_id),
           SUM(sales.quantity),
           SUM(sales.amount),
           CASE WHEN COUNT(DISTINCT sales.paid_order_id) = 0 THEN 0
                ELSE ROUND(SUM(sales.amount) / COUNT(DISTINCT sales.paid_order_id), 2)
           END
    FROM (
        -- cancelled orders bring in no money, so they count as 0
        SELECT so.id AS order_id,
               so.member_id,
               so.order_datetime,
               CASE p_group_by
                   WHEN 'product' THEN p.name
                   WHEN 'member' THEN m.username
                   WHEN 'age_group' THEN get_age_group(m.dob)
                   ELSE 'All orders'
               END AS label,
               CASE WHEN so.status <> 'CANCELLED' THEN so.id END AS paid_order_id,
               CASE WHEN so.status <> 'CANCELLED' THEN soi.quantity ELSE 0 END AS quantity,
               CASE WHEN so.status <> 'CANCELLED' THEN soi.quantity * p.unit_price ELSE 0 END AS amount
        FROM member m
        JOIN sale_order so ON so.member_id = m.id
        JOIN sale_order_item soi ON soi.sale_order_id = so.id
        JOIN product p ON p.id = soi.product_id
        WHERE (p_start_date IS NULL OR so.order_datetime >= p_start_date)
          AND (p_end_date IS NULL OR so.order_datetime < p_end_date + 1)
          AND (p_gender IS NULL OR m.gender = p_gender)
          AND (p_product_type IS NULL OR p.product_type = p_product_type)
          AND (p_status IS NULL OR so.status = p_status)
          AND (p_age_group IS NULL OR get_age_group(m.dob) = p_age_group)
    ) AS sales
    GROUP BY sales.label
    HAVING p_min_spent IS NULL OR p_group_by = 'overall' OR SUM(sales.amount) >= p_min_spent
    ORDER BY
        CASE WHEN p_sort_by = 'order_date' THEN MAX(sales.order_datetime) END DESC,
        CASE WHEN p_sort_by = 'total_amount' THEN SUM(sales.amount) END DESC,
        sales.label;
END;
$$ LANGUAGE plpgsql;
