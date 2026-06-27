CREATE OR REPLACE FUNCTION calculate_order_total(p_order_id INT)
RETURNS NUMERIC(10,2)
LANGUAGE plpgsql
AS $$
DECLARE
    v_total NUMERIC(10,2);
BEGIN
    SELECT COALESCE(SUM(quantity * price), 0)
    INTO v_total
    FROM order_items
    WHERE order_id = p_order_id;
    RETURN v_total;
END;
$$;








CREATE OR REPLACE PROCEDURE create_order(p_customer_id INT)
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT EXISTS
        (SELECT 1
        FROM customers
        WHERE customer_id = p_customer_id) THEN
        RAISE NOTICE 'Customer doesnt exist';
        RETURN;
    END IF;
    INSERT INTO orders (customer_id, order_date, total_amount)
    VALUES (p_customer_id, CURRENT_TIMESTAMP, 0);
END;
$$;










CREATE OR REPLACE PROCEDURE add_product_to_order(
    p_order_id INT,
    p_product_id INT,
    p_quantity INT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_price NUMERIC(10,2);
    v_stock INT;
BEGIN
    IF p_quantity <= 0 THEN
        RAISE NOTICE 'Quantity must be greater than 0';
        RETURN;
    END IF;

    SELECT price, stock_quantity
    INTO v_price, v_stock
    FROM products
    WHERE product_id = p_product_id;

    IF NOT FOUND THEN
        RAISE NOTICE 'Product not found';
        RETURN;
    END IF;

    IF v_stock < p_quantity THEN
        RAISE NOTICE 'Not enough stock';
        RETURN;
    END IF;

    INSERT INTO order_items (order_id, product_id, quantity, price)
    VALUES (p_order_id, p_product_id, p_quantity, v_price);

    UPDATE products
    SET stock_quantity = stock_quantity - p_quantity
    WHERE product_id = p_product_id;
END;
$$;






CREATE OR REPLACE FUNCTION update_order_total()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'INSERT' OR TG_OP = 'UPDATE' THEN
        UPDATE orders
        SET total_amount = calculate_order_total(NEW.order_id)
        WHERE order_id = NEW.order_id;
    ELSIF TG_OP = 'DELETE' THEN
        UPDATE orders
        SET total_amount = calculate_order_total(OLD.order_id)
        WHERE order_id = OLD.order_id;
    END IF;

    RETURN NULL;
END;
$$;




CREATE OR REPLACE FUNCTION log_order_creation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO order_log (
        order_id,
        customer_id,
        action,
        log_date
    )
    VALUES (
        NEW.order_id,
        NEW.customer_id,
        'CREATE_ORDER',
        CURRENT_TIMESTAMP
    );

    RETURN NEW;
END;
$$;



CREATE OR REPLACE TRIGGER trg_update_order_total
AFTER INSERT OR UPDATE OR DELETE
ON order_items
FOR EACH ROW
EXECUTE FUNCTION update_order_total();




CREATE OR REPLACE TRIGGER trg_order_log
AFTER INSERT
ON orders
FOR EACH ROW
EXECUTE FUNCTION log_order_creation();




SELECT * FROM customers;

INSERT INTO products (product_name, price, stock_quantity)
VALUES
('Ноутбук', 30000, 5),
('Мишка', 800, 20),
('Клавіатура', 1500, 10);

SELECT * FROM products;

CALL create_order(1);
SELECT * FROM orders;

CALL add_product_to_order(1, 1, 1);
CALL add_product_to_order(1, 2, 2);

SELECT * FROM order_items;
SELECT * FROM orders;
SELECT * FROM products;
SELECT * FROM order_log;


