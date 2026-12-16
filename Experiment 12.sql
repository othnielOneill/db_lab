-- Experiment 12: variables, procedures, cursors (Step 7-8 and Task 4 are done on GitHub)

USE score_lab;
SET @sid = 1;
SET @name = NULL, @major = NULL;

SELECT sname, major INTO @name, @major
FROM students WHERE sid = @sid;

SELECT @sid AS sid, @name AS student_name, @major AS major;

SET @sid = 999;

SELECT sname, major INTO @name, @major
FROM students WHERE sid = @sid;

SHOW WARNINGS;

SELECT @sid AS requested_id, @name AS old_name, @major AS old_major;

DROP PROCEDURE IF EXISTS e12_lookup;
DELIMITER //
CREATE PROCEDURE e12_lookup(IN p_sid INT)
BEGIN
    DECLARE v_name VARCHAR(40);
    DECLARE v_major VARCHAR(40);
    DECLARE v_found BOOLEAN DEFAULT TRUE;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_found = FALSE;

    SELECT sname, major INTO v_name, v_major
    FROM students WHERE sid = p_sid;
    IF v_found THEN
        SELECT p_sid AS sid, v_name AS student_name, v_major AS major;
    ELSE
        SELECT p_sid AS sid, 'Student not found' AS message;
    END IF;
END //
DELIMITER ;

CALL e12_lookup(1);
CALL e12_lookup(999);

SELECT sid, score FROM scores WHERE cid = 101 ORDER BY sid;

DROP PROCEDURE IF EXISTS e12_course;
DELIMITER //
CREATE PROCEDURE e12_course(IN p_cid INT)
BEGIN
    DECLARE done BOOLEAN DEFAULT FALSE;
    DECLARE grade DECIMAL(5,2);
    DECLARE n INT DEFAULT 0;
    DECLARE graded INT DEFAULT 0;
    DECLARE points DECIMAL(12,2) DEFAULT 0;
    DECLARE cur CURSOR FOR
        SELECT score FROM scores WHERE cid = p_cid ORDER BY sid;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = TRUE;

    OPEN cur;
    read_scores: LOOP
        FETCH cur INTO grade;
        IF done THEN
            LEAVE read_scores;
        END IF;
        SET n = n + 1;
        IF grade IS NOT NULL THEN
            SET graded = graded + 1;
            SET points = points + grade;
        END IF;
    END LOOP;
    CLOSE cur;
    SELECT p_cid AS cid, n AS fetched_rows,
           graded AS graded_rows, points AS total_points;
END //
DELIMITER ;

CALL e12_course(101);
CALL e12_course(999);

SELECT COUNT(*) AS practice_rows FROM scores
WHERE sid = 1 AND cid = 102;

DROP PROCEDURE IF EXISTS e12_practice;
DELIMITER //
CREATE PROCEDURE e12_practice(IN p_grade DECIMAL(5,2))
BEGIN
    DECLARE added, changed, removed INT;
    DECLARE first_grade, last_grade DECIMAL(5,2);

    INSERT INTO scores (sid, cid, score) VALUES (1, 102, p_grade);
    SET added = ROW_COUNT();
    SELECT score INTO first_grade FROM scores
    WHERE sid = 1 AND cid = 102;

    UPDATE scores SET score = 88.00 WHERE sid = 1 AND cid = 102;
    SET changed = ROW_COUNT();
    SELECT score INTO last_grade FROM scores
    WHERE sid = 1 AND cid = 102;

    DELETE FROM scores WHERE sid = 1 AND cid = 102;
    SET removed = ROW_COUNT();
    SELECT added, first_grade, changed, last_grade, removed;
END //
DELIMITER ;

START TRANSACTION;
CALL e12_practice(84.00);
ROLLBACK;

SELECT COUNT(*) AS practice_rows FROM scores
WHERE sid = 1 AND cid = 102;


USE library_lab;
SET @id = 1;
SET @title = NULL, @price = NULL, @stock = NULL;

SELECT title, price, stock INTO @title, @price, @stock
FROM books WHERE book_id = @id;

SELECT @id AS book_id, @title AS title, @price AS price, @stock AS stock;

