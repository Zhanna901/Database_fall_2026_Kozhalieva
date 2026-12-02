--LAB 10
CREATE TABLE accounts (
                          id SERIAL PRIMARY KEY,
                          name VARCHAR(100) NOT NULL,
                          balance DECIMAL(10, 2) DEFAULT 0.00
);
CREATE TABLE products (
                          id SERIAL PRIMARY KEY,
                          shop VARCHAR(100) NOT NULL,
                          product VARCHAR(100) NOT NULL,
                          price DECIMAL(10, 2) NOT NULL
);
-- Insert test data
INSERT INTO accounts (name, balance) VALUES
                                         ('Alice', 1000.00),
                                         ('Bob', 500.00),
                                         ('Wally', 750.00);
INSERT INTO products (shop, product, price) VALUE
('Joe''s Shop', 'Coke', 2.50),
('Joe''s Shop', 'Pepsi', 3.00);

SELECT * FROM accounts ORDER BY id;
SELECT * FROM products ORDER BY id;

--TASK 1
BEGIN;

UPDATE accounts
SET balance = balance - 100.00
WHERE name = 'Alice';

UPDATE accounts
SET balance = balance + 100.00
WHERE name = 'Bob';

COMMIT;

SELECT name, balance
FROM accounts
WHERE name IN ('Alice', 'Bob')
ORDER BY name;

-- Expected result after running from the initial setup:
-- Alice = 900.00
-- Bob   = 600.00

-- Answers:
-- a) Alice has 900.00 and Bob has 600.00.
-- b) Both UPDATE statements must succeed together. The transaction
--    prevents a partial money transfer and preserves consistency.
-- c) Without a transaction, a crash after the first UPDATE could
--    subtract money from Alice without adding it to Bob.


--TASK 2
BEGIN;

UPDATE accounts
SET balance = balance - 500.00
WHERE name = 'Alice';

-- Before rollback, Alice should have 400.00.
SELECT * FROM accounts WHERE name = 'Alice';

ROLLBACK;

-- After rollback, Alice should be back at 900.00.
SELECT * FROM accounts WHERE name = 'Alice';

-- Answers:
-- a) Alice's balance after UPDATE and before ROLLBACK = 400.00.
-- b) Alice's balance after ROLLBACK = 900.00.
-- c) ROLLBACK is used when an operation is incorrect, validation
--    fails, an error occurs, or a transaction must be cancelled.

--TASK 3
BEGIN;

UPDATE accounts
SET balance = balance - 100.00
WHERE name = 'Alice';

SAVEPOINT my_savepoint;

UPDATE accounts
SET balance = balance + 100.00
WHERE name = 'Bob';

-- The credit to Bob is undone from this savepoint.
ROLLBACK TO my_savepoint;

UPDATE accounts
SET balance = balance + 100.00
WHERE name = 'Wally';

COMMIT;

SELECT name, balance
FROM accounts
ORDER BY id;

-- Expected result after Tasks 1-3:
-- Alice = 800.00
-- Bob   = 600.00
-- Wally = 850.00
--
-- Answers:
-- a) Alice = 800.00, Bob = 600.00, Wally = 850.00.
-- b) Bob's UPDATE was executed, but ROLLBACK TO undid it.
--    Therefore Bob is not credited in the final state.
-- c) SAVEPOINT allows part of a transaction to be undone while
--    keeping earlier changes in the same transaction.

--TASK 4
BEGIN TRANSACTION ISOLATION LEVEL READ COMMITTED;
SELECT * FROM products WHERE shop = 'Joe''s Shop';
BEGIN;
DELETE FROM products WHERE shop = 'Joe''s Shop';
INSERT INTO products (shop, product, price) VALUES ('Joe''s Shop', 'Fanta', 3.50);
COMMIT;
SELECT * FROM products WHERE shop = 'Joe''s Shop'; -- Теперь видит только Fanta!
COMMIT;

DELETE FROM products WHERE shop = 'Joe''s Shop';
INSERT INTO products (shop, product, price) VALUES ('Joe''s Shop', 'Coke', 2.50), ('Joe''s Shop', 'Pepsi', 3.00);

