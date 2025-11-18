-- Customers table
CREATE TABLE customers (
    customer_id SERIAL PRIMARY KEY,
    email VARCHAR(255) UNIQUE NOT NULL,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    registration_date DATE DEFAULT CURRENT_DATE,
    loyalty_points INTEGER DEFAULT 0,
    status VARCHAR(20) DEFAULT 'active'
        CHECK (status IN ('active','inactive','suspended'))
);

-- Products table
CREATE TABLE products (
    product_id SERIAL PRIMARY KEY,
    product_name VARCHAR(255) NOT NULL,
    category VARCHAR(100) NOT NULL,
    price DECIMAL(10,2) NOT NULL CHECK (price > 0),
    stock_quantity INTEGER NOT NULL DEFAULT 0,
    supplier_id INTEGER,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Orders table
CREATE TABLE orders (
    order_id SERIAL PRIMARY KEY,
    customer_id INTEGER NOT NULL REFERENCES customers(customer_id) ON DELETE CASCADE,
    order_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    total_amount DECIMAL(10,2) NOT NULL CHECK (total_amount >= 0),
    status VARCHAR(20) DEFAULT 'pending'
        CHECK (status IN ('pending','confirmed','shipped','delivered','cancelled')),
    shipping_address TEXT NOT NULL
);

-- Order items table (junction table)
CREATE TABLE order_items (
    order_item_id SERIAL PRIMARY KEY,
    order_id INTEGER NOT NULL REFERENCES orders(order_id) ON DELETE CASCADE,
    product_id INTEGER NOT NULL REFERENCES products(product_id),
    quantity INTEGER NOT NULL CHECK (quantity > 0),
    unit_price DECIMAL(10,2) NOT NULL CHECK (unit_price > 0),
    subtotal DECIMAL(10,2) GENERATED ALWAYS AS (quantity * unit_price) STORED
);


-- Insert customers
INSERT INTO customers (email, first_name, last_name, registration_date, loyalty_points)
VALUES
('john.doe@email.com', 'John', 'Doe', '2023-02-15', 1500),
('sarah.smith@email.com', 'Sarah', 'Smith', '2023-02-20', 800),
('mike.wilson@email.com', 'Mike', 'Wilson', '2023-03-10', 2500),
('emma.johnson@email.com', 'Emma', 'Johnson', '2023-04-05', 300),
('david.brown@email.com', 'David', 'Brown', '2023-05-12', 1200);


-- Insert products
INSERT INTO products (product_name, category, price, stock_quantity)
VALUES
('iPhone 15 Pro', 'Electronics', 1299.99, 50),
('MacBook Air M2', 'Electronics', 1199.99, 30),
('Samsung Galaxy S24', 'Electronics', 899.99, 75),
('Nike Air Max', 'Fashion', 129.99, 100),
('Adidas Ultraboost', 'Fashion', 159.99, 80),
('Sony WH-1000XM5', 'Electronics', 349.99, 40),
('Levi''s Jeans', 'Fashion', 79.99, 150),
('Apple Watch Series 9', 'Electronics', 399.99, 60);


-- Insert orders
INSERT INTO orders (customer_id, total_amount, status, shipping_address)
VALUES
(1, 2499.98, 'delivered', '123 Main St, New York, NY'),
(2, 899.99, 'shipped', '456 Oak Ave, Los Angeles, CA'),
(3, 519.97, 'pending', '789 Pine Rd, Chicago, IL'),
(1, 349.99, 'confirmed', '123 Main St, New York'),
(4, 129.99, 'cancelled', '321 Elm St, Miami, FL');


-- Insert order items
INSERT INTO order_items (order_id, product_id, quantity, unit_price)
VALUES
(1, 1, 1, 1299.99),
(1, 2, 1, 1199.99),
(2, 3, 1, 899.99),
(3, 4, 2, 129.99),
(3, 7, 1, 79.99),
(4, 6, 1, 349.99),
(5, 4, 1, 129.99);


SELECT 
    c.customer_id,
    c.email,
    SUM(o.total_amount) AS total_spent
FROM customers c
JOIN orders o 
    ON c.customer_id = o.customer_id
WHERE o.status <> 'cancelled'
GROUP BY c.customer_id, c.email
ORDER BY total_spent DESC
LIMIT 3;


SELECT 
    to_char(date_trunc('month', order_date), 'YYYY-MM') AS month,
    SUM(total_amount) AS revenue
FROM orders
WHERE EXTRACT(YEAR FROM order_date) = EXTRACT(YEAR FROM CURRENT_DATE)
  AND status <> 'cancelled'
GROUP BY date_trunc('month', order_date)
ORDER BY month;


SELECT p.product_id, p.product_name
FROM products p
LEFT JOIN order_items oi ON p.product_id = oi.product_id
WHERE oi.product_id IS NULL;

SELECT p.category, 
       AVG(p.price) AS avg_price, 
       COALESCE(SUM(oi.quantity), 0) AS units_sold
FROM products p
LEFT JOIN order_items oi ON p.product_id = oi.product_id
LEFT JOIN orders o ON oi.order_id = o.order_id
                  AND (o.status IS NULL OR o.status <> 'cancelled')
GROUP BY p.category
ORDER BY p.category;

SELECT customer_id, 
       email, 
       loyalty_points,
       CASE 
           WHEN loyalty_points > 2000 THEN 'VIP'
           WHEN loyalty_points BETWEEN 500 AND 2000 THEN 'Regular'
           ELSE 'NEW'
       END AS segment
FROM customers;

SELECT c.customer_id, 
       c.email, 
       COUNT(o.order_id) AS order_count, 
       SUM(o.total_amount) AS total_spent
FROM customers c
JOIN orders o ON c.customer_id = o.customer_id
WHERE o.status <> 'cancelled'
GROUP BY c.customer_id, c.email
ORDER BY order_count DESC, total_spent DESC;

WITH sold AS (
    SELECT oi.product_id, SUM(oi.quantity) AS total_sold
    FROM order_items oi
    JOIN orders o ON oi.order_id = o.order_id
    WHERE o.status <> 'cancelled'
    GROUP BY oi.product_id
)
UPDATE products p
SET stock_quantity = GREATEST(p.stock_quantity - COALESCE(s.total_sold, 0), 0)
FROM sold s
WHERE p.product_id = s.product_id;

CREATE OR REPLACE VIEW vw_order_details AS
SELECT o.order_id,
       o.order_date,
       o.total_amount AS order_total,
       o.customer_id,
       c.first_name,
       c.last_name,
       c.email,
       oi.order_item_id,
       oi.product_id,
       p.product_name,
       p.category,
       oi.quantity,
       oi.unit_price,
       oi.subtotal
FROM orders o
JOIN customers c ON o.customer_id = c.customer_id
JOIN order_items oi ON o.order_id = oi.order_id
JOIN products p ON oi.product_id = p.product_id;

create index idx_customers_email on customers(email);
create index idx_orders_customer_id on orders(customer_id);
create index idx_orders_order_date on orders(order_date);
create index idx_orders_status on orders(status);
create index idx_order_items_product_id on order_items(product_id);
create index idx_order_items_order_id on order_items(order_id);
create index idx_products_category on products(category);
create index idx_orders_not_cancelled_date on orders(order_date)
where status <>'cancelled';


WITH product_sales AS (
    SELECT 
        p.product_id, 
        p.product_name, 
        p.category, 
        COALESCE(SUM(oi.quantity * oi.unit_price), 0) AS revenue, 
        COALESCE(SUM(oi.quantity), 0) AS units_sold
    FROM products p
    LEFT JOIN order_items oi ON p.product_id = oi.product_id
    LEFT JOIN orders o ON oi.order_id = o.order_id
    WHERE o.status IS NULL OR o.status <> 'cancelled'
    GROUP BY p.product_id, p.product_name, p.category
)
SELECT 
    product_id, 
    product_name, 
    category, 
    revenue, 
    units_sold,
    RANK() OVER (PARTITION BY category ORDER BY revenue DESC) AS category_rank
FROM product_sales
ORDER BY category, category_rank;

-- Create function to check stock availability
CREATE OR REPLACE FUNCTION erg_check_stock_availability()
RETURNS TRIGGER AS $$
DECLARE
    available INTEGER;
BEGIN
    -- Get the available stock for the product
    SELECT stock_quantity INTO available
    FROM products
    WHERE product_id = NEW.product_id
    FOR UPDATE;

    -- If the product does not exist, raise an exception
    IF available IS NULL THEN
        RAISE EXCEPTION 'Product with product_id % does not exist.', NEW.product_id;
    END IF;

    -- If there's insufficient stock, raise an exception
    IF available < NEW.quantity THEN
        RAISE EXCEPTION 'Insufficient stock for product_id %: requested % but only % available.',
            NEW.product_id, NEW.quantity, available;
    END IF;

    -- Proceed with the insert or update
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Create trigger to invoke the function before insert or update on order_items
CREATE TRIGGER order_items_check_stock
BEFORE INSERT OR UPDATE ON order_items
FOR EACH ROW
EXECUTE FUNCTION erg_check_stock_availability();


CREATE OR REPLACE FUNCTION erg_update_loyalty_on_delivery()
RETURNS TRIGGER AS $$
DECLARE
    points_to_add INTEGER;
BEGIN
    IF NEW.status = 'delivered'
       AND TG_OP = 'UPDATE'
       AND OLD.status IS DISTINCT FROM 'delivered' THEN
       
        points_to_add := FLOOR(NEW.total_amount * 0.10);  -- Assuming 10% of total_amount as points
        
        UPDATE customers
        SET loyalty_points = loyalty_points + COALESCE(points_to_add, 0)
        WHERE customer_id = NEW.customer_id;
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;


SELECT 
    order_date,
    order_id,
    total_amount,
    SUM(total_amount) OVER (ORDER BY order_date ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS running_total
FROM orders
WHERE status <> 'cancelled'
ORDER BY order_date;


WITH category_revenue AS (
    SELECT 
        p.category, 
        SUM(oi.quantity * oi.unit_price) AS revenue
    FROM products p
    LEFT JOIN order_items oi ON p.product_id = oi.product_id
    LEFT JOIN orders o ON oi.order_id = o.order_id
    WHERE o.status IS NULL OR o.status <> 'cancelled'
    GROUP BY p.category
)
SELECT 
    category,
    revenue,
    ROUND(100.0 * revenue / SUM(revenue) OVER (), 2) AS pct_of_total
FROM category_revenue
ORDER BY revenue DESC;




WITH ranked_orders AS (
    SELECT *, 
           ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY order_date DESC) AS rn
    FROM orders
    WHERE status <> 'cancelled'
),
last_three AS (
    SELECT customer_id,
           MAX(CASE WHEN rn = 1 THEN total_amount END) AS amt1,
           MAX(CASE WHEN rn = 2 THEN total_amount END) AS amt2,
           MAX(CASE WHEN rn = 3 THEN total_amount END) AS amt3
    FROM ranked_orders
    WHERE rn <= 3
    GROUP BY customer_id
)
SELECT c.customer_id, 
       c.email, 
       lt.amt1 AS previous_1, 
       lt.amt2 AS previous_2, 
       lt.amt3 AS previous_3
FROM last_three lt
JOIN customers c ON c.customer_id = lt.customer_id
WHERE lt.amt1 IS NOT NULL 
  AND lt.amt2 IS NOT NULL 
  AND lt.amt3 IS NOT NULL 
  AND lt.amt1 < lt.amt2 
  AND lt.amt2 < lt.amt3
ORDER BY c.customer_id;


