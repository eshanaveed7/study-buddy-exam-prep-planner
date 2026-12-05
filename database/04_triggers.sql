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

-- ##### TESTS BELOW (not part of the full install) #####
-- =====================================================================
-- TEST QUERIES
-- Run each test on its own. Click inside it, or select the whole
-- block, and run it. Tests 2-4 end with ROLLBACK, so no data changes.
-- =====================================================================

-- TEST 1: invalid score is blocked.
-- EXPECTED: a RED error "Invalid score: a quiz score must be between 0 and 100"
-- (the error is the proof that the trigger works - take a screenshot)
INSERT INTO quiz_attempts (user_id, topic_id, score) VALUES (2, 1, 150);

-- TEST 2: a new quiz updates topic_stats automatically.
-- Select this whole block and run it together.
START TRANSACTION;

SELECT t.topic_name, s.avg_score, s.attempts_count, s.last_studied
FROM topic_stats s JOIN topics t ON t.topic_id = s.topic_id
WHERE s.topic_id = 6;                       -- BEFORE: 33.33, 2 attempts, 2026-11-14

INSERT INTO quiz_attempts (user_id, topic_id, score, attempted_at)
VALUES (2, 6, 100, NOW());

SELECT t.topic_name, s.avg_score, s.attempts_count, s.last_studied
FROM topic_stats s JOIN topics t ON t.topic_id = s.topic_id
WHERE s.topic_id = 6;                       -- AFTER: 55.55, 3 attempts, today's date

ROLLBACK;

-- TEST 3: adding an exam creates a notification and a log entry.
START TRANSACTION;

INSERT INTO exams (course_id, exam_type, exam_date)
VALUES (3, 'Quiz', '2026-12-01');

SELECT notification_id, user_id, message, type, is_read
FROM notifications
ORDER BY notification_id DESC
LIMIT 1;

SELECT log_id, user_id, action
FROM activity_log
ORDER BY log_id DESC
LIMIT 2;

ROLLBACK;

-- TEST 4: adding a topic creates its topic_stats row, and the view shows it.
START TRANSACTION;

INSERT INTO topics (course_id, topic_name, difficulty)
VALUES (1, 'Backup and Recovery', 2);

SELECT s.*
FROM topic_stats s
JOIN topics t ON t.topic_id = s.topic_id
WHERE t.topic_name = 'Backup and Recovery';

SELECT topic_name, avg_score, attempts_count, status
FROM v_topic_performance
WHERE topic_name = 'Backup and Recovery';   -- status: Not attempted

ROLLBACK;
