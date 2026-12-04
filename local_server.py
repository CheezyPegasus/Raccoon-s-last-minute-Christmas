"""Local HTTP server, worksheet bank, and run history for Raccoon's Last-Minute Christmas."""
import argparse
from contextlib import contextmanager
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import secrets
import sqlite3
from urllib.parse import parse_qs, urlsplit

ROOT = Path(__file__).resolve().parent
WEB = ROOT / "web"
FILES = {
    "/": ("index.html", "text/html; charset=utf-8"),
    "/style.css": ("style.css", "text/css; charset=utf-8"),
    "/engine.js": ("engine.js", "text/javascript; charset=utf-8"),
    "/workbench.js": ("workbench.js", "text/javascript; charset=utf-8"),
    "/game.js": ("game.js", "text/javascript; charset=utf-8"),
}
for asset in (WEB / "art").glob("*"):
    content_type = {".webp": "image/webp", ".woff": "font/woff"}.get(asset.suffix)
    if content_type is not None:
        FILES[f"/art/{asset.name}"] = (f"art/{asset.name}", content_type)
DEFAULT_RULES = (330, 18, 30, 6, 9, 14)
EVICTION_LINES = [
    "Hey, did you reserve this room? We’re up next.",
    "Hi. My study group’s outside. We need the table.",
    "Sorry, buddy. I have this room until closing.",
    "Uh, is that your cart? We booked this room.",
    "My group project starts in two minutes. Could we grab the room?",
    "Is this the room I booked? Oh. That’s a raccoon.",
    "Sorry to interrupt. I reserved this room for a call.",
    "I brought four people and exactly one charger. We need this room.",
    "Hey, we’ve got the next slot. Need a second for your box?",
    "I’m meeting my project team here. Could you clear the table?",
    "My calendar says this is my room. Do raccoons get calendar invites?",
    "Hey, small paws. I need the outlet for my laptop.",
    "You can keep the chair. I booked the room.",
    "Sorry! Our slides are due at midnight.",
    "Would it help if I pretended I didn’t see the croissant?",
    "We booked this room for quiet study. Why is there packing tape?",
    "My Zoom starts now. I promise I’ll close the door.",
    "Is that the group cart? Oh, you’re moving out.",
    "Your study session looks intense. Mine starts now.",
    "My reservation’s up. Need me to hold the door?",
    "Please tell me there’s a whiteboard under all that packing paper.",
    "I got one room all evening. It’s this one, apparently.",
    "The charger reaches from that seat. Can I take it?",
    "Hey! We’re the next people on the schedule."
]
WORKSHEETS = [
    (1, 1, [5, 3, 4, 7], [2, 1, 1, 3], [2, 1, 1, 3], [3, 2]),
    (-1, 1, [8, 2, 5, 6], [3, 1, 2, 2], [1, 2, 3, 1], [2, 3]),
    (2, 0, [6, 4, 4, 8], [2, 3, 3, 2], [3, 1, 2, 2], [2, 2]),
    (1, -1, [7, 2, 4, 9], [1, 3, 2, 5], [1, 3, 2, 1], [2, 1]),
    (-2, 0, [9, 3, 2, 7], [2, 2, 3, 4], [2, 2, 1, 3], [1, 3]),
    (2, 1, [6, 5, 4, 8], [3, 2, 1, 3], [1, 2, 2, 3], [2, 2]),
    (-1, -1, [7, 6, 5, 3], [4, 2, 3, 4], [3, 1, 1, 2], [3, 1]),
    (1, 0, [5, 4, 8, 3], [3, 2, 3, 1], [2, 1, 1, 2], [2, 3]),
]


@contextmanager
def database(path):
    connection = sqlite3.connect(path)
    connection.row_factory = sqlite3.Row
    try:
        with connection:
            yield connection
    finally:
        connection.close()


