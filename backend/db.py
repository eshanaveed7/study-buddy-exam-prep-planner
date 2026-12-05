"""Database access. Two MySQL accounts are used:
   'student' for normal requests, 'admin' only for admin routes.
   Every query uses %s placeholders (parameterised queries), so user input
   can never change the SQL itself."""
import time

from mysql.connector import errors as mysql_errors, pooling

from config import Config

_pools = {}


def _pool(role):
    if role not in _pools:
        if role == "admin":
            user, password = Config.DB_ADMIN_USER, Config.DB_ADMIN_PASSWORD
        else:
            user, password = Config.DB_STUDENT_USER, Config.DB_STUDENT_PASSWORD
        _pools[role] = pooling.MySQLConnectionPool(
            pool_name=f"sb_{role}",
            pool_size=16,
            host=Config.DB_HOST,
            port=Config.DB_PORT,
            database=Config.DB_NAME,
            user=user,
            password=password,
            charset="utf8mb4",
            autocommit=True,
        )
    return _pools[role]


def _connection(role):
    """A connection from the pool. If every connection is busy for a moment
    (many requests arriving together), wait a little instead of failing."""
    pool = _pool(role)
    for _ in range(100):  # about 5 seconds in total
        try:
            return pool.get_connection()
        except mysql_errors.PoolError:
            time.sleep(0.05)
    return pool.get_connection()  # raises the real error if it is still busy


def fetch_all(sql, params=None, role="student"):
    """Run a SELECT and return a list of dictionaries."""
    conn = _connection(role)
    try:
        cur = conn.cursor(dictionary=True)
        cur.execute(sql, params or ())
        rows = cur.fetchall()
        cur.close()
        return rows
    finally:
        conn.close()  # returns the connection to the pool


def fetch_one(sql, params=None, role="student"):
    """Run a SELECT and return the first row as a dictionary (or None)."""
    rows = fetch_all(sql, params, role)
    return rows[0] if rows else None


def execute(sql, params=None, role="student"):
    """Run an INSERT, UPDATE or DELETE. Returns (last_insert_id, rows_affected)."""
    conn = _connection(role)
    try:
        cur = conn.cursor()
        cur.execute(sql, params or ())
        result = (cur.lastrowid, cur.rowcount)
        cur.close()
        return result
    finally:
        conn.close()


def call_proc(sql, params=None, role="student"):
    """Run a CALL statement and return all result sets as a list of lists of dictionaries.
    Example: call_proc("CALL get_weak_topics(%s, %s)", (user_id, 5))[0]"""
    conn = _connection(role)
    try:
        cur = conn.cursor(dictionary=True)
        cur.execute(sql, params or ())
        result_sets = []
        while True:
            if cur.with_rows:
                result_sets.append(cur.fetchall())
            if not cur.nextset():
                break
        cur.close()
        return result_sets
    finally:
        conn.close()
