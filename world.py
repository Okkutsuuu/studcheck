"""What StudCheck remembers of a map from run to run: every thing with what stands round it, and the life of every mistake."""
import fnmatch, re, sqlite3, uuid

def open_(file):
    for _ in range(2):
        db = sqlite3.connect(file)
        try:
            db.executescript("""create table if not exists runs(nr integer primary key, place text, things int, wrong int);
                create table if not exists things(id int, name text, line text);
                create table if not exists mistakes(kind text, path text, name text, rule text, first int, last int, state text, times int, primary key(kind, path, name, rule));""")
            return db
        except sqlite3.DatabaseError as exc:
            db.close()
            # A busy or read-only database can still hold valid history.
            code = getattr(exc, "sqlite_errorname", "")
            corrupt = code == "SQLITE_NOTADB" or code.startswith("SQLITE_CORRUPT")
            if not code:  # Python 3.9 and 3.10
                corrupt = str(exc) in ("file is not a database", "database disk image is malformed")
            if not corrupt or not file.exists(): raise
            file.rename(file.with_name(f"{file.name}.{uuid.uuid4().hex}.damaged"))
    raise SystemExit(f"CHECK NOT DONE: {file} cannot be written")

def remember(file, place, lines, here, repaired, there):
    """here: what is wrong now. repaired: what is proven to be right again. there: how many things have this path.
    Gives back what was repaired before and is wrong again"""
    db, again = open_(file), []
    with db: # all of it or nothing
        nr = db.execute("insert into runs(place, things, wrong) values(?, ?, ?)", (place, len(lines), sum(here.values()))).lastrowid
        db.execute("delete from things")
        db.executemany("insert into things values(?, ?, ?)", [(int(l.split(" ", 1)[0]), re.split(r" at -?\d", l.split(" ", 2)[2])[0], l.split(" ", 2)[2]) for l in lines])
        for kind, path, name, rule, _ in here:
            old = db.execute("select state, last from mistakes where (kind, path, name, rule) = (?, ?, ?, ?)", (kind, path, name, rule)).fetchone()
            back = bool(old) and old[0] == "repaired" and there.get(path, 1) == 1 # one of ten equal posts may be another post
            if back: again.append(f"{name} ({kind}, repaired in run {old[1]})")
            db.execute("insert into mistakes values(?, ?, ?, ?, ?, ?, 'open', 1) on conflict do update set last = excluded.last, state = 'open', times = times + ?", (kind, path, name, rule, nr, nr, int(back)))
        db.executemany("update mistakes set state = 'repaired', last = ? where (kind, path, name, rule) = (?, ?, ?, ?)", [(nr, *k[:4]) for k in repaired])
        db.execute("update mistakes set state = 'gone' where state = 'open' and last < ?", (nr,)) # no longer told, but not proven either
    db.close()
    return again

def about(file, name, place):
    """what stands where, and round it, as the last run measured it: no simulator is needed"""
    if not file.exists(): return "Nothing is known about this map yet: run StudCheck on it first."
    db = open_(file)
    nr, then = db.execute("select nr, place from runs order by nr desc").fetchone() or (0, None)
    fits = lambda x: fnmatch.fnmatch(x.lower(), name.lower()) or fnmatch.fnmatch(x.lower(), "*." + name.lower().replace("/", "."))
    L = [f"  {id} {line}" for id, n, line in db.execute("select * from things order by id") if fits(n)]
    if not db.execute("select 1 from things").fetchone(): L = ["This map has more than 5000 things: what stands round them is not kept."]
    wrong = [f"  {kind} {n}: " + (f"wrong since run {first}" if state == "open" else f"{state} in run {last}") + (f", came back {times - 1}x" if times > 1 else "") for kind, path, n, _, first, last, state, times in db.execute("select * from mistakes order by first") if fits(path) or fits(n)]
    db.close()
    if place is None: L.insert(0, "As the last run measured it (it cannot be seen here whether the project has changed since):")
    elif then != place: L.insert(0, "THE MAP HAS CHANGED since it was measured, so run StudCheck again before you trust this:")
    return "\n".join((L[:40] or [f"There is no {name} on the map."]) + ([f"  ... and {len(L) - 40} more"] if len(L) > 40 else []) + ([f"Mistakes (this is run {nr}):"] + wrong[:20] if wrong else []))