BEGIN TRANSACTION ISOLATION LEVEL SERIALIZABLE;
SELECT * FROM products WHERE shop = 'Joe''s Shop';
BEGIN;
DELETE FROM products WHERE shop = 'Joe''s Shop';
INSERT INTO products (shop, product, price) VALUES ('Joe''s Shop', 'Fanta', 3.50);
COMMIT;
SELECT * FROM products WHERE shop = 'Joe''s Shop'; -- Теперь видит только Fanta!
COMMIT;
-- a) READ COMMITTED: first Coke and Pepsi; after Terminal 2 commits,
--    the second SELECT sees Fanta.
-- b) SERIALIZABLE: Terminal 1 continues to see the original snapshot.
-- c) READ COMMITTED takes a new snapshot for each statement.
--    SERIALIZABLE provides behavior equivalent to a serial execution
--    and may abort a transaction if a serialization conflict occurs.

--TASK 5
BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SELECT MAX(price), MIN(price) FROM products WHERE shop = 'Joe''s Shop';
BEGIN;
INSERT INTO products (shop, product, price) VALUES ('Joe''s Shop', 'Sprite', 4.00);
COMMIT;
SELECT MAX(price), MIN(price) FROM products WHERE shop = 'Joe''s Shop'; -- В PostgreSQL все еще MAX: 3.00, MIN: 2.50!
COMMIT;
-- a) No. Terminal 1 does not see Sprite in its transaction snapshot.
-- b) A phantom read occurs when repeating a query returns additional
--    or missing rows because another transaction changed matching rows.
-- c) SERIALIZABLE prevents phantom reads in the SQL isolation model.
--    PostgreSQL REPEATABLE READ also prevents them through snapshot
--    isolation.

--TASK 6
BEGIN TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
SELECT * FROM products WHERE shop = 'Joe''s Shop';
BEGIN;
UPDATE products SET price = 99.99 WHERE product = 'Coke';
SELECT * FROM products WHERE shop = 'Joe''s Shop';
ROLLBACK;
SELECT * FROM products WHERE shop = 'Joe''s Shop';
COMMIT;
-- a) No. PostgreSQL maps READ UNCOMMITTED to READ COMMITTED, so the
--    uncommitted price 99.99 is not visible. Reading uncommitted data
--    would be problematic because that data might later be rolled back.
-- b) A dirty read is reading a change made by another transaction
--    before that transaction commits.
-- c) READ UNCOMMITTED should be avoided because dirty data can lead
--    to incorrect decisions. PostgreSQL does not allow dirty reads.

--Independent Exercises
-- EX:1
DO $$
    DECLARE
        bob_balance DECIMAL(10, 2);
    BEGIN
        SELECT balance INTO bob_balance FROM accounts WHERE name = 'Bob' FOR UPDATE;

        IF bob_balance >= 200.00 THEN
            UPDATE accounts SET balance = balance - 200.00 WHERE name = 'Bob';
            UPDATE accounts SET balance = balance + 200.00 WHERE name = 'Wally';
            RAISE NOTICE 'Transfer successful!';
        ELSE
            RAISE EXCEPTION 'Insufficient funds! Bob only has %', bob_balance;
        END IF;
    END $$;

--EX:2
BEGIN;
INSERT INTO products (shop, product, price) VALUES ('Joe''s Shop', 'Water', 1.50);
SAVEPOINT sp1;
UPDATE products SET price = 2.00 WHERE product = 'Water';
SAVEPOINT sp2;
DELETE FROM products WHERE product = 'Water';
ROLLBACK TO sp1;
COMMIT;

SELECT * FROM products;

--EX: 3

BEGIN TRANSACTION ISOLATION LEVEL SERIALIZABLE;
SELECT balance FROM accounts WHERE name = 'Alice';
UPDATE accounts SET balance = balance - 500.00 WHERE name = 'Alice';


BEGIN TRANSACTION ISOLATION LEVEL SERIALIZABLE;
SELECT balance FROM accounts WHERE name = 'Alice';
UPDATE accounts SET balance = balance - 500.00 WHERE name = 'Alice';
COMMIT;
ROLLBACK;

-- EX: 4
DELETE FROM Sells WHERE shop = 'Joe''s Shop';
INSERT INTO Sells VALUES ('Joe''s Shop', 'Tea', 1.00);

BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SELECT MAX(price) FROM Sells WHERE shop = 'Joe''s Shop';
SELECT MIN(price) FROM Sells WHERE shop = 'Joe''s Shop';
COMMIT;

BEGIN;
DELETE FROM Sells WHERE shop = 'Joe''s Shop';
INSERT INTO Sells VALUES ('Joe''s Shop', 'Tea', 5.00);
COMMIT;