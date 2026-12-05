-- =====================================================================
-- Study Buddy - Exam Prep Planner
-- procedures_tests.sql : test calls for the stored procedures
-- Run procedures.sql FIRST (it creates the procedures).
-- Click inside ONE statement and press Ctrl+Enter to run it.
-- Several results appear as tabs (Result 1, Result 2 ...) at the bottom.
-- Numbers that depend on today's date are explained in the comments.
-- =====================================================================

USE study_buddy;

-- TEST 1: weakest 3 topics of Demo Student One
-- EXPECTED: Software Testing 0.00, Triggers and Procedures 33.33, Transactions 44.44
CALL get_weak_topics(2, 3);

-- TEST 2: exam readiness (difficulty-weighted average of topic scores)
-- EXPECTED: DBMS Final = 57.69 "Getting there", 6 of 6 topics attempted
CALL calculate_readiness(2, 3);
-- EXPECTED: Data Structures Final = 61.11 "Getting there", 4 of 5 topics attempted
CALL calculate_readiness(2, 4);

-- TEST 3: revision plan for the DBMS Final, 120 minutes per day
-- EXPECTED: one row per day and topic, from today until the day before 10 Dec
CALL generate_revision_plan(2, 3, 120);

-- Summary of that plan: weak topics get the most minutes.
-- EXPECTED: total minutes = days until the exam x 120 (up to 30 days)
SELECT t.topic_name,
       SUM(rp.planned_minutes)       AS total_minutes,
       COUNT(DISTINCT rp.plan_date)  AS days_studied
FROM revision_plan rp
JOIN topics t ON t.topic_id = rp.topic_id
WHERE rp.user_id = 2 AND rp.exam_id = 3
GROUP BY t.topic_id, t.topic_name
ORDER BY total_minutes DESC;

-- TEST 3b: a CLOSER exam gets more time per day.
-- Select these 4 statements together and run them (Ctrl+Shift+Enter).
-- A temporary exam 5 days away is created, planned, then removed.
INSERT INTO exams (course_id, exam_type, exam_date)
VALUES (3, 'Practice Quiz', DATE_ADD(CURDATE(), INTERVAL 5 DAY));
SET @tmp_exam = LAST_INSERT_ID();
CALL generate_revision_plan(2, @tmp_exam, 120);
SELECT COUNT(DISTINCT plan_date)                               AS days,
       SUM(planned_minutes)                                    AS total_minutes,
       ROUND(SUM(planned_minutes) / COUNT(DISTINCT plan_date)) AS minutes_per_day
FROM revision_plan
WHERE exam_id = @tmp_exam;
-- EXPECTED: 5 days, 750 minutes, 150 minutes per day (120 + 30 extra, exam within 7 days)

-- Clean up the temporary exam (its plan rows are deleted automatically)
DELETE FROM exams WHERE exam_id = @tmp_exam;
DELETE FROM notifications WHERE message LIKE '%Practice Quiz%' LIMIT 1;

-- TEST 4: save a quiz as one transaction (Transactions topic, 3 answers)
-- EXPECTED: one row with score 100.00, 3 correct of 3. This saves a real
-- attempt, so the Transactions average changes from 44.44 to 58.33.
CALL save_quiz_attempt(2, 4,
    '[{"question_id":10,"selected":"B"},{"question_id":11,"selected":"D"},{"question_id":12,"selected":"A"}]');

-- TEST 5: the transaction rolls back when an answer is invalid.
-- EXPECTED: a RED error "Some answers do not belong to this topic".
-- (question 1 belongs to a different topic). Nothing is saved - screenshot it.
CALL save_quiz_attempt(2, 4, '[{"question_id":1,"selected":"A"}]');

-- TEST 6: study streak
-- EXPECTED: longest_streak = 9 and last_study_date = 2026-11-17.
-- current_streak is 9 only if you run this on 18 or 19 Nov; after that it
-- is 0, because Demo Student One has not studied for more than a day.
CALL get_study_streak(2);

-- OPTIONAL CLEANUP after TEST 4 (removes the test attempt, restores the stats).
-- Replace 20 with the attempt_id that TEST 4 showed you, then run both lines:
-- DELETE FROM quiz_attempts WHERE attempt_id = 20;
-- CALL refresh_topic_stats(4);
