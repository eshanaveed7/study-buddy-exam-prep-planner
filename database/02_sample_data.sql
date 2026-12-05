-- =====================================================================
-- WARNING: DEVELOPMENT AND DEMONSTRATION ONLY.
-- Running this script deletes all existing records
-- from the study_buddy database.
-- Do not execute against a live database.
-- Study Buddy - Exam Prep Planner
-- sample_data.sql : inserts realistic test data into all tables
-- Run schema.sql FIRST, then run this file.
--
-- Demo accounts for local testing only.
-- Passwords are stored as bcrypt hashes.
--
-- admin@example.com    / Admin@123
-- student1@example.com / Student@123
-- student2@example.com / Student@123
--
-- WARNING:
-- These are public demonstration credentials.
-- Do not use these accounts in production.
-- Remove or change demo credentials before deployment.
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
