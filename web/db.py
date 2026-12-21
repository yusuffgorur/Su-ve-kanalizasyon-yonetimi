import os
from datetime import date, datetime
from decimal import Decimal
from typing import Any, List, Optional, Sequence, Tuple

import pyodbc

SQL_SERVER = os.getenv("SQL_SERVER", r".\SQLEXPRESS")
SQL_DATABASE = os.getenv("SQL_DATABASE", "SuKanalizasyonDB")
SQL_DRIVER = os.getenv("SQL_DRIVER", "")


def detect_odbc_driver() -> str:
    if SQL_DRIVER:
        return SQL_DRIVER
    drivers = pyodbc.drivers()
    preferred = [
        "ODBC Driver 18 for SQL Server",
        "ODBC Driver 17 for SQL Server",
        "SQL Server Native Client 11.0",
        "SQL Server",
    ]
    for drv in preferred:
        if drv in drivers:
            return drv
    raise RuntimeError(
        f"Uygun SQL Server ODBC sürücüsü bulunamadı. Kurulu sürücüler: {drivers}"
    )


def get_connection_string() -> str:
    driver = detect_odbc_driver()
    parts = [
        f"DRIVER={{{driver}}}",
        f"SERVER={SQL_SERVER}",
        f"DATABASE={SQL_DATABASE}",
        "Trusted_Connection=yes",
    ]
    if "18" in driver or "17" in driver:
        parts.append("TrustServerCertificate=yes")
    return ";".join(parts) + ";"


def get_connection() -> pyodbc.Connection:
    return pyodbc.connect(get_connection_string(), timeout=5)


def _serialize_value(value: Any) -> Any:
    if isinstance(value, Decimal):
        return float(value)
    if isinstance(value, datetime):
        return value.strftime("%Y-%m-%d %H:%M")
    if isinstance(value, date):
        return value.strftime("%Y-%m-%d")
    return value


def _rows_to_dicts(cursor: pyodbc.Cursor) -> List[dict]:
    if cursor.description is None:
        return []
    columns = [col[0] for col in cursor.description]
    return [
        {col: _serialize_value(val) for col, val in zip(columns, row)}
        for row in cursor.fetchall()
    ]


def fetch_all(query: str, params: Sequence[Any] = ()) -> List[dict]:
    with get_connection() as conn:
        cursor = conn.cursor()
        cursor.execute(query, params)
        return _rows_to_dicts(cursor)


def fetch_one(query: str, params: Sequence[Any] = ()) -> Optional[dict]:
    rows = fetch_all(query, params)
    return rows[0] if rows else None


def execute_proc(
    query: str, params: Sequence[Any] = ()
) -> Tuple[List[dict], int]:
    """Executes a stored procedure (or DML with OUTPUT/SELECT) and commits."""
    with get_connection() as conn:
        cursor = conn.cursor()
        cursor.execute("SET ANSI_NULLS ON; SET QUOTED_IDENTIFIER ON;")
        cursor.execute(query, params)
        rows: List[dict] = []
        while True:
            if cursor.description is not None:
                rows = _rows_to_dicts(cursor)
            if not cursor.nextset():
                break
        affected = cursor.rowcount
        conn.commit()
        return rows, affected


def extract_sql_error(exc: Exception) -> str:
    """Extracts a clean Turkish user-facing message from pyodbc errors."""
    msg = str(exc)
    marker = "[SQL Server]"
    if marker in msg:
        cleaned = msg.split(marker)[-1]
        for suffix in ["(SQLExecDirectW)", "(50000)", "')"]:
            idx = cleaned.find(" (")
            if idx != -1:
                cleaned = cleaned[:idx]
        return cleaned.strip(" ')\"")
    return msg