DROP PROCEDURE IF EXISTS e12_book;
DELIMITER //
CREATE PROCEDURE e12_book(IN p_id INT)
BEGIN
    DECLARE v_title VARCHAR(200);
    DECLARE v_price DECIMAL(10,2);
    DECLARE v_stock INT;
    DECLARE v_found BOOLEAN DEFAULT TRUE;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_found = FALSE;

    SELECT title, price, stock INTO v_title, v_price, v_stock
    FROM books WHERE book_id = p_id;
    IF v_found THEN
        SELECT p_id AS book_id, v_title AS title, v_price AS price, v_stock AS stock;
    ELSE
        SELECT p_id AS book_id, 'Book not found' AS message;
    END IF;
END //
DELIMITER ;

CALL e12_book(1);
CALL e12_book(999);

DROP PROCEDURE IF EXISTS e12_book_totals;
DELIMITER //
CREATE PROCEDURE e12_book_totals()
BEGIN
    DECLARE done BOOLEAN DEFAULT FALSE;
    DECLARE s INT;
    DECLARE titles INT DEFAULT 0;
    DECLARE copies INT DEFAULT 0;
    DECLARE cur CURSOR FOR SELECT stock FROM books ORDER BY book_id;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = TRUE;

    OPEN cur;
    read_books: LOOP
        FETCH cur INTO s;
        IF done THEN
            LEAVE read_books;
        END IF;
        SET titles = titles + 1;
        SET copies = copies + IFNULL(s, 0);
    END LOOP;
    CLOSE cur;
    SELECT titles AS number_of_titles, copies AS total_copies;
END //
DELIMITER ;

CALL e12_book_totals();

SELECT COUNT(*) AS number_of_titles, SUM(stock) AS total_copies FROM books;

DROP PROCEDURE IF EXISTS e12_stock_change;
DELIMITER //
CREATE PROCEDURE e12_stock_change(IN p_id INT, IN p_delta INT)
BEGIN
    DECLARE v_stock INT;
    DECLARE changed INT DEFAULT 0;
    DECLARE v_found BOOLEAN DEFAULT TRUE;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_found = FALSE;

    SELECT stock INTO v_stock FROM books WHERE book_id = p_id;
    IF NOT v_found THEN
        SELECT p_id AS book_id, 'Book not found' AS message;
    ELSEIF v_stock + p_delta < 0 THEN
        SELECT p_id AS book_id, v_stock AS stock, p_delta AS requested_change,
               0 AS rows_changed, 'Refused: stock would be negative' AS message;
    ELSE
        UPDATE books SET stock = stock + p_delta WHERE book_id = p_id;
        SET changed = ROW_COUNT();
        SELECT p_id AS book_id, v_stock AS old_stock, p_delta AS requested_change,
               changed AS rows_changed, 'Stock updated' AS message;
    END IF;
END //
DELIMITER ;

SELECT book_id, stock AS stock_before FROM books WHERE book_id = 1;

START TRANSACTION;
CALL e12_stock_change(1, 5);
CALL e12_stock_change(1, -1000);
SELECT book_id, stock AS stock_inside_transaction FROM books WHERE book_id = 1;
ROLLBACK;

SELECT book_id, stock AS stock_after_rollback FROM books WHERE book_id = 1;

DROP PROCEDURE IF EXISTS e12_price_split;
DELIMITER //
CREATE PROCEDURE e12_price_split(IN p_threshold DECIMAL(10,2))
BEGIN
    DECLARE done BOOLEAN DEFAULT FALSE;
    DECLARE p DECIMAL(10,2);
    DECLARE below_cnt INT DEFAULT 0;
    DECLARE atabove_cnt INT DEFAULT 0;
    DECLARE cur CURSOR FOR SELECT price FROM books WHERE price IS NOT NULL;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = TRUE;

    OPEN cur;
    read_prices: LOOP
        FETCH cur INTO p;
        IF done THEN
            LEAVE read_prices;
        END IF;
        IF p < p_threshold THEN
            SET below_cnt = below_cnt + 1;
        ELSE
            SET atabove_cnt = atabove_cnt + 1;
        END IF;
    END LOOP;
    CLOSE cur;
    SELECT p_threshold AS threshold, below_cnt AS below_threshold,
           atabove_cnt AS at_or_above_threshold;
END //
DELIMITER ;

CALL e12_price_split(32.50);

DROP PROCEDURE IF EXISTS e12_book;
DROP PROCEDURE IF EXISTS e12_book_totals;
DROP PROCEDURE IF EXISTS e12_stock_change;
DROP PROCEDURE IF EXISTS e12_price_split;
