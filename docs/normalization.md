# Normalization to 3NF (for the report)

## Starting point: one big table (unnormalized)
Imagine all the data in a single sheet:

| student | email | course | topic | difficulty | exam_type | exam_date | quiz_score | study_minutes |
|---|---|---|---|---|---|---|---|---|

Problems: the student's name and email repeat on every row (update anomaly), a course
cannot exist without a topic or exam (insertion anomaly), deleting the last quiz of a topic
loses the topic (deletion anomaly), and one cell would need many scores or many exam dates.

## First Normal Form (1NF): atomic values, no repeating groups
- Every column holds one value. Repeating quiz scores became rows of **quiz_attempts**; the
  answers of an attempt became rows of **quiz_answers**; study times became rows of **study_sessions**.
- Every table has a primary key (for example `quiz_attempts.attempt_id`; `bookmarks` uses the
  composite key `(user_id, question_id)`).

## Second Normal Form (2NF): no partial dependency on part of a composite key
- Only **bookmarks** has a composite key. It has no other columns, so nothing depends on
  part of the key. All other tables use a single-column key, so 2NF holds automatically.
- Student facts moved to **users**, course facts to **courses**, topic facts to **topics**:
  each fact depends on the whole key of its own table.

## Third Normal Form (3NF): no transitive dependency
A non-key column must depend only on the key, not on another non-key column.
- `topics` stores `course_id`, not `course_name` (course_name depends on course_id, not topic_id).
- `exams` stores `course_id`, not the course name or the owner. The owner is reached through
  `courses.user_id`.
- `quiz_answers` stores `question_id`, not the question text or the correct option. They are
  read from `questions` through the foreign key.
- `revision_plan` stores `exam_id` and `topic_id` only; names come from joins.

## Deliberate, documented exceptions
- `topic_stats` (avg_score, attempts_count, last_studied) holds **derived data**. It could be
  calculated from `quiz_attempts` and `study_sessions`, but it is stored to make dashboards and
  the revision plan fast. It is kept correct by the triggers and by `refresh_topic_stats()`.
- `quiz_answers.is_correct` and `quiz_attempts.score` are also derived. They are stored so a
  past quiz stays reviewable even if a question is edited later.

## Result
13 tables, all in 3NF, joined by 18 foreign keys (see `er_diagram.dbml`).