def initialize(path):
    with database(path) as db:
        db.executescript("""
        CREATE TABLE IF NOT EXISTS rules (
            id INTEGER PRIMARY KEY CHECK (id = 1),
            duration INTEGER NOT NULL,
            open_min INTEGER NOT NULL,
            open_max INTEGER NOT NULL,
            warning INTEGER NOT NULL,
            print_min INTEGER NOT NULL,
            print_max INTEGER NOT NULL,
            CHECK (duration > open_max AND open_min > warning AND open_max >= open_min),
            CHECK (warning > 0 AND print_min > 0 AND print_max >= print_min)
        );
        CREATE TABLE IF NOT EXISTS worksheets (
            id INTEGER PRIMARY KEY,
            slope INTEGER NOT NULL,
            intercept INTEGER NOT NULL,
            subtract_left TEXT NOT NULL,
            subtract_right TEXT NOT NULL,
            multiply_matrix TEXT NOT NULL,
            multiply_vector TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS eviction_lines (
            id INTEGER PRIMARY KEY,
            line TEXT NOT NULL CHECK (length(trim(line)) > 0)
        );
        CREATE TABLE IF NOT EXISTS runs (
            id TEXT PRIMARY KEY,
            seed INTEGER NOT NULL,
            completed INTEGER NOT NULL,
            star INTEGER NOT NULL,
            elapsed INTEGER NOT NULL,
            ending TEXT NOT NULL,
            edition TEXT NOT NULL DEFAULT 'classic',
            played_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
        );
        """)
        if "edition" not in {row["name"] for row in db.execute("PRAGMA table_info(runs)")}:
            db.execute("ALTER TABLE runs ADD COLUMN edition TEXT NOT NULL DEFAULT 'classic'")
        db.execute("INSERT OR IGNORE INTO rules VALUES (1, ?, ?, ?, ?, ?, ?)", DEFAULT_RULES)
        db.execute("UPDATE rules SET duration = ?, open_min = ?, open_max = ? WHERE id = 1 "
                   "AND ((duration = 450 AND open_min IN (22, 28) AND open_max = 39) "
                   "OR (duration IN (330, 445) AND open_min = 22 AND open_max = 32)) "
                   "AND warning = 6 AND print_min = 9 AND print_max = 14", DEFAULT_RULES[:3])
        db.executemany("INSERT OR IGNORE INTO eviction_lines VALUES (?, ?)",
                       enumerate(EVICTION_LINES, start=1))
        for index, (slope, intercept, *arrays) in enumerate(WORKSHEETS, start=1):
            db.execute(
                "INSERT OR IGNORE INTO worksheets VALUES (?, ?, ?, ?, ?, ?, ?)",
                (index, slope, intercept, *(json.dumps(value) for value in arrays)),
            )


def configuration(db, seed):
    rules = dict(db.execute(
        "SELECT duration, open_min, open_max, print_min, print_max FROM rules WHERE id = 1"
    ).fetchone())
    size = db.execute("SELECT COUNT(*) FROM worksheets").fetchone()[0]
    row = db.execute(
        "SELECT * FROM worksheets ORDER BY id LIMIT 1 OFFSET ?", (seed % size,)
    ).fetchone()
    return {
        "seed": seed,
        "rules": rules,
        "evictionLines": [row["line"] for row in db.execute("SELECT line FROM eviction_lines ORDER BY id")],
        "worksheet": {
            "id": row["id"],
            "slope": row["slope"],
            "intercept": row["intercept"],
            "left": json.loads(row["subtract_left"]),
            "right": json.loads(row["subtract_right"]),
            "matrix": json.loads(row["multiply_matrix"]),
            "vector": json.loads(row["multiply_vector"]),
        },
    }


TASK_TOTALS = {"classic": 11, "expanded": 19, "three_routes": 19, "room_credit": 19}


