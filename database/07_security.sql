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
CREATE USER 'studybuddy_student'@'localhost'
IDENTIFIED BY 'CHANGE_ME_STUDENT_PASSWORD';

CREATE USER 'studybuddy_admin'@'localhost'
IDENTIFIED BY 'CHANGE_ME_ADMIN_PASSWORD';

-- Replace the placeholder passwords with your own
-- strong passwords before executing this script.
-- Configure the same passwords in backend/.env.
-- Never commit actual credentials to GitHub.

GRANT 'sb_student_role' TO 'studybuddy_student'@'localhost';
GRANT 'sb_admin_role'   TO 'studybuddy_admin'@'localhost';

SET DEFAULT ROLE 'sb_student_role' TO 'studybuddy_student'@'localhost';
SET DEFAULT ROLE 'sb_admin_role'   TO 'studybuddy_admin'@'localhost';

-- CHECK: show what each account can do
SHOW GRANTS FOR 'sb_student_role';
SHOW GRANTS FOR 'sb_admin_role';

-- ##### TESTS BELOW (not part of the full install) #####
-- Open a NEW connection in Workbench:
-- Username: studybuddy_student
-- Password: Your configured student database password
--
--   USE study_buddy;
--   SELECT * FROM v_upcoming_exams WHERE user_id = 2;     -- works
--   CALL get_weak_topics(2, 3);                           -- works
--   DELETE FROM users WHERE user_id = 3;                  -- ERROR 1142: denied
--   UPDATE users SET role = 'admin' WHERE user_id = 2;    -- ERROR 1143: denied
--   INSERT INTO quiz_attempts (user_id, topic_id, score) VALUES (2, 1, 100);  -- ERROR 1142: denied
--
-- Then log in as studybuddy_admin and run:
--   INSERT INTO questions (topic_id, question_text, option_a, option_b, correct_option)
--   VALUES (1, 'Test question?', 'Yes', 'No', 'A');       -- works (admins manage questions)
--   DELETE FROM questions WHERE question_text = 'Test question?' LIMIT 1;
