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