def result_values(payload):
    fields = ("id", "seed", "completed", "star", "elapsed", "ending")
    if not isinstance(payload, dict):
        raise ValueError("Invalid result fields.")
    edition = payload.get("edition", "classic")
    if not isinstance(edition, str) or edition not in TASK_TOTALS:
        raise ValueError("Invalid game edition.")
    extra = {"rooms", "clean_paws", "printed"} if edition == "room_credit" else set()
    if set(payload) - {"edition"} != set(fields) | extra:
        raise ValueError("Invalid result fields.")
    total = TASK_TOTALS[edition]
    run_id, seed, completed, star, elapsed, ending = (payload[name] for name in fields)
    if not isinstance(run_id, str) or not (8 <= len(run_id) <= 80):
        raise ValueError("Invalid run ID.")
    if any(type(value) is not int for value in (seed, completed, elapsed)):
        raise ValueError("Invalid result numbers.")
    if not (0 <= seed < 2**32 and 0 <= completed <= total and 0 <= elapsed <= 3600):
        raise ValueError("Result numbers are out of range.")
    if type(star) is not bool or not isinstance(ending, str):
        raise ValueError("Invalid ending.")
    if edition == "room_credit":
        rooms, clean_paws, printed = (payload[key] for key in ("rooms", "clean_paws", "printed"))
        if type(rooms) is not int or not 0 <= rooms <= 8:
            raise ValueError("Invalid packed room count.")
        if type(clean_paws) is not bool or type(printed) is not bool:
            raise ValueError("Invalid desk or printer status.")
        if completed < rooms + clean_paws + printed:
            raise ValueError("Invalid completed task count.")
        eligible = rooms + int(star) >= 8 and clean_paws and printed
        valid = {"full": eligible, "closed": not eligible}
    else:
        can_leave_with_star = edition in ("classic", "expanded")
        valid = {
            "full": completed == total,
            "star": can_leave_with_star and star and completed < total,
            "closed": completed < total and (not can_leave_with_star or not star),
        }
    if not valid.get(ending):
        raise ValueError("Ending does not match the result.")
    return run_id, seed, completed, star, elapsed, ending, edition


class Handler(BaseHTTPRequestHandler):
    db_path = ROOT / "game.sqlite3"

    def send_content(self, status, content_type, data):
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(data)

    def send_json(self, status, payload):
        self.send_content(status, "application/json; charset=utf-8", json.dumps(payload).encode())

    def do_GET(self):
        url = urlsplit(self.path)
        if url.path in FILES:
            name, content_type = FILES[url.path]
            self.send_content(200, content_type, (WEB / name).read_bytes())
        elif url.path == "/api/new-run":
            requested = parse_qs(url.query).get("seed", [None])[0]
            try:
                seed = secrets.randbits(32) if requested is None else int(requested)
                if not 0 <= seed < 2**32:
                    raise ValueError
            except ValueError:
                self.send_json(400, {"error": "Use a seed from 0 to 4294967295."})
                return
            with database(self.db_path) as db:
                self.send_json(200, configuration(db, seed))
        elif url.path == "/api/runs":
            edition = parse_qs(url.query).get("edition", ["classic"])[0]
            if edition not in TASK_TOTALS:
                self.send_json(400, {"error": "Invalid game edition."})
                return
            with database(self.db_path) as db:
                rows = db.execute(
                    "SELECT seed, completed, star, elapsed, ending FROM runs "
                    "WHERE edition = ? ORDER BY rowid DESC LIMIT 8", (edition,)
                )
                self.send_json(200, [dict(row) for row in rows])
        else:
            self.send_json(404, {"error": "Page not found."})

    def do_POST(self):
        if urlsplit(self.path).path != "/api/runs":
            self.send_json(404, {"error": "Page not found."})
            return
        try:
            length = int(self.headers.get("Content-Length", "0"))
            if not (0 < length <= 4096):
                raise ValueError("Invalid request length.")
            values = result_values(json.loads(self.rfile.read(length)))
        except (ValueError, TypeError) as error:
            self.send_json(400, {"error": str(error)})
            return
        with database(self.db_path) as db:
            db.execute("INSERT OR IGNORE INTO runs (id, seed, completed, star, elapsed, ending, edition) "
                       "VALUES (?, ?, ?, ?, ?, ?, ?)", values)
        self.send_json(200, {"saved": True})


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=8000)
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--db", type=Path, default=Handler.db_path)
    args = parser.parse_args()
    Handler.db_path = args.db
    initialize(args.db)
    with ThreadingHTTPServer((args.host, args.port), Handler) as server:
        print(f"Raccoon's Last-Minute Christmas is ready at http://{args.host}:{server.server_port}", flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
