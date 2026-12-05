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

-- ##### TESTS BELOW (not part of the full install) #####

-- CHECK: the scheduler is ON
SHOW VARIABLES LIKE 'event_scheduler';

-- TEST A: exam reminder. Select these statements together (Ctrl+Shift+Enter).
-- A temporary exam 3 days away is created, the reminder runs, then it is removed.
INSERT INTO exams (course_id, exam_type, exam_date)
VALUES (3, 'Practice Quiz', DATE_ADD(CURDATE(), INTERVAL 3 DAY));
SET @tmp_exam = LAST_INSERT_ID();
CALL send_exam_reminders(@n);
SELECT @n AS reminders_created;                  -- EXPECTED: 1
SELECT message, type FROM notifications
WHERE type = 'exam_reminder' ORDER BY notification_id DESC LIMIT 1;
-- EXPECTED: Software Engineering Practice Quiz is in 3 days. Time to revise!
CALL send_exam_reminders(@n);
SELECT @n AS second_run_creates_nothing;         -- EXPECTED: 0 (no duplicates)
-- Clean up
DELETE FROM exams WHERE exam_id = @tmp_exam;
DELETE FROM notifications WHERE message LIKE '%Practice Quiz%' LIMIT 10;

-- TEST B: topic reminders (topics not studied for 5+ days before an exam)
CALL send_topic_reminders(@m);
SELECT @m AS reminders_created;                  -- EXPECTED: 13 on 29 Nov 2026 (varies with the date)
SELECT user_id, message FROM notifications
WHERE type = 'topic_reminder' ORDER BY notification_id DESC LIMIT 5;
-- Clean up the test reminders (optional)
-- DELETE FROM notifications WHERE type = 'topic_reminder' AND DATE(created_at) = CURDATE() LIMIT 1000;
