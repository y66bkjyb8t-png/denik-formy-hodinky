#!/usr/bin/env python3
"""Build watch/plan.txt for the Deník formy watch app.

Input: a folder with JSON dumps of the Deník formy database
  <src>/plan/<YYYY-MM-DD>.json   one plan day each
  <src>/gym/<YYYY-MM-DD>.json    one gym session each (optional)
Output: <repo>/watch/plan.txt, a small line-based text the watch parses without a JSON parser.

Format (one record per line, tag|text):
  @|<updated, Prague time>
  #|<YYYY-MM-DD>|<label, e.g. "Po 4. 1.">   starts a day
  B|easy run   Q|hard run   R|race   W|walk   V|rest   O|other
  S|status (Splněno / Vynecháno)
  D|Bonnie
  N|note line (watch steps are split one per line)
  P|gym session title   E|gym exercise

Usage: python3 build_watch.py <src> <repo> [YYYY-MM-DD] [days]
"""
import datetime
import glob
import json
import os
import re
import sys
from zoneinfo import ZoneInfo

TZ = ZoneInfo("Europe/Prague")
WD = ["Po", "Út", "St", "Čt", "Pá", "So", "Ne"]
KIND = {"run": "B", "quality": "Q", "race": "R", "walk": "W", "rest": "V", "other": "O"}

# Characters the watch fonts may not have, and anything that would break the line format.
REPL = [("≤", "do "), ("≥", "od "), ("–", "-"), ("—", "-"), ("×", "x"), ("ø", "prům. "), ("…", "..."),
        ("„", '"'), ("“", '"'), ("”", '"'), ("’", "'"), ("→", "->"), ("°", " st."), ("|", "/")]
EMOJI = re.compile("[\U0001F000-\U0001FAFF☀-➿️‍]")


def clean(s):
    s = str(s or "")
    for a, b in REPL:
        s = s.replace(a, b)
    s = EMOJI.sub("", s)
    s = re.sub(r"\s+", " ", s).strip()
    return s


def load(folder):
    out = {}
    for f in glob.glob(os.path.join(folder, "*.json")):
        try:
            d = json.load(open(f, encoding="utf-8"))
        except Exception:
            continue
        key = d.get("date") or os.path.basename(f)[:-5]
        out[key] = d
    return out


def note_lines(note, limit=6):
    """Split a plan note into readable lines: sentences, and 'Hodinky: 1) ... 2) ...' steps one per line."""
    s = clean(note)
    if not s:
        return []
    s = re.sub(r"\s(?=\d\)\s)", "\n", s)          # watch steps "1) ", "2) " on their own line
    s = re.sub(r"(?<=[.!?])\s(?=[A-ZÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ])", "\n", s)  # sentences
    parts = [p.strip() for p in s.split("\n") if p.strip()]
    if len(parts) > limit:
        parts = parts[:limit] + ["..."]
    return parts


def ex_line(ex):
    t = "%s %sx%s" % (clean(ex.get("name")), ex.get("sets") or 1, clean(ex.get("reps")))
    if ex.get("per"):
        t += " " + clean(ex["per"])
    if ex.get("rest"):
        t += ", pauza " + clean(ex["rest"])
    return t


def build(src, today, ndays=4):
    plan, gym = load(os.path.join(src, "plan")), load(os.path.join(src, "gym"))
    now = datetime.datetime.now(TZ)
    lines = ["@|%d. %d. %d:%02d" % (now.day, now.month, now.hour, now.minute)]
    for i in range(ndays):
        day = today + datetime.timedelta(days=i)
        key = day.isoformat()
        lines.append("#|%s|%s %d. %d." % (key, WD[day.weekday()], day.day, day.month))
        p, g, any_ = plan.get(key), gym.get(key), False
        if g:
            lines.append("P|Posilovna %s%s%s" % (clean(g.get("tpl")), " - " + clean(g["focus"]) if g.get("focus") else "",
                                                  " (" + clean(g["when"]) + ")" if g.get("when") else ""))
            if g.get("done") is True:
                lines.append("S|Posilovna splněna")
            elif g.get("done") is False:
                lines.append("S|Posilovna vynechána")
            if g.get("note"):
                lines.append("N|" + clean(g["note"]))
            for ex in g.get("exercises") or []:
                lines.append("E|" + ex_line(ex))
            any_ = True
        if p:
            kind = KIND.get(p.get("kind"), "O")
            lines.append("%s|%s" % (kind, clean(p.get("me")) or {"V": "Volno"}.get(kind, "Trénink")))
            if p.get("done") is True:
                lines.append("S|Splněno")
            elif p.get("done") is False:
                lines.append("S|Vynecháno")
            if p.get("bonnie"):
                lines.append("D|Bonnie: " + clean(p["bonnie"]))
            for n in note_lines(p.get("note")):
                lines.append("N|" + n)
            any_ = True
        if not any_:
            lines.append("V|Nic naplánováno")
    return "\n".join(lines) + "\n"


def main():
    src, repo = sys.argv[1], sys.argv[2]
    today = datetime.date.fromisoformat(sys.argv[3]) if len(sys.argv) > 3 else datetime.datetime.now(TZ).date()
    ndays = int(sys.argv[4]) if len(sys.argv) > 4 else 4
    txt = build(src, today, ndays)
    os.makedirs(os.path.join(repo, "watch"), exist_ok=True)
    path = os.path.join(repo, "watch", "plan.txt")
    old = open(path, encoding="utf-8").read() if os.path.exists(path) else None
    # Ignore the timestamp line when deciding whether anything changed.
    changed = old is None or old.split("\n", 1)[-1] != txt.split("\n", 1)[-1]
    if changed:
        open(path, "w", encoding="utf-8").write(txt)
    print("changed" if changed else "unchanged", len(txt.encode("utf-8")), "bytes")


if __name__ == "__main__":
    main()
