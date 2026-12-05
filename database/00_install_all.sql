-- =====================================================================
-- Study Buddy - COMPLETE INSTALL (clean, without test sections)
-- Runs: 01_schema, 02_sample_data, 03_views, 04_triggers, 05_procedures,
--       06_events, 07_security.   Open in Workbench and click the first lightning bolt.
-- WARNING: it drops and recreates the study_buddy tables (all data is reset).
-- =====================================================================

-- ---------- 01_schema ----------
-- =====================================================================
-- Study Buddy - Exam Prep Planner
-- schema.sql : creates the database, all 13 tables, constraints, indexes
-- Requires MySQL 8.0.16 or newer (CHECK constraints are enforced)
-- WARNING: re-running this script drops and recreates the tables,
--          so any data inside them is deleted.
-- =====================================================================

CREATE DATABASE IF NOT EXISTS study_buddy
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;

USE study_buddy;

-- ---------------------------------------------------------------------
-- Drop old tables (child tables first) so the script can be re-run
-- ---------------------------------------------------------------------
SET FOREIGN_KEY_CHECKS = 0;

DROP TABLE IF EXISTS activity_log;
DROP TABLE IF EXISTS study_sessions;
DROP TABLE IF EXISTS bookmarks;
DROP TABLE IF EXISTS quiz_answers;
DROP TABLE IF EXISTS quiz_attempts;
DROP TABLE IF EXISTS questions;
DROP TABLE IF EXISTS notifications;
DROP TABLE IF EXISTS revision_plan;
DROP TABLE IF EXISTS topic_stats;
DROP TABLE IF EXISTS exams;
DROP TABLE IF EXISTS topics;
DROP TABLE IF EXISTS courses;
DROP TABLE IF EXISTS users;

SET FOREIGN_KEY_CHECKS = 1;

-- =====================================================================
-- MODULE 1: PLANNER
-- =====================================================================

-- 1. users -------------------------------------------------------------
CREATE TABLE users (
    user_id        INT AUTO_INCREMENT PRIMARY KEY,
    full_name      VARCHAR(100) NOT NULL,
    email          VARCHAR(150) NOT NULL,
    password_hash  VARCHAR(255) NOT NULL,
    role           VARCHAR(10)  NOT NULL DEFAULT 'student',
    created_at     DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_users_email UNIQUE (email),
    CONSTRAINT chk_users_role CHECK (role IN ('student', 'admin'))
) ENGINE = InnoDB;

