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
