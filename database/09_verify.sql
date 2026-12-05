-- Study Buddy: run this after installing to check that everything exists.
USE study_buddy;
SELECT 'tables'     AS object, COUNT(*) AS found, 13 AS expected FROM information_schema.tables   WHERE table_schema = 'study_buddy' AND table_type = 'BASE TABLE'
UNION ALL SELECT 'views',      COUNT(*), 3 FROM information_schema.views    WHERE table_schema = 'study_buddy'
UNION ALL SELECT 'triggers',   COUNT(*), 9 FROM information_schema.triggers WHERE trigger_schema = 'study_buddy'
UNION ALL SELECT 'procedures', COUNT(*), 8 FROM information_schema.routines WHERE routine_schema = 'study_buddy' AND routine_type = 'PROCEDURE'
UNION ALL SELECT 'events',     COUNT(*), 1 FROM information_schema.events   WHERE event_schema = 'study_buddy'
UNION ALL SELECT 'users rows',          COUNT(*), 3  FROM users
UNION ALL SELECT 'courses rows',        COUNT(*), 5  FROM courses
UNION ALL SELECT 'topics rows',         COUNT(*), 23 FROM topics
UNION ALL SELECT 'exams rows',          COUNT(*), 7  FROM exams
UNION ALL SELECT 'questions rows',      COUNT(*), 38 FROM questions
UNION ALL SELECT 'quiz_attempts rows',  COUNT(*), 19 FROM quiz_attempts
UNION ALL SELECT 'quiz_answers rows',   COUNT(*), 47 FROM quiz_answers
UNION ALL SELECT 'topic_stats rows',    COUNT(*), 23 FROM topic_stats
UNION ALL SELECT 'study_sessions rows', COUNT(*), 17 FROM study_sessions
UNION ALL SELECT 'bookmarks rows',      COUNT(*), 5  FROM bookmarks
UNION ALL SELECT 'notifications rows',  COUNT(*), 5  FROM notifications
UNION ALL SELECT 'activity_log rows',   COUNT(*), 8  FROM activity_log
UNION ALL SELECT 'revision_plan rows',  COUNT(*), 0  FROM revision_plan;
