"""Where the app keeps its text files.

Week 7: files live in the directory DATA_DIR (/data in the container). On the course VM
/data is a bind mount of ~/data of the student, so the files can be read over ssh or sftp.
Week 8: the same two functions will PUT and GET the files in object storage over its
REST API; main.py and the endpoints stay the same.
"""
import os
from pathlib import Path


def data_dir() -> Path:
    """Return the directory that holds the files."""
    return Path(os.environ.get("DATA_DIR", "/data"))


def write_text(name: str, text: str) -> int:
    """Write text to the file <name>.txt and return its size in bytes."""
    data = text.encode("utf-8")
    (data_dir() / f"{name}.txt").write_bytes(data)
    return len(data)


def read_text(name: str) -> str:
    """Return the content of <name>.txt; raise FileNotFoundError if it does not exist."""
    return (data_dir() / f"{name}.txt").read_text(encoding="utf-8")
