-- =====================================================================
-- Study Buddy - Exam Prep Planner
-- queries.sql : example queries (JOIN, GROUP BY, HAVING, subquery, CTE)
-- Run schema.sql and sample_data.sql first.
--
-- HOW TO RUN: click inside ONE query and press Ctrl+Enter.
-- That runs only that query. Take a screenshot of each result
-- for your report. (User 2 = Demo Student One, the main test student.)
-- =====================================================================

USE study_buddy;

-- =====================================================================
-- SECTION A: BASIC SELECT AND FILTERING
-- =====================================================================

-- A1. Demo Student One's active (not soft-deleted) courses
SELECT course_id, course_name, course_code
FROM courses
WHERE user_id = 2 AND is_deleted = 0
ORDER BY course_name;

-- A2. All hard topics (difficulty 3)
SELECT topic_id, topic_name, difficulty
FROM topics
WHERE difficulty = 3 AND is_deleted = 0
ORDER BY topic_name;

-- =====================================================================
-- SECTION B: JOINS
-- =====================================================================

-- B1. INNER JOIN: each course with its topics
SELECT c.course_name, t.topic_name, t.difficulty
FROM courses c
INNER JOIN topics t ON t.course_id = c.course_id
WHERE c.user_id = 2 AND c.is_deleted = 0 AND t.is_deleted = 0
ORDER BY c.course_name, t.topic_name;

-- B2. LEFT JOIN: topics Demo Student One has NEVER taken a quiz on
SELECT c.course_name, t.topic_name
FROM topics t
JOIN courses c ON c.course_id = t.course_id
LEFT JOIN quiz_attempts a
       ON a.topic_id = t.topic_id AND a.user_id = c.user_id
WHERE c.user_id = 2 AND a.attempt_id IS NULL
ORDER BY c.course_name, t.topic_name;

-- B3. Three-table JOIN: upcoming exams with days remaining
SELECT u.full_name,
       c.course_name,
       e.exam_type,
       e.exam_date,
       DATEDIFF(e.exam_date, CURDATE()) AS days_remaining
FROM exams e
JOIN courses c ON c.course_id = e.course_id
JOIN users   u ON u.user_id   = c.user_id
WHERE e.exam_date >= CURDATE() AND c.is_deleted = 0
ORDER BY e.exam_date;

-- B4. Quiz history for Demo Student One (attempt -> topic -> course)
SELECT a.attempted_at, c.course_name, t.topic_name, a.score
FROM quiz_attempts a
JOIN topics  t ON t.topic_id  = a.topic_id
JOIN courses c ON c.course_id = t.course_id
WHERE a.user_id = 2
ORDER BY a.attempted_at DESC;

-- =====================================================================
-- SECTION C: AGGREGATES, GROUP BY, HAVING
-- =====================================================================

-- C1. Number of attempts and average score per course
SELECT c.course_name,
       COUNT(a.attempt_id)    AS attempts,
       ROUND(AVG(a.score), 2) AS avg_score
FROM courses c
JOIN topics t        ON t.course_id = c.course_id
JOIN quiz_attempts a ON a.topic_id  = t.topic_id
WHERE c.user_id = 2
GROUP BY c.course_id, c.course_name
ORDER BY avg_score;

-- C2. Topics with more than 60 minutes of total study time (HAVING)
SELECT t.topic_name,
       SUM(s.duration_minutes) AS total_minutes,
       COUNT(*)                AS sessions
FROM study_sessions s
JOIN topics t ON t.topic_id = s.topic_id
WHERE s.user_id = 2
GROUP BY t.topic_id, t.topic_name
HAVING SUM(s.duration_minutes) > 60
ORDER BY total_minutes DESC;

-- C3. Courses that have more than 5 topics (HAVING with COUNT)
SELECT c.course_name, COUNT(t.topic_id) AS topic_count
FROM courses c
JOIN topics t ON t.course_id = c.course_id
WHERE t.is_deleted = 0
GROUP BY c.course_id, c.course_name
HAVING COUNT(t.topic_id) > 5;

-- C4. Study hours per week (this is the idea behind v_weekly_study_hours)
SELECT YEARWEEK(session_date, 1)             AS year_week,
       MIN(session_date)                     AS first_session,
       ROUND(SUM(duration_minutes) / 60, 2)  AS study_hours
FROM study_sessions
WHERE user_id = 2
GROUP BY YEARWEEK(session_date, 1)
ORDER BY year_week;

-- =====================================================================
-- SECTION D: SUBQUERIES
-- =====================================================================

-- D1. Topics scoring below the overall average (subquery in WHERE)
SELECT t.topic_name, s.avg_score
FROM topic_stats s
JOIN topics  t ON t.topic_id  = s.topic_id
JOIN courses c ON c.course_id = t.course_id
WHERE c.user_id = 2
  AND s.attempts_count > 0
  AND s.avg_score < (SELECT AVG(avg_score)
                     FROM topic_stats
                     WHERE attempts_count > 0)
ORDER BY s.avg_score;

-- D2. Courses with an exam in the next 14 days (subquery with IN)
SELECT course_id, course_name
FROM courses
WHERE user_id = 2
  AND course_id IN (SELECT course_id
                    FROM exams
                    WHERE exam_date BETWEEN CURDATE()
                          AND DATE_ADD(CURDATE(), INTERVAL 14 DAY));

-- D3. Topics with NO study session at all (NOT EXISTS)
SELECT c.course_name, t.topic_name
FROM topics t
JOIN courses c ON c.course_id = t.course_id
WHERE c.user_id = 2
  AND NOT EXISTS (SELECT 1
                  FROM study_sessions s
                  WHERE s.topic_id = t.topic_id AND s.user_id = 2)
ORDER BY c.course_name, t.topic_name;

-- =====================================================================
-- SECTION E: CTEs (WITH clause)
-- =====================================================================

-- E1. Weakest topic in each course (CTE + ROW_NUMBER window function)
WITH ranked AS (
    SELECT c.course_name,
           t.topic_name,
           s.avg_score,
           ROW_NUMBER() OVER (PARTITION BY c.course_id
                              ORDER BY s.avg_score, t.topic_name) AS rn
    FROM topic_stats s
    JOIN topics  t ON t.topic_id  = s.topic_id
    JOIN courses c ON c.course_id = t.course_id
    WHERE c.user_id = 2
      AND s.attempts_count > 0
      AND t.is_deleted = 0
)
SELECT course_name, topic_name, avg_score
FROM ranked
WHERE rn = 1;

-- E2. Score versus study time: two CTEs joined together
WITH study AS (
    SELECT topic_id, SUM(duration_minutes) AS minutes
    FROM study_sessions
    WHERE user_id = 2
    GROUP BY topic_id
),
perf AS (
    SELECT topic_id, avg_score
    FROM topic_stats
    WHERE attempts_count > 0
)
SELECT t.topic_name,
       p.avg_score,
       COALESCE(s.minutes, 0) AS study_minutes
FROM perf p
JOIN topics  t ON t.topic_id  = p.topic_id
JOIN courses c ON c.course_id = t.course_id
LEFT JOIN study s ON s.topic_id = p.topic_id
WHERE c.user_id = 2
ORDER BY p.avg_score;

-- =====================================================================
-- SECTION F: INSERT, UPDATE, SOFT DELETE (inside a transaction)
-- Select this WHOLE block and run it together (Ctrl+Shift+Enter).
-- It ends with ROLLBACK, so your data is left unchanged.
-- =====================================================================
START TRANSACTION;

-- F1. INSERT a new course
INSERT INTO courses (user_id, course_name, course_code)
VALUES (2, 'Web Programming', 'IT-311');

-- F2. UPDATE a course code
UPDATE courses SET course_code = 'CS-301A' WHERE course_id = 1;

-- F3. Soft delete: hide a course without removing its rows
UPDATE courses SET is_deleted = 1 WHERE course_id = 4;

-- Look at the result of the changes (course 4 is now hidden)
SELECT course_id, course_name, course_code, is_deleted
FROM courses
WHERE user_id = 2 AND is_deleted = 0;

-- Undo everything above
ROLLBACK;

-- Confirm the original data is back (4 courses, original codes)
SELECT course_id, course_name, course_code, is_deleted
FROM courses
WHERE user_id = 2;

-- =====================================================================
-- SECTION G: INDEX CHECK
-- EXPLAIN shows which index MySQL uses for a query.
-- (Very small tables may ignore other indexes, so we test the
--  unique index on email, which MySQL always uses.)
-- =====================================================================
EXPLAIN SELECT * FROM users WHERE email = 'student1@example.com';