-- 2. courses -----------------------------------------------------------
CREATE TABLE courses (
    course_id    INT AUTO_INCREMENT PRIMARY KEY,
    user_id      INT          NOT NULL,
    course_name  VARCHAR(100) NOT NULL,
    course_code  VARCHAR(20),
    is_deleted   BOOLEAN      NOT NULL DEFAULT 0,   -- soft delete
    created_at   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_courses_user
        FOREIGN KEY (user_id) REFERENCES users (user_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT uq_courses_user_name UNIQUE (user_id, course_name)
) ENGINE = InnoDB;

-- 3. topics ------------------------------------------------------------
CREATE TABLE topics (
    topic_id     INT AUTO_INCREMENT PRIMARY KEY,
    course_id    INT          NOT NULL,
    topic_name   VARCHAR(150) NOT NULL,
    difficulty   TINYINT      NOT NULL DEFAULT 2,   -- 1 easy, 2 medium, 3 hard
    is_deleted   BOOLEAN      NOT NULL DEFAULT 0,   -- soft delete
    CONSTRAINT fk_topics_course
        FOREIGN KEY (course_id) REFERENCES courses (course_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT uq_topics_course_name UNIQUE (course_id, topic_name),
    CONSTRAINT chk_topics_difficulty CHECK (difficulty BETWEEN 1 AND 3)
) ENGINE = InnoDB;

-- 4. exams -------------------------------------------------------------
CREATE TABLE exams (
    exam_id     INT AUTO_INCREMENT PRIMARY KEY,
    course_id   INT         NOT NULL,
    exam_type   VARCHAR(30) NOT NULL DEFAULT 'Final',
    exam_date   DATE        NOT NULL,
    CONSTRAINT fk_exams_course
        FOREIGN KEY (course_id) REFERENCES courses (course_id)
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE = InnoDB;

-- =====================================================================
-- MODULE 3: TRACKING (topic_stats is created early because
-- revision_plan logic reads from it)
-- =====================================================================

-- 5. topic_stats (one row per topic) -----------------------------------
CREATE TABLE topic_stats (
    topic_id        INT PRIMARY KEY,
    avg_score       DECIMAL(5,2) NOT NULL DEFAULT 0,
    attempts_count  INT          NOT NULL DEFAULT 0,
    last_studied    DATE,
    CONSTRAINT fk_topic_stats_topic
        FOREIGN KEY (topic_id) REFERENCES topics (topic_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT chk_stats_avg CHECK (avg_score BETWEEN 0 AND 100),
    CONSTRAINT chk_stats_attempts CHECK (attempts_count >= 0)
) ENGINE = InnoDB;

-- 6. revision_plan -----------------------------------------------------
CREATE TABLE revision_plan (
    plan_id          INT AUTO_INCREMENT PRIMARY KEY,
    user_id          INT         NOT NULL,
    exam_id          INT         NOT NULL,
    topic_id         INT         NOT NULL,
    plan_date        DATE        NOT NULL,
    planned_minutes  INT         NOT NULL,
    status           VARCHAR(15) NOT NULL DEFAULT 'pending',
    CONSTRAINT fk_plan_user
        FOREIGN KEY (user_id) REFERENCES users (user_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_plan_exam
        FOREIGN KEY (exam_id) REFERENCES exams (exam_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_plan_topic
        FOREIGN KEY (topic_id) REFERENCES topics (topic_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT chk_plan_minutes CHECK (planned_minutes > 0),
    CONSTRAINT chk_plan_status CHECK (status IN ('pending', 'done', 'skipped'))
) ENGINE = InnoDB;

-- 7. notifications -----------------------------------------------------
CREATE TABLE notifications (
    notification_id  INT AUTO_INCREMENT PRIMARY KEY,
    user_id          INT          NOT NULL,
    message          VARCHAR(255) NOT NULL,
    type             VARCHAR(30),
    is_read          BOOLEAN      NOT NULL DEFAULT 0,
    created_at       DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_notifications_user
        FOREIGN KEY (user_id) REFERENCES users (user_id)
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE = InnoDB;

-- =====================================================================
-- MODULE 2: QUIZ ENGINE
-- =====================================================================

-- 8. questions ---------------------------------------------------------
CREATE TABLE questions (
    question_id     INT AUTO_INCREMENT PRIMARY KEY,
    topic_id        INT     NOT NULL,
    question_text   TEXT    NOT NULL,
    option_a        VARCHAR(255),
    option_b        VARCHAR(255),
    option_c        VARCHAR(255),
    option_d        VARCHAR(255),
    correct_option  CHAR(1) NOT NULL,
    CONSTRAINT fk_questions_topic
        FOREIGN KEY (topic_id) REFERENCES topics (topic_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT chk_questions_correct CHECK (correct_option IN ('A', 'B', 'C', 'D'))
) ENGINE = InnoDB;

-- 9. quiz_attempts -----------------------------------------------------
-- Note: no CHECK on score here on purpose. A BEFORE INSERT trigger
-- (written later) will block invalid scores, as promised in the proposal.
CREATE TABLE quiz_attempts (
    attempt_id    INT AUTO_INCREMENT PRIMARY KEY,
    user_id       INT          NOT NULL,
    topic_id      INT          NOT NULL,
    score         DECIMAL(5,2),
    attempted_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_attempts_user
        FOREIGN KEY (user_id) REFERENCES users (user_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_attempts_topic
        FOREIGN KEY (topic_id) REFERENCES topics (topic_id)
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE = InnoDB;

-- 10. quiz_answers -----------------------------------------------------
CREATE TABLE quiz_answers (
    answer_id        INT AUTO_INCREMENT PRIMARY KEY,
    attempt_id       INT NOT NULL,
    question_id      INT NOT NULL,
    selected_option  CHAR(1),
    is_correct       BOOLEAN,
    CONSTRAINT fk_answers_attempt
        FOREIGN KEY (attempt_id) REFERENCES quiz_attempts (attempt_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_answers_question
        FOREIGN KEY (question_id) REFERENCES questions (question_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT uq_answers_attempt_question UNIQUE (attempt_id, question_id),
    CONSTRAINT chk_answers_option CHECK (selected_option IN ('A', 'B', 'C', 'D'))
) ENGINE = InnoDB;

-- 11. bookmarks (many-to-many between users and questions) -------------
CREATE TABLE bookmarks (
    user_id      INT NOT NULL,
    question_id  INT NOT NULL,
    PRIMARY KEY (user_id, question_id),
    CONSTRAINT fk_bookmarks_user
        FOREIGN KEY (user_id) REFERENCES users (user_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_bookmarks_question
        FOREIGN KEY (question_id) REFERENCES questions (question_id)
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE = InnoDB;

-- =====================================================================
-- MODULE 3: TRACKING AND REPORTS
-- =====================================================================

-- 12. study_sessions ---------------------------------------------------
CREATE TABLE study_sessions (
    session_id        INT AUTO_INCREMENT PRIMARY KEY,
    user_id           INT  NOT NULL,
    topic_id          INT  NOT NULL,
    duration_minutes  INT  NOT NULL,
    session_date      DATE NOT NULL,
    CONSTRAINT fk_sessions_user
        FOREIGN KEY (user_id) REFERENCES users (user_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_sessions_topic
        FOREIGN KEY (topic_id) REFERENCES topics (topic_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT chk_sessions_duration CHECK (duration_minutes > 0)
) ENGINE = InnoDB;

-- 13. activity_log -----------------------------------------------------
CREATE TABLE activity_log (
    log_id      INT AUTO_INCREMENT PRIMARY KEY,
    user_id     INT,
    action      VARCHAR(255) NOT NULL,
    created_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_log_user
        FOREIGN KEY (user_id) REFERENCES users (user_id)
        ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE = InnoDB;

-- =====================================================================
-- INDEXES (foreign keys are already indexed automatically by InnoDB;
-- these speed up the searches the application does most)
-- =====================================================================
CREATE INDEX idx_exams_date            ON exams (exam_date);
CREATE INDEX idx_plan_user_date        ON revision_plan (user_id, plan_date);
CREATE INDEX idx_notifications_unread  ON notifications (user_id, is_read);
CREATE INDEX idx_attempts_user_topic   ON quiz_attempts (user_id, topic_id);
CREATE INDEX idx_sessions_user_date    ON study_sessions (user_id, session_date);
CREATE INDEX idx_courses_active        ON courses (user_id, is_deleted);
CREATE INDEX idx_topics_active         ON topics (course_id, is_deleted);

-- =====================================================================
-- CHECK: should list 13 tables
-- =====================================================================
SHOW TABLES;

-- ---------- 02_sample_data ----------
-- =====================================================================
-- Study Buddy - Exam Prep Planner
-- sample_data.sql : inserts realistic test data into all tables
-- Run schema.sql FIRST, then run this file.
--
-- Test logins (passwords are stored as real bcrypt hashes):
--   admin@example.com   /  Admin@123    (role: admin)
--   student1@example.com       /  Student@123  (role: student)
--   aystudent1@example.com     /  Student@123  (role: student)
-- =====================================================================

USE study_buddy;

-- Workbench "Safe Updates" blocks UPDATE without a key; turn it off for this session
SET SQL_SAFE_UPDATES = 0;

-- Empty all tables so this script can be re-run safely
SET FOREIGN_KEY_CHECKS = 0;
TRUNCATE TABLE activity_log;
TRUNCATE TABLE study_sessions;
TRUNCATE TABLE bookmarks;
TRUNCATE TABLE quiz_answers;
TRUNCATE TABLE quiz_attempts;
TRUNCATE TABLE questions;
TRUNCATE TABLE notifications;
TRUNCATE TABLE revision_plan;
TRUNCATE TABLE topic_stats;
TRUNCATE TABLE exams;
TRUNCATE TABLE topics;
TRUNCATE TABLE courses;
TRUNCATE TABLE users;
SET FOREIGN_KEY_CHECKS = 1;

-- ---------------------------------------------------------------------
-- 1. USERS
-- ---------------------------------------------------------------------
INSERT INTO users (user_id, full_name, email, password_hash, role, created_at) VALUES
(1, 'Admin User',   'admin@example.com', '$2b$12$3IXGXymWCvFFzSnFK8YRDeCW7NsqtJNSLic/AdLNMWQjDit//xIyC', 'admin',   '2026-09-01 09:00:00'),
(2, 'Demo Student One',  'student1@example.com',     '$2b$12$7kr9v6dnne.o3tg9a6eeXuiqqg0ASdRdI90ihxj2CNnvXogU.js1u', 'student', '2026-09-15 10:30:00'),
(3, 'Demo Student Two',  'student2@example.com',   '$2b$12$7kr9v6dnne.o3tg9a6eeXuiqqg0ASdRdI90ihxj2CNnvXogU.js1u', 'student', '2026-09-20 14:15:00');

-- ---------------------------------------------------------------------
-- 2. COURSES  (courses 1-4 belong to Demo Student One, course 5 to Demo Student Two)
-- ---------------------------------------------------------------------
INSERT INTO courses (course_id, user_id, course_name, course_code, is_deleted) VALUES
(1, 2, 'Database Management System', 'CS-301', 0),
(2, 2, 'Data Structures',            'CS-201', 0),
(3, 2, 'Software Engineering',       'SE-302', 0),
(4, 2, 'Numerical Analysis',         'MT-305', 0),
(5, 3, 'Web Programming',            'IT-310', 0);

-- ---------------------------------------------------------------------
-- 3. TOPICS  (difficulty: 1 easy, 2 medium, 3 hard)
-- ---------------------------------------------------------------------
INSERT INTO topics (topic_id, course_id, topic_name, difficulty, is_deleted) VALUES
-- Database Management System
(1,  1, 'ER Modeling',              1, 0),
(2,  1, 'Normalization',            2, 0),
(3,  1, 'SQL Joins',                2, 0),
(4,  1, 'Transactions',             3, 0),
(5,  1, 'Indexing',                 2, 0),
(6,  1, 'Triggers and Procedures',  3, 0),
-- Data Structures
(7,  2, 'Arrays and Linked Lists',  1, 0),
(8,  2, 'Stacks and Queues',        1, 0),
(9,  2, 'Trees',                    2, 0),
(10, 2, 'Graphs',                   3, 0),
(11, 2, 'Sorting Algorithms',       2, 0),
-- Software Engineering
(12, 3, 'SDLC Models',              1, 0),
(13, 3, 'Requirements Engineering', 2, 0),
(14, 3, 'UML Diagrams',             2, 0),
(15, 3, 'Software Testing',         2, 0),
(16, 3, 'Project Management',       2, 0),
-- Numerical Analysis
(17, 4, 'Bisection Method',         1, 0),
(18, 4, 'Newton-Raphson Method',    2, 0),
(19, 4, 'Interpolation',            3, 0),
(20, 4, 'Numerical Integration',    3, 0),
(21, 4, 'Gaussian Elimination',     2, 0),
-- Web Programming (Demo Student Two)
(22, 5, 'HTML and CSS',             1, 0),
(23, 5, 'JavaScript Basics',        2, 0);

-- ---------------------------------------------------------------------
-- 4. EXAMS  (exam 1 is in the past so the upcoming-exams view must skip it)
-- ---------------------------------------------------------------------
INSERT INTO exams (exam_id, course_id, exam_type, exam_date) VALUES
(1, 1, 'Midterm', '2026-10-15'),
(2, 1, 'Quiz',    '2026-11-25'),
(3, 1, 'Final',   '2026-12-10'),
(4, 2, 'Final',   '2026-12-14'),
(5, 3, 'Final',   '2026-12-18'),
(6, 4, 'Final',   '2026-12-22'),
(7, 5, 'Final',   '2026-12-12');

-- ---------------------------------------------------------------------
-- 5. QUESTIONS  (38 multiple-choice questions)
-- ---------------------------------------------------------------------
INSERT INTO questions (question_id, topic_id, question_text, option_a, option_b, option_c, option_d, correct_option) VALUES
-- Topic 1: ER Modeling
(1, 1, 'Which symbol represents an entity in an ER diagram?', 'Diamond', 'Oval', 'Rectangle', 'Triangle', 'C'),
(2, 1, 'One department has many employees. What type of relationship is this?', 'One-to-one', 'Many-to-many', 'Recursive', 'One-to-many', 'D'),
(3, 1, 'Which attribute uniquely identifies each entity instance?', 'Primary key', 'Composite attribute', 'Derived attribute', 'Multivalued attribute', 'A'),
-- Topic 2: Normalization
(4, 2, 'A table is in First Normal Form (1NF) when:', 'It has no partial dependency', 'It has no transitive dependency', 'Every column holds atomic values', 'Every table has a foreign key', 'C'),
(5, 2, 'Which normal form removes transitive dependencies?', '1NF', '3NF', '2NF', 'Unnormalized form', 'B'),
(6, 2, 'A partial dependency occurs when:', 'A non-key column depends on only part of a composite key', 'A key depends on a non-key column', 'A table has no primary key', 'A column contains NULL values', 'A'),
-- Topic 3: SQL Joins
(7, 3, 'What does an INNER JOIN return?', 'All rows of both tables', 'All rows of the left table only', 'Only rows with matching values in both tables', 'The Cartesian product', 'C'),
(8, 3, 'What does a LEFT JOIN return?', 'Only matching rows', 'All rows from the right table', 'Only unmatched rows', 'All rows from the left table plus matches from the right', 'D'),
(9, 3, 'Which clause filters groups after GROUP BY?', 'WHERE', 'ORDER BY', 'HAVING', 'LIMIT', 'C'),
-- Topic 4: Transactions
(10, 4, 'Which command makes a transaction permanent?', 'ROLLBACK', 'COMMIT', 'SAVEPOINT', 'DROP', 'B'),
(11, 4, 'What does the A in ACID stand for?', 'Accuracy', 'Availability', 'Authorization', 'Atomicity', 'D'),
(12, 4, 'Which command undoes uncommitted changes?', 'ROLLBACK', 'COMMIT', 'TRUNCATE', 'GRANT', 'A'),
-- Topic 5: Indexing
(13, 5, 'What is the main purpose of an index?', 'Reduce storage space', 'Speed up data retrieval', 'Enforce foreign keys', 'Encrypt data', 'B'),
(14, 5, 'Which index does InnoDB create automatically for a PRIMARY KEY?', 'Full-text', 'Spatial', 'Clustered', 'Hash', 'C'),
(15, 5, 'What is a downside of having too many indexes?', 'Slower SELECT queries', 'Data loss', 'No primary key', 'Slower INSERT and UPDATE', 'D'),
-- Topic 6: Triggers and Procedures
(16, 6, 'When does a trigger run?', 'Only when called with CALL', 'Automatically when its event occurs', 'Every midnight', 'Only on SELECT', 'B'),
(17, 6, 'Which keyword runs a stored procedure in MySQL?', 'RUN', 'EXEC', 'CALL', 'START', 'C'),
(18, 6, 'Inside a MySQL trigger, new row values are read with:', 'NEW', 'THIS', 'ROW', 'CURRENT', 'A'),
-- Topic 7: Arrays and Linked Lists
(19, 7, 'What is the time complexity of accessing an array element by index?', 'O(n)', 'O(1)', 'O(log n)', 'O(n^2)', 'B'),
(20, 7, 'What is an advantage of a linked list over an array?', 'Faster random access', 'Less memory per element', 'Contiguous memory', 'Easy insertion and deletion', 'D'),
-- Topic 8: Stacks and Queues
(21, 8, 'A stack follows which order?', 'FIFO', 'LIFO', 'Random order', 'Sorted order', 'B'),
(22, 8, 'Which structure follows FIFO?', 'Stack', 'Tree', 'Queue', 'Graph', 'C'),
-- Topic 9: Trees
(23, 9, 'What is the maximum number of children of a binary tree node?', '1', '3', 'Unlimited', '2', 'D'),
(24, 9, 'Inorder traversal of a binary search tree gives:', 'Sorted ascending order', 'Level order', 'Descending order', 'Random order', 'A'),
-- Topic 10: Graphs
(25, 10, 'Breadth-first search (BFS) uses which data structure?', 'Stack', 'Heap', 'Queue', 'Array only', 'C'),
(26, 10, 'A connected graph with no cycles is called a:', 'Complete graph', 'Tree', 'Directed graph', 'Multigraph', 'B'),
-- Topic 11: Sorting Algorithms
(27, 11, 'What is the worst-case time complexity of bubble sort?', 'O(n)', 'O(log n)', 'O(n log n)', 'O(n^2)', 'D'),
(28, 11, 'Which sorting algorithm uses divide and conquer?', 'Merge sort', 'Bubble sort', 'Insertion sort', 'Selection sort', 'A'),
-- Topic 12: SDLC Models
(29, 12, 'Which model completes each phase fully before the next begins?', 'Agile', 'Spiral', 'Waterfall', 'Scrum', 'C'),
-- Topic 13: Requirements Engineering
(30, 13, 'Which of these is a non-functional requirement?', 'User can log in', 'System generates a report', 'User adds an item to the cart', 'System responds within 2 seconds', 'D'),
-- Topic 14: UML Diagrams
(31, 14, 'Which UML diagram shows how users interact with the system?', 'Class diagram', 'Use case diagram', 'Gantt chart', 'ER diagram', 'B'),
-- Topic 15: Software Testing
(32, 15, 'Testing individual units or functions of code is called:', 'Acceptance testing', 'Integration testing', 'System testing', 'Unit testing', 'D'),
-- Topic 16: Project Management
(33, 16, 'The critical path of a project is:', 'The shortest path', 'The cheapest set of tasks', 'The longest sequence of dependent tasks', 'The tasks with most resources', 'C'),
-- Topic 17: Bisection Method
(34, 17, 'The bisection method requires that f(a) and f(b) have:', 'A derivative at both ends', 'Opposite signs', 'A second derivative', 'The same sign', 'B'),
-- Topic 18: Newton-Raphson Method
(35, 18, 'The Newton-Raphson formula uses:', 'f(x) and f prime(x)', 'Only f(x)', 'Only the second derivative', 'An integral of f(x)', 'A'),
-- Topic 19: Interpolation
(36, 19, 'Which method is used for interpolation with unequal intervals?', 'Newton forward difference', 'Simpson rule', 'Trapezoidal rule', 'Lagrange interpolation', 'D'),
-- Topics 22 and 23 (Demo Student Two)
(37, 22, 'Which HTML tag creates the largest heading?', '<h6>', '<h1>', '<head>', '<title>', 'B'),
(38, 23, 'Which keyword declares a variable that cannot be reassigned?', 'var', 'let', 'const', 'int', 'C');

-- ---------------------------------------------------------------------
-- 6. QUIZ ATTEMPTS (score is filled in below from the answers)
-- ---------------------------------------------------------------------
INSERT INTO quiz_attempts (attempt_id, user_id, topic_id, score, attempted_at) VALUES
(1,  2, 1,  NULL, '2026-11-02 18:00:00'),
(2,  2, 1,  NULL, '2026-11-09 18:30:00'),
(3,  2, 2,  NULL, '2026-11-03 17:45:00'),
(4,  2, 2,  NULL, '2026-11-10 19:00:00'),
(5,  2, 3,  NULL, '2026-11-04 20:00:00'),
(6,  2, 3,  NULL, '2026-11-12 20:15:00'),
(7,  2, 4,  NULL, '2026-11-05 21:00:00'),
(8,  2, 4,  NULL, '2026-11-13 21:10:00'),
(9,  2, 4,  NULL, '2026-11-16 21:30:00'),
(10, 2, 5,  NULL, '2026-11-06 19:20:00'),
(11, 2, 6,  NULL, '2026-11-07 18:40:00'),
(12, 2, 6,  NULL, '2026-11-14 18:50:00'),
(13, 2, 7,  NULL, '2026-11-02 16:00:00'),
(14, 2, 9,  NULL, '2026-11-09 16:30:00'),
(15, 2, 10, NULL, '2026-11-11 17:10:00'),
(16, 2, 11, NULL, '2026-11-15 17:00:00'),
(17, 2, 12, NULL, '2026-11-17 15:45:00'),
(18, 2, 15, NULL, '2026-11-17 16:20:00'),
(19, 3, 22, NULL, '2026-11-10 12:00:00');

-- ---------------------------------------------------------------------
-- 7. QUIZ ANSWERS (is_correct is calculated below)
-- ---------------------------------------------------------------------
INSERT INTO quiz_answers (attempt_id, question_id, selected_option) VALUES
-- Attempt 1 (ER Modeling): 2 of 3 correct
(1, 1, 'C'), (1, 2, 'D'), (1, 3, 'B'),
-- Attempt 2 (ER Modeling): 3 of 3
(2, 1, 'C'), (2, 2, 'D'), (2, 3, 'A'),
-- Attempt 3 (Normalization): 2 of 3
(3, 4, 'C'), (3, 5, 'B'), (3, 6, 'B'),
-- Attempt 4 (Normalization): 2 of 3
(4, 4, 'C'), (4, 5, 'A'), (4, 6, 'A'),
-- Attempt 5 (SQL Joins): 3 of 3
(5, 7, 'C'), (5, 8, 'D'), (5, 9, 'C'),
-- Attempt 6 (SQL Joins): 2 of 3
(6, 7, 'C'), (6, 8, 'A'), (6, 9, 'C'),
-- Attempt 7 (Transactions): 1 of 3
(7, 10, 'A'), (7, 11, 'D'), (7, 12, 'B'),
-- Attempt 8 (Transactions): 1 of 3
(8, 10, 'B'), (8, 11, 'A'), (8, 12, 'B'),
-- Attempt 9 (Transactions): 2 of 3
(9, 10, 'B'), (9, 11, 'D'), (9, 12, 'B'),
-- Attempt 10 (Indexing): 2 of 3
(10, 13, 'B'), (10, 14, 'A'), (10, 15, 'D'),
-- Attempt 11 (Triggers and Procedures): 1 of 3
(11, 16, 'A'), (11, 17, 'C'), (11, 18, 'B'),
-- Attempt 12 (Triggers and Procedures): 1 of 3
(12, 16, 'B'), (12, 17, 'A'), (12, 18, 'B'),
-- Attempt 13 (Arrays and Linked Lists): 2 of 2
(13, 19, 'B'), (13, 20, 'D'),
-- Attempt 14 (Trees): 1 of 2
(14, 23, 'D'), (14, 24, 'B'),
-- Attempt 15 (Graphs): 1 of 2
(15, 25, 'A'), (15, 26, 'B'),
-- Attempt 16 (Sorting Algorithms): 2 of 2
(16, 27, 'D'), (16, 28, 'A'),
-- Attempt 17 (SDLC Models): 1 of 1
(17, 29, 'C'),
-- Attempt 18 (Software Testing): 0 of 1
(18, 32, 'A'),
-- Attempt 19 (Demo Student Two, HTML and CSS): 1 of 1
(19, 37, 'B');

-- Mark each answer right or wrong by comparing with the question's correct option
UPDATE quiz_answers qa
JOIN questions q ON q.question_id = qa.question_id
SET qa.is_correct = (qa.selected_option = q.correct_option);

-- Calculate each attempt's score (percentage of correct answers)
UPDATE quiz_attempts a
SET a.score = (
    SELECT ROUND(100 * SUM(x.is_correct) / COUNT(*), 2)
    FROM quiz_answers x
    WHERE x.attempt_id = a.attempt_id
);

-- ---------------------------------------------------------------------
-- 8. TOPIC_STATS  (one row for every topic, calculated from the attempts)
--    Topics never attempted get 0 attempts and no last_studied date.
-- ---------------------------------------------------------------------
INSERT INTO topic_stats (topic_id, avg_score, attempts_count, last_studied)
SELECT t.topic_id,
       COALESCE(ROUND(AVG(a.score), 2), 0),
       COUNT(a.attempt_id),
       MAX(DATE(a.attempted_at))
FROM topics t
LEFT JOIN quiz_attempts a ON a.topic_id = t.topic_id
GROUP BY t.topic_id;

-- ---------------------------------------------------------------------
-- 9. STUDY SESSIONS  (Demo Student One has a study streak from 9 Nov to 17 Nov)
-- ---------------------------------------------------------------------
INSERT INTO study_sessions (user_id, topic_id, duration_minutes, session_date) VALUES
(2, 1,  45, '2026-11-01'),
(2, 7,  60, '2026-11-02'),
(2, 2,  60, '2026-11-03'),
(2, 3,  50, '2026-11-04'),
(2, 4,  30, '2026-11-05'),
(2, 5,  40, '2026-11-06'),
(2, 6,  25, '2026-11-07'),
(2, 9,  35, '2026-11-09'),
(2, 2,  45, '2026-11-10'),
(2, 10, 30, '2026-11-11'),
(2, 3,  55, '2026-11-12'),
(2, 4,  40, '2026-11-13'),
(2, 6,  20, '2026-11-14'),
(2, 11, 50, '2026-11-15'),
(2, 4,  35, '2026-11-16'),
(2, 12, 40, '2026-11-17'),
(3, 22, 60, '2026-11-10');

-- ---------------------------------------------------------------------
-- 10. BOOKMARKS
-- ---------------------------------------------------------------------
INSERT INTO bookmarks (user_id, question_id) VALUES
(2, 10),
(2, 16),
(2, 17),
(2, 25),
(3, 37);

-- ---------------------------------------------------------------------
-- 11. NOTIFICATIONS
-- ---------------------------------------------------------------------
INSERT INTO notifications (user_id, message, type, is_read, created_at) VALUES
(2, 'New exam added: Database Management System Final on 2026-12-10', 'exam_added',     1, '2026-11-01 10:00:00'),
(2, 'Your Database Management System Quiz is in 7 days. Time to revise!', 'exam_reminder', 0, '2026-11-18 08:00:00'),
(2, 'You have not studied Graphs for 7 days.',                      'topic_reminder',   0, '2026-11-18 08:00:00'),
(2, 'Your weakest topic is Triggers and Procedures. Revise it soon!', 'weak_topic',     0, '2026-11-18 08:00:00'),
(3, 'New exam added: Web Programming Final on 2026-12-12',          'exam_added',      0, '2026-11-05 11:00:00');

-- ---------------------------------------------------------------------
-- 12. ACTIVITY LOG
-- ---------------------------------------------------------------------
INSERT INTO activity_log (user_id, action, created_at) VALUES
(1, 'Admin account created',                                   '2026-09-01 09:00:00'),
(2, 'Registered a new account',                                '2026-09-15 10:30:00'),
(2, 'Added course: Database Management System',                '2026-09-15 10:40:00'),
(2, 'Added exam: Database Management System Final',            '2026-11-01 10:00:00'),
(2, 'Completed quiz on ER Modeling',                           '2026-11-02 18:10:00'),
(2, 'Completed quiz on Transactions',                          '2026-11-16 21:40:00'),
(3, 'Registered a new account',                                '2026-09-20 14:15:00'),
(1, 'Added 38 questions to the question bank',                 '2026-10-01 12:00:00');

-- Note: revision_plan is left empty on purpose. It will be filled
-- by the generate_revision_plan() stored procedure.

SET SQL_SAFE_UPDATES = 1;

-- =====================================================================
-- CHECK: row counts for every table
-- =====================================================================
SELECT 'users' AS table_name, COUNT(*) AS rows_count FROM users
UNION ALL SELECT 'courses',        COUNT(*) FROM courses
UNION ALL SELECT 'topics',         COUNT(*) FROM topics
UNION ALL SELECT 'exams',          COUNT(*) FROM exams
UNION ALL SELECT 'questions',      COUNT(*) FROM questions
UNION ALL SELECT 'quiz_attempts',  COUNT(*) FROM quiz_attempts
UNION ALL SELECT 'quiz_answers',   COUNT(*) FROM quiz_answers
UNION ALL SELECT 'topic_stats',    COUNT(*) FROM topic_stats
UNION ALL SELECT 'study_sessions', COUNT(*) FROM study_sessions
UNION ALL SELECT 'bookmarks',      COUNT(*) FROM bookmarks
UNION ALL SELECT 'notifications',  COUNT(*) FROM notifications
UNION ALL SELECT 'activity_log',   COUNT(*) FROM activity_log
UNION ALL SELECT 'revision_plan',  COUNT(*) FROM revision_plan;

-- ---------- 03_views ----------
-- =====================================================================
-- Study Buddy - Exam Prep Planner
-- views.sql : v_upcoming_exams, v_topic_performance, v_weekly_study_hours
-- Run schema.sql and sample_data.sql first.
-- This file can be run more than once (CREATE OR REPLACE VIEW).
-- Every view includes user_id so the backend can filter per student:
--     SELECT * FROM v_upcoming_exams WHERE user_id = ?;
-- =====================================================================

USE study_buddy;

-- ---------------------------------------------------------------------
-- VIEW 1: v_upcoming_exams
-- Future exams with the course, the owner and the days remaining.
-- Exams of soft-deleted courses are hidden.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_upcoming_exams AS
SELECT e.exam_id,
       c.user_id,
       c.course_id,
       c.course_name,
       e.exam_type,
       e.exam_date,
       DATEDIFF(e.exam_date, CURDATE()) AS days_remaining
FROM exams e
JOIN courses c ON c.course_id = e.course_id
WHERE e.exam_date >= CURDATE()
  AND c.is_deleted = 0;

-- ---------------------------------------------------------------------
-- VIEW 2: v_topic_performance
-- One row per active topic with its statistics and a status label:
--   Not attempted : no quiz taken yet
--   Weak          : average score below 50
--   Average       : average score from 50 to 74.99
--   Strong        : average score 75 or more
-- LEFT JOIN keeps brand new topics that have no topic_stats row yet.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_topic_performance AS
SELECT c.user_id,
       c.course_id,
       c.course_name,
       t.topic_id,
       t.topic_name,
       t.difficulty,
       COALESCE(s.avg_score, 0)       AS avg_score,
       COALESCE(s.attempts_count, 0)  AS attempts_count,
       s.last_studied,
       CASE
           WHEN COALESCE(s.attempts_count, 0) = 0 THEN 'Not attempted'
           WHEN s.avg_score < 50                  THEN 'Weak'
           WHEN s.avg_score < 75                  THEN 'Average'
           ELSE 'Strong'
       END AS status
FROM topics t
JOIN courses c          ON c.course_id = t.course_id
LEFT JOIN topic_stats s ON s.topic_id  = t.topic_id
WHERE t.is_deleted = 0
  AND c.is_deleted = 0;

-- ---------------------------------------------------------------------
-- VIEW 3: v_weekly_study_hours
-- Study time per student per week (weeks start on Monday).
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_weekly_study_hours AS
SELECT user_id,
       DATE_SUB(session_date, INTERVAL WEEKDAY(session_date) DAY) AS week_start,
       COUNT(*)                                                   AS sessions,
       SUM(duration_minutes)                                      AS total_minutes,
       ROUND(SUM(duration_minutes) / 60, 2)                       AS study_hours
FROM study_sessions
GROUP BY user_id, week_start;


-- ---------- 04_triggers ----------
-- =====================================================================
-- Study Buddy - Exam Prep Planner
-- triggers.sql : triggers (plus one small helper procedure)
--
-- ORDER OF SCRIPTS:  schema.sql -> sample_data.sql -> views.sql -> triggers.sql
-- If you ever need to reload the sample data, run schema.sql first
-- (it drops the tables and their triggers), then sample_data.sql,
-- then views.sql and triggers.sql again.
--
-- This file can be run more than once (DROP ... IF EXISTS).
-- =====================================================================

USE study_buddy;

DELIMITER $$

-- ---------------------------------------------------------------------
-- HELPER PROCEDURE: refresh_topic_stats
-- Recalculates the average score, attempt count and last-studied date
-- of one topic. Several triggers call it, so the logic lives in one place.
-- last_studied = the latest of: a quiz attempt or a study session.
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS refresh_topic_stats$$
CREATE PROCEDURE refresh_topic_stats(IN p_topic_id INT)
BEGIN
    UPDATE topic_stats
    SET avg_score = COALESCE(
            (SELECT ROUND(AVG(score), 2)
             FROM quiz_attempts
             WHERE topic_id = p_topic_id), 0),
        attempts_count = (SELECT COUNT(*)
                          FROM quiz_attempts
                          WHERE topic_id = p_topic_id),
        last_studied = (SELECT MAX(d)
                        FROM (SELECT DATE(attempted_at) AS d
                              FROM quiz_attempts
                              WHERE topic_id = p_topic_id
                              UNION ALL
                              SELECT session_date
                              FROM study_sessions
                              WHERE topic_id = p_topic_id) AS x)
    WHERE topic_id = p_topic_id;
END$$

-- ---------------------------------------------------------------------
-- TRIGGER 1: block invalid scores (BEFORE INSERT and BEFORE UPDATE)
-- A quiz score must be between 0 and 100.
-- ---------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_attempts_before_insert$$
CREATE TRIGGER trg_attempts_before_insert
BEFORE INSERT ON quiz_attempts
FOR EACH ROW
BEGIN
    IF NEW.score IS NOT NULL AND (NEW.score < 0 OR NEW.score > 100) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Invalid score: a quiz score must be between 0 and 100';
    END IF;
END$$

DROP TRIGGER IF EXISTS trg_attempts_before_update$$
CREATE TRIGGER trg_attempts_before_update
BEFORE UPDATE ON quiz_attempts
FOR EACH ROW
BEGIN
    IF NEW.score IS NOT NULL AND (NEW.score < 0 OR NEW.score > 100) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Invalid score: a quiz score must be between 0 and 100';
    END IF;
END$$

-- ---------------------------------------------------------------------
-- TRIGGER 2: update topic statistics after a quiz attempt
-- Also writes the attempt to the activity log.
-- ---------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_attempts_after_insert$$
CREATE TRIGGER trg_attempts_after_insert
AFTER INSERT ON quiz_attempts
FOR EACH ROW
BEGIN
    CALL refresh_topic_stats(NEW.topic_id);

    INSERT INTO activity_log (user_id, action)
    SELECT NEW.user_id, CONCAT('Completed quiz on ', t.topic_name)
    FROM topics t
    WHERE t.topic_id = NEW.topic_id;
END$$

-- If a score is changed later, the statistics are refreshed again
DROP TRIGGER IF EXISTS trg_attempts_after_update$$
CREATE TRIGGER trg_attempts_after_update
AFTER UPDATE ON quiz_attempts
FOR EACH ROW
BEGIN
    IF NOT (NEW.score <=> OLD.score) THEN
        CALL refresh_topic_stats(NEW.topic_id);
    END IF;
END$$

-- ---------------------------------------------------------------------
-- TRIGGER 3: a study session also counts as "studied" (last_studied)
-- Also writes to the activity log.
-- ---------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_sessions_after_insert$$
CREATE TRIGGER trg_sessions_after_insert
AFTER INSERT ON study_sessions
FOR EACH ROW
BEGIN
    CALL refresh_topic_stats(NEW.topic_id);

    INSERT INTO activity_log (user_id, action)
    SELECT NEW.user_id,
           CONCAT('Logged ', NEW.duration_minutes, ' minutes studying ', t.topic_name)
    FROM topics t
    WHERE t.topic_id = NEW.topic_id;
END$$

-- ---------------------------------------------------------------------
-- TRIGGER 4 (Planner module): reminder when an exam is added
-- Creates a notification for the course owner and logs the action.
-- ---------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_exams_after_insert$$
CREATE TRIGGER trg_exams_after_insert
AFTER INSERT ON exams
FOR EACH ROW
BEGIN
    INSERT INTO notifications (user_id, message, type)
    SELECT c.user_id,
           CONCAT('New exam added: ', c.course_name, ' ', NEW.exam_type,
                  ' on ', NEW.exam_date),
           'exam_added'
    FROM courses c
    WHERE c.course_id = NEW.course_id;

    INSERT INTO activity_log (user_id, action)
    SELECT c.user_id,
           CONCAT('Added exam: ', c.course_name, ' ', NEW.exam_type)
    FROM courses c
    WHERE c.course_id = NEW.course_id;
END$$

-- ---------------------------------------------------------------------
-- TRIGGER 5: every new topic automatically gets a topic_stats row
-- ---------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_topics_after_insert$$
CREATE TRIGGER trg_topics_after_insert
AFTER INSERT ON topics
FOR EACH ROW
BEGIN
    INSERT INTO topic_stats (topic_id) VALUES (NEW.topic_id);
END$$

-- ---------------------------------------------------------------------
-- TRIGGER 6: activity log for courses (added and soft-deleted)
-- ---------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_courses_after_insert$$
CREATE TRIGGER trg_courses_after_insert
AFTER INSERT ON courses
FOR EACH ROW
BEGIN
    INSERT INTO activity_log (user_id, action)
    VALUES (NEW.user_id, CONCAT('Added course: ', NEW.course_name));
END$$

DROP TRIGGER IF EXISTS trg_courses_after_update$$
CREATE TRIGGER trg_courses_after_update
AFTER UPDATE ON courses
FOR EACH ROW
BEGIN
    IF OLD.is_deleted = 0 AND NEW.is_deleted = 1 THEN
        INSERT INTO activity_log (user_id, action)
        VALUES (NEW.user_id, CONCAT('Deleted course: ', NEW.course_name));
    END IF;
END$$

DELIMITER ;

-- Show the triggers that now exist (should list 9)
SHOW TRIGGERS;


-- ---------- 05_procedures ----------
-- =====================================================================
-- Study Buddy - Exam Prep Planner
-- procedures.sql : stored procedures and the quiz transaction
--
-- ORDER OF SCRIPTS:
--   01_schema -> 02_sample_data -> 03_views -> 04_triggers -> 05_procedures -> 06_events -> 07_security
--
-- This file only CREATES the procedures. The tests are in procedures_tests.sql.
--
-- Procedures in this file:
--   1. get_weak_topics(user_id, limit)
--   2. calculate_readiness(user_id, exam_id)
--   3. generate_revision_plan(user_id, exam_id, daily_minutes)   <- Planner module
--   4. save_quiz_attempt(user_id, topic_id, answers_json)        <- uses a transaction
--   5. get_study_streak(user_id)
--
-- This file can be run more than once (DROP ... IF EXISTS).
-- =====================================================================

USE study_buddy;

DELIMITER $$

-- ---------------------------------------------------------------------
-- 1. get_weak_topics
-- The weakest topics of a student (lowest average score first).
-- Only topics with at least one quiz attempt are included.
-- Example: CALL get_weak_topics(2, 5);
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS get_weak_topics$$
CREATE PROCEDURE get_weak_topics(IN p_user_id INT, IN p_limit INT)
BEGIN
    SELECT course_name,
           topic_name,
           difficulty,
           avg_score,
           attempts_count,
           last_studied,
           status
    FROM v_topic_performance
    WHERE user_id = p_user_id
      AND attempts_count > 0
    ORDER BY avg_score ASC, difficulty DESC, topic_name
    LIMIT p_limit;
END$$

-- ---------------------------------------------------------------------
-- 2. calculate_readiness
-- Exam readiness as a percentage.
-- Formula: difficulty-weighted average of the topic scores of the exam's
-- course. Topics never attempted count as 0, so skipping topics lowers
-- readiness. Harder topics count more.
--   Ready (75+), Getting there (50-74.99), Needs work (below 50)
-- Example: CALL calculate_readiness(2, 3);
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS calculate_readiness$$
CREATE PROCEDURE calculate_readiness(IN p_user_id INT, IN p_exam_id INT)
BEGIN
    DECLARE v_found INT DEFAULT 0;

    SELECT COUNT(*) INTO v_found
    FROM exams e
    JOIN courses c ON c.course_id = e.course_id
    WHERE e.exam_id = p_exam_id
      AND c.user_id = p_user_id
      AND c.is_deleted = 0;

    IF v_found = 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Exam not found for this user';
    END IF;

    SELECT x.*,
           CASE
               WHEN x.readiness_pct >= 75 THEN 'Ready'
               WHEN x.readiness_pct >= 50 THEN 'Getting there'
               ELSE 'Needs work'
           END AS readiness_level
    FROM (
        SELECT c.course_name,
               e.exam_type,
               e.exam_date,
               DATEDIFF(e.exam_date, CURDATE())              AS days_remaining,
               COUNT(p.topic_id)                             AS topics_total,
               COALESCE(SUM(p.attempts_count > 0), 0)        AS topics_attempted,
               COALESCE(ROUND(100 * SUM(p.attempts_count > 0)
                              / NULLIF(COUNT(p.topic_id), 0), 2), 0) AS coverage_pct,
               COALESCE(ROUND(SUM(p.avg_score * p.difficulty)
                              / NULLIF(SUM(p.difficulty), 0), 2), 0) AS readiness_pct
        FROM exams e
        JOIN courses c ON c.course_id = e.course_id
        LEFT JOIN v_topic_performance p ON p.course_id = c.course_id
        WHERE e.exam_id = p_exam_id
          AND c.user_id = p_user_id
        GROUP BY e.exam_id, c.course_name, e.exam_type, e.exam_date
    ) AS x;
END$$

-- ---------------------------------------------------------------------
-- 3. generate_revision_plan  (Planner module)
-- Builds a day-by-day plan from today until the day before the exam.
--
-- How it works:
--   * Time is cut into 30-minute slots. Slots per day = daily_minutes / 30.
--   * Closer exams get more time: +1 slot per day if the exam is within
--     7 days, +2 slots per day if it is within 3 days.
--   * Each topic gets a weight = (100 - avg_score) * difficulty + 10,
--     so weak and hard topics get more slots, and every topic still
--     gets some time. Topics never attempted count as 0 (very weak).
--   * Slots are shared out in proportion to the weights, then spread
--     over the days in rounds, so weak topics appear on many days.
--   * The plan covers at most the last 30 days before the exam.
--   * Old 'pending' rows of the same exam are replaced; 'done' and
--     'skipped' rows are kept.
--   * Everything happens inside one transaction (all or nothing).
-- Example: CALL generate_revision_plan(2, 3, 120);
-- Do not call it while another transaction is open (START TRANSACTION
-- inside a procedure commits the open one).
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS generate_revision_plan$$
CREATE PROCEDURE generate_revision_plan(
    IN p_user_id       INT,
    IN p_exam_id       INT,
    IN p_daily_minutes INT
)
BEGIN
    DECLARE v_course_id   INT;
    DECLARE v_course_name VARCHAR(100);
    DECLARE v_exam_type   VARCHAR(30);
    DECLARE v_exam_date   DATE;
    DECLARE v_days_left   INT;
    DECLARE v_start       DATE;
    DECLARE v_plan_days   INT;
    DECLARE v_slots_day   INT;
    DECLARE v_total_slots INT;
    DECLARE v_topics      INT;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    -- Find the exam and check that it belongs to this student
    SELECT e.course_id, c.course_name, e.exam_type, e.exam_date
      INTO v_course_id, v_course_name, v_exam_type, v_exam_date
    FROM exams e
    JOIN courses c ON c.course_id = e.course_id
    WHERE e.exam_id = p_exam_id
      AND c.user_id = p_user_id
      AND c.is_deleted = 0;

    IF v_course_id IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Exam not found for this user';
    END IF;

    SET v_days_left = DATEDIFF(v_exam_date, CURDATE());
    IF v_days_left < 1 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'This exam is today or has already passed';
    END IF;

    SELECT COUNT(*) INTO v_topics
    FROM topics
    WHERE course_id = v_course_id AND is_deleted = 0;

    IF v_topics = 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'This course has no topics to revise';
    END IF;

    -- Plan window: today (or 30 days before the exam) up to the day before the exam
    SET v_start     = GREATEST(CURDATE(), DATE_SUB(v_exam_date, INTERVAL 30 DAY));
    SET v_plan_days = DATEDIFF(v_exam_date, v_start);

    -- Slots per day, with extra time when the exam is close
    SET v_slots_day = GREATEST(1, FLOOR(COALESCE(p_daily_minutes, 120) / 30));
    IF v_days_left <= 3 THEN
        SET v_slots_day = v_slots_day + 2;
    ELSEIF v_days_left <= 7 THEN
        SET v_slots_day = v_slots_day + 1;
    END IF;
    SET v_slots_day   = LEAST(v_slots_day, 16);
    SET v_total_slots = v_plan_days * v_slots_day;

    START TRANSACTION;

    DELETE FROM revision_plan
    WHERE user_id = p_user_id
      AND exam_id = p_exam_id
      AND status  = 'pending';

    INSERT INTO revision_plan
        (user_id, exam_id, topic_id, plan_date, planned_minutes, status)
    WITH RECURSIVE nums AS (
        SELECT 1 AS n
        UNION ALL
        SELECT n + 1 FROM nums WHERE n < v_total_slots
    ),
    w AS (
        SELECT p.topic_id,
               (100 - p.avg_score) * p.difficulty + 10 AS weight
        FROM v_topic_performance p
        WHERE p.user_id = p_user_id
          AND p.course_id = v_course_id
    ),
    cum AS (
        SELECT topic_id,
               weight,
               SUM(weight) OVER (ORDER BY weight DESC, topic_id) AS cum_w,
               SUM(weight) OVER ()                               AS total_w
        FROM w
    ),
    alloc AS (
        SELECT topic_id,
               weight,
               ROUND(cum_w / total_w * v_total_slots)
             - ROUND((cum_w - weight) / total_w * v_total_slots) AS slots
        FROM cum
    ),
    slot_rows AS (
        SELECT a.topic_id, a.weight, n.n AS k
        FROM alloc a
        JOIN nums n ON n.n <= a.slots
    ),
    ordered AS (
        SELECT topic_id,
               (ROW_NUMBER() OVER (ORDER BY k, weight DESC, topic_id) - 1)
                   DIV v_slots_day AS day_no
        FROM slot_rows
    )
    SELECT p_user_id,
           p_exam_id,
           topic_id,
           DATE_ADD(v_start, INTERVAL day_no DAY),
           COUNT(*) * 30,
           'pending'
    FROM ordered
    GROUP BY topic_id, day_no;

    INSERT INTO activity_log (user_id, action)
    VALUES (p_user_id,
            CONCAT('Generated revision plan for ', v_course_name, ' ', v_exam_type));

    COMMIT;

    -- Show the new plan
    SELECT rp.plan_date,
           t.topic_name,
           rp.planned_minutes,
           rp.status
    FROM revision_plan rp
    JOIN topics t ON t.topic_id = rp.topic_id
    WHERE rp.user_id = p_user_id
      AND rp.exam_id = p_exam_id
    ORDER BY rp.plan_date, rp.planned_minutes DESC, t.topic_name;
END$$

-- ---------------------------------------------------------------------
-- 4. save_quiz_attempt  (the quiz TRANSACTION)
-- Saves a whole quiz as one unit: the attempt, every answer, and the
-- final score. If anything fails, ROLLBACK undoes all of it.
-- p_answers is a JSON list, for example:
--   '[{"question_id":10,"selected":"B"},{"question_id":11,"selected":"D"}]'
-- A missing or null "selected" counts as an unanswered (wrong) question.
-- The triggers then update topic_stats and the activity log.
-- Example: see TEST 4 below.
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS save_quiz_attempt$$
CREATE PROCEDURE save_quiz_attempt(
    IN p_user_id  INT,
    IN p_topic_id INT,
    IN p_answers  JSON
)
BEGIN
    DECLARE v_attempt_id INT;
    DECLARE v_owned      INT DEFAULT 0;
    DECLARE v_inserted   INT DEFAULT 0;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    -- The topic must belong to this student
    SELECT COUNT(*) INTO v_owned
    FROM topics t
    JOIN courses c ON c.course_id = t.course_id
    WHERE t.topic_id = p_topic_id
      AND c.user_id  = p_user_id
      AND t.is_deleted = 0
      AND c.is_deleted = 0;

    IF v_owned = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Topic not found for this user';
    END IF;

    IF p_answers IS NULL OR JSON_LENGTH(p_answers) = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'No answers were submitted';
    END IF;

    START TRANSACTION;

    INSERT INTO quiz_attempts (user_id, topic_id)
    VALUES (p_user_id, p_topic_id);

    SET v_attempt_id = LAST_INSERT_ID();

    INSERT INTO quiz_answers (attempt_id, question_id, selected_option, is_correct)
    SELECT v_attempt_id,
           j.question_id,
           UPPER(j.selected),
           COALESCE((j.selected COLLATE utf8mb4_unicode_ci) = q.correct_option, 0)
    FROM JSON_TABLE(p_answers, '$[*]'
             COLUMNS (question_id INT     PATH '$.question_id',
                      selected    CHAR(1) PATH '$.selected')) AS j
    JOIN questions q
      ON q.question_id = j.question_id
     AND q.topic_id    = p_topic_id;

    SET v_inserted = ROW_COUNT();

    -- Every submitted answer must match a question of this topic
    IF v_inserted <> JSON_LENGTH(p_answers) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Some answers do not belong to this topic';
    END IF;

    -- Final score = percentage of correct answers
    UPDATE quiz_attempts
    SET score = (SELECT ROUND(100 * SUM(is_correct) / COUNT(*), 2)
                 FROM quiz_answers
                 WHERE attempt_id = v_attempt_id)
    WHERE attempt_id = v_attempt_id;

    COMMIT;

    -- Result for the student
    SELECT a.attempt_id,
           a.score,
           (SELECT SUM(is_correct) FROM quiz_answers WHERE attempt_id = a.attempt_id) AS correct_answers,
           (SELECT COUNT(*)        FROM quiz_answers WHERE attempt_id = a.attempt_id) AS total_questions
    FROM quiz_attempts a
    WHERE a.attempt_id = v_attempt_id;
END$$

-- ---------------------------------------------------------------------
-- 5. get_study_streak
-- Current streak = consecutive days studied, ending today or yesterday
-- (0 if the student missed more than a day). Also gives the longest streak.
-- Example: CALL get_study_streak(2);
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS get_study_streak$$
CREATE PROCEDURE get_study_streak(IN p_user_id INT)
BEGIN
    WITH days AS (
        SELECT DISTINCT session_date AS d
        FROM study_sessions
        WHERE user_id = p_user_id
    ),
    grp AS (
        SELECT d,
               DATE_SUB(d, INTERVAL ROW_NUMBER() OVER (ORDER BY d) DAY) AS grp_key
        FROM days
    ),
    streaks AS (
        SELECT MIN(d) AS start_date, MAX(d) AS end_date, COUNT(*) AS len
        FROM grp
        GROUP BY grp_key
    )
    SELECT COALESCE(MAX(CASE WHEN end_date >= DATE_SUB(CURDATE(), INTERVAL 1 DAY)
                             THEN len END), 0) AS current_streak,
           COALESCE(MAX(len), 0)                AS longest_streak,
           MAX(end_date)                        AS last_study_date
    FROM streaks;
END$$

DELIMITER ;

-- Show the procedures that now exist (should list 6 including refresh_topic_stats)
SHOW PROCEDURE STATUS WHERE Db = 'study_buddy';

-- ---------- 06_events ----------
-- =====================================================================
-- Study Buddy - Exam Prep Planner
-- 06_events.sql : automatic reminders (Planner module)
--   send_exam_reminders(OUT created)  : exams that are 1, 3 or 7 days away
--   send_topic_reminders(OUT created) : topics not studied for 5+ days
--                                       (only courses that still have an exam)
--   ev_daily_reminders                : MySQL event that runs both every day at 08:00
-- Triggers only react to data changes, so date-based reminders need an
-- EVENT. Duplicates are never created twice on the same day.
-- This file can be run more than once.
-- =====================================================================

USE study_buddy;

-- The event scheduler must be ON for events to run
SET GLOBAL event_scheduler = ON;

DELIMITER $$

DROP PROCEDURE IF EXISTS send_exam_reminders$$
CREATE PROCEDURE send_exam_reminders(OUT p_created INT)
BEGIN
    INSERT INTO notifications (user_id, message, type)
    SELECT x.user_id, x.msg, 'exam_reminder'
    FROM (
        SELECT c.user_id,
               CONCAT(c.course_name, ' ', e.exam_type, ' is in ',
                      DATEDIFF(e.exam_date, CURDATE()),
                      IF(DATEDIFF(e.exam_date, CURDATE()) = 1, ' day', ' days'),
                      '. Time to revise!') AS msg
        FROM exams e
        JOIN courses c ON c.course_id = e.course_id
        WHERE c.is_deleted = 0
          AND DATEDIFF(e.exam_date, CURDATE()) IN (1, 3, 7)
    ) AS x
    WHERE NOT EXISTS (SELECT 1
                      FROM notifications n
                      WHERE n.user_id = x.user_id
                        AND n.type = 'exam_reminder'
                        AND n.message = x.msg
                        AND DATE(n.created_at) = CURDATE());
    SET p_created = ROW_COUNT();
END$$

DROP PROCEDURE IF EXISTS send_topic_reminders$$
CREATE PROCEDURE send_topic_reminders(OUT p_created INT)
BEGIN
    INSERT INTO notifications (user_id, message, type)
    SELECT x.user_id, x.msg, 'topic_reminder'
    FROM (
        SELECT c.user_id,
               t.topic_name,
               CONCAT('You have not studied ', t.topic_name, ' for ',
                      DATEDIFF(CURDATE(), s.last_studied), ' days.') AS msg
        FROM topics t
        JOIN courses c     ON c.course_id = t.course_id
        JOIN topic_stats s ON s.topic_id  = t.topic_id
        WHERE t.is_deleted = 0
          AND c.is_deleted = 0
          AND s.last_studied IS NOT NULL
          AND s.last_studied < DATE_SUB(CURDATE(), INTERVAL 5 DAY)
          AND EXISTS (SELECT 1 FROM exams e
                      WHERE e.course_id = c.course_id
                        AND e.exam_date >= CURDATE())
    ) AS x
    WHERE NOT EXISTS (SELECT 1
                      FROM notifications n
                      WHERE n.user_id = x.user_id
                        AND n.type = 'topic_reminder'
                        AND n.message LIKE CONCAT('You have not studied ', x.topic_name, ' for %')
                        AND DATE(n.created_at) = CURDATE());
    SET p_created = ROW_COUNT();
END$$

DROP EVENT IF EXISTS ev_daily_reminders$$
CREATE EVENT ev_daily_reminders
ON SCHEDULE EVERY 1 DAY
STARTS (TIMESTAMP(CURRENT_DATE) + INTERVAL 1 DAY + INTERVAL 8 HOUR)
DO
BEGIN
    CALL send_exam_reminders(@exam_reminders);
    CALL send_topic_reminders(@topic_reminders);
END$$

DELIMITER ;

SHOW EVENTS FROM study_buddy;


-- ---------- 07_security ----------
-- =====================================================================
-- Study Buddy - Exam Prep Planner
-- 07_security.sql : MySQL users, roles and privileges
-- Principle: each account gets only what it needs.
--   studybuddy_student : used by the backend for normal student actions
--   studybuddy_admin   : used by the backend for the admin panel
-- Passwords below are for development. CHANGE them before real use and
-- put them in the backend's .env file (never in the code).
-- Triggers and procedures run with the owner's rights, so a student can
-- still save a quiz or generate a plan without direct table access.
-- Run this file as the MySQL root user. It can be run more than once.
-- =====================================================================

USE study_buddy;

DROP USER IF EXISTS 'studybuddy_student'@'localhost';
DROP USER IF EXISTS 'studybuddy_admin'@'localhost';
DROP ROLE IF EXISTS 'sb_student_role', 'sb_admin_role';

CREATE ROLE 'sb_student_role', 'sb_admin_role';

-- ---------------------------------------------------------------------
-- STUDENT ROLE
-- ---------------------------------------------------------------------
-- Read everything (tables and views)
GRANT SELECT ON study_buddy.* TO 'sb_student_role';

-- Register and edit own profile. Column-level rights: a student can never
-- set their own role to admin.
GRANT INSERT (full_name, email, password_hash) ON study_buddy.users TO 'sb_student_role';
GRANT UPDATE (full_name, password_hash)        ON study_buddy.users TO 'sb_student_role';

-- Planner data (courses and topics are removed with soft delete = UPDATE)
GRANT INSERT, UPDATE         ON study_buddy.courses TO 'sb_student_role';
GRANT INSERT, UPDATE         ON study_buddy.topics  TO 'sb_student_role';
GRANT INSERT, UPDATE, DELETE ON study_buddy.exams   TO 'sb_student_role';

-- Study log, bookmarks, notifications, plan status
GRANT INSERT                 ON study_buddy.study_sessions TO 'sb_student_role';
GRANT INSERT, DELETE         ON study_buddy.bookmarks      TO 'sb_student_role';
GRANT UPDATE (is_read)       ON study_buddy.notifications  TO 'sb_student_role';
GRANT DELETE                 ON study_buddy.notifications  TO 'sb_student_role';
GRANT UPDATE (status)        ON study_buddy.revision_plan  TO 'sb_student_role';

-- Quizzes, plans and statistics only through the stored procedures
GRANT EXECUTE ON PROCEDURE study_buddy.save_quiz_attempt      TO 'sb_student_role';
GRANT EXECUTE ON PROCEDURE study_buddy.generate_revision_plan TO 'sb_student_role';
GRANT EXECUTE ON PROCEDURE study_buddy.calculate_readiness    TO 'sb_student_role';
GRANT EXECUTE ON PROCEDURE study_buddy.get_weak_topics        TO 'sb_student_role';
GRANT EXECUTE ON PROCEDURE study_buddy.get_study_streak       TO 'sb_student_role';

-- activity_log, topic_stats, quiz_attempts and quiz_answers: read only
-- (the triggers and procedures write them).

-- ---------------------------------------------------------------------
-- ADMIN ROLE = everything a student can do, plus:
-- ---------------------------------------------------------------------
GRANT 'sb_student_role' TO 'sb_admin_role';
GRANT INSERT, UPDATE, DELETE ON study_buddy.questions TO 'sb_admin_role';
GRANT UPDATE (role), DELETE  ON study_buddy.users     TO 'sb_admin_role';

-- ---------------------------------------------------------------------
-- ACCOUNTS
-- ---------------------------------------------------------------------
-- Replace placeholder passwords before installation.
-- Use matching passwords in backend/.env.
-- Never commit actual credentials to GitHub.

CREATE USER 'studybuddy_student'@'localhost'
IDENTIFIED BY 'CHANGE_ME_STUDENT_PASSWORD';

CREATE USER 'studybuddy_admin'@'localhost'
IDENTIFIED BY 'CHANGE_ME_ADMIN_PASSWORD';

GRANT 'sb_student_role' TO 'studybuddy_student'@'localhost';
GRANT 'sb_admin_role'   TO 'studybuddy_admin'@'localhost';

SET DEFAULT ROLE 'sb_student_role' TO 'studybuddy_student'@'localhost';
SET DEFAULT ROLE 'sb_admin_role'   TO 'studybuddy_admin'@'localhost';

-- CHECK: show what each account can do
SHOW GRANTS FOR 'sb_student_role';
SHOW GRANTS FOR 'sb_admin_role';


