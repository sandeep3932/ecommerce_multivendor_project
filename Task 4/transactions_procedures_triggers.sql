-- TASK 4: TRANSACTIONS, STORED PROCEDURES & TRIGGERS

-- Q1. place_order() procedure

CREATE OR REPLACE PROCEDURE place_order(
    p_customer_id INT,
    p_payment_method VARCHAR
)
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO orders(customer_id, order_status, created_at)
    VALUES (p_customer_id, 'pending', CURRENT_TIMESTAMP);

    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
$$;

-- Q2. Use SELECT ... FOR UPDATE

SELECT *
FROM inventory
WHERE inventory_id = 1
FOR UPDATE;

-- Q3. cancel_order() procedure

CREATE OR REPLACE PROCEDURE cancel_order(
    p_order_id INT
)
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE orders
    SET order_status = 'cancelled'
    WHERE order_id = p_order_id;
END;
$$;

-- Q4. refund_payment() procedure

CREATE OR REPLACE PROCEDURE refund_payment(
    p_payment_id INT,
    p_refund_amount NUMERIC
)
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO refunds(
        payment_id,
        refund_amount,
        processed_at
    )
    VALUES(
        p_payment_id,
        p_refund_amount,
        CURRENT_TIMESTAMP
    );

    UPDATE payments
    SET payment_status = 'refunded'
    WHERE payment_id = p_payment_id;
END;
$$;

-- Q5. update_inventory() procedure

CREATE OR REPLACE PROCEDURE update_inventory(
    p_inventory_id INT,
    p_quantity_change INT
)
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE inventory
    SET quantity_available =
        quantity_available + p_quantity_change
    WHERE inventory_id = p_inventory_id;

    INSERT INTO stock_movements(
        inventory_id,
        movement_type,
        quantity,
        movement_date
    )
    VALUES(
        p_inventory_id,
        'adjustment',
        p_quantity_change,
        CURRENT_TIMESTAMP
    );
END;
$$;

-- Q6. apply_coupon() procedure

CREATE OR REPLACE PROCEDURE apply_coupon(
    p_coupon_id INT
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM coupons
        WHERE coupon_id = p_coupon_id
        AND expiry_date > CURRENT_DATE
    ) THEN
        RAISE NOTICE 'Coupon Applied';
    ELSE
        RAISE EXCEPTION 'Coupon Expired';
    END IF;
END;
$$;

-- Q7. mark_order_delivered() procedure

CREATE OR REPLACE PROCEDURE mark_order_delivered(
    p_order_id INT
)
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE orders
    SET
        order_status = 'delivered',
        delivered_at = CURRENT_TIMESTAMP
    WHERE order_id = p_order_id;
END;
$$;

-- Q8. Trigger to deduct inventory after order item insert

CREATE OR REPLACE FUNCTION deduct_inventory()
RETURNS TRIGGER
AS $$
BEGIN
    UPDATE inventory
    SET quantity_available =
        quantity_available - NEW.quantity
    WHERE product_id = NEW.product_id;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_deduct_inventory
AFTER INSERT ON order_items
FOR EACH ROW
EXECUTE FUNCTION deduct_inventory();

-- Q9. Trigger to restore inventory after return

CREATE OR REPLACE FUNCTION restore_inventory()
RETURNS TRIGGER
AS $$
BEGIN
    UPDATE inventory
    SET quantity_available =
        quantity_available + 1
    WHERE product_id = NEW.product_id;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_restore_inventory
AFTER INSERT ON returns
FOR EACH ROW
EXECUTE FUNCTION restore_inventory();

-- Q10. Restore inventory when order cancelled

CREATE OR REPLACE FUNCTION restore_cancelled_order_inventory()
RETURNS TRIGGER
AS $$
BEGIN
    IF NEW.order_status = 'cancelled' THEN

        UPDATE inventory i
        SET quantity_available =
            quantity_available + oi.quantity
        FROM order_items oi
        WHERE oi.order_id = NEW.order_id
        AND oi.product_id = i.product_id;

    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_order_cancelled
AFTER UPDATE ON orders
FOR EACH ROW
EXECUTE FUNCTION restore_cancelled_order_inventory();

-- Q11. Recalculate average rating

CREATE OR REPLACE FUNCTION update_average_rating()
RETURNS TRIGGER
AS $$
BEGIN
    UPDATE products
    SET average_rating =
    (
        SELECT AVG(rating)
        FROM reviews
        WHERE product_id = NEW.product_id
    )
    WHERE product_id = NEW.product_id;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_update_rating
AFTER INSERT ON reviews
FOR EACH ROW
EXECUTE FUNCTION update_average_rating();

-- Q12. Create invoice after successful payment

CREATE OR REPLACE FUNCTION generate_invoice()
RETURNS TRIGGER
AS $$
BEGIN
    IF NEW.payment_status = 'success' THEN

        INSERT INTO invoices(
            order_id,
            generated_at
        )
        VALUES(
            NEW.order_id,
            CURRENT_TIMESTAMP
        );

    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_generate_invoice
AFTER INSERT ON payments
FOR EACH ROW
EXECUTE FUNCTION generate_invoice();

-- Q13. Low stock alert trigger

CREATE OR REPLACE FUNCTION low_stock_alert()
RETURNS TRIGGER
AS $$
BEGIN
    IF NEW.quantity_available < 10 THEN

        INSERT INTO inventory_alerts(
            inventory_id,
            alert_time
        )
        VALUES(
            NEW.inventory_id,
            CURRENT_TIMESTAMP
        );

    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_low_stock
AFTER UPDATE ON inventory
FOR EACH ROW
EXECUTE FUNCTION low_stock_alert();

-- Q14. Demonstrate rollback scenario

BEGIN;

INSERT INTO orders(
    customer_id,
    order_status
)
VALUES(
    1,
    'pending'
);

ROLLBACK;

-- Q15. process_return() procedure

CREATE OR REPLACE PROCEDURE process_return(
    p_order_id INT,
    p_payment_id INT,
    p_refund_amount NUMERIC
)
LANGUAGE plpgsql
AS $$
BEGIN

    INSERT INTO returns(
        order_id,
        return_date
    )
    VALUES(
        p_order_id,
        CURRENT_TIMESTAMP
    );

    CALL refund_payment(
        p_payment_id,
        p_refund_amount
    );

END;
$$;