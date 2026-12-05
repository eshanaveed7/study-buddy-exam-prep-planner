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

-- ##### TESTS BELOW (not part of the full install) #####
-- =====================================================================
-- TEST QUERIES (click inside one query and press Ctrl+Enter)
-- =====================================================================

-- Upcoming exams for Demo Student One, nearest first
SELECT * FROM v_upcoming_exams
WHERE user_id = 2
ORDER BY exam_date;

-- Topic performance for the DBMS course, weakest first
SELECT topic_name, avg_score, attempts_count, last_studied, status
FROM v_topic_performance
WHERE user_id = 2 AND course_id = 1
ORDER BY avg_score;

-- Only the weak topics across all of Demo Student One's courses
SELECT course_name, topic_name, avg_score
FROM v_topic_performance
WHERE user_id = 2 AND status = 'Weak'
ORDER BY avg_score;

-- Weekly study hours for Demo Student One
SELECT * FROM v_weekly_study_hours
WHERE user_id = 2
ORDER BY week_start;

-- A view can be joined like a table: exams plus how many topics are weak
SELECT u.course_name,
       u.exam_type,
       u.days_remaining,
       SUM(p.status = 'Weak') AS weak_topics
FROM v_upcoming_exams u
JOIN v_topic_performance p ON p.course_id = u.course_id
WHERE u.user_id = 2
GROUP BY u.exam_id, u.course_name, u.exam_type, u.days_remaining
ORDER BY u.days_remaining;
