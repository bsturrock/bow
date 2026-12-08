"""Comments are banned in this repo except allowlisted why-comments (CLAUDE.md).

  py -3 tools/comments.py check                 fail on any comment not in tools/comments_allowed.txt
  py -3 tools/comments.py list [paths...]       every comment as path:line<TAB>text
  py -3 tools/comments.py strip [--keep FILE] [paths...]
                                                 delete comments (FILE: path:line lines to keep)
  py -3 tools/comments.py same REV [paths...]   prove only comments and blank lines changed since REV
  py -3 tools/comments.py allow                 allowlist every comment now in the repo
"""
from __future__ import annotations

import ast
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ALLOWED = ROOT / "tools" / "comments_allowed.txt"
SKIP_PREFIXES = ("reference/", "assets/src/")
BACKSLASH = "\\"
NL = "\n"


def tracked(paths: list[str]) -> list[str]:
    out = subprocess.run(["git", "-C", str(ROOT), "ls-files", "--cached", "--others", "--exclude-standard", *paths],
                         capture_output=True, text=True, check=True).stdout.split(NL)
    return sorted(p for p in out if p and lang(p) and not p.startswith(SKIP_PREFIXES) and (ROOT / p).is_file())


def lang(path: str) -> str:
    p = Path(path)
    if p.suffix in (".gd", ".py"):
        return "hash"
    if p.suffix == ".sh" or p.as_posix() in ("tools/bow", ".githooks/pre-commit"):
        return "sh"
    if p.suffix in (".mjs", ".js"):
        return "js"
    return ""


def _skip_string(src: str, i: int, quote: str, escapes: bool) -> int:
    j = i + 1
    while j < len(src) and src[j] != quote and src[j] != NL:
        j += 2 if escapes and src[j] == BACKSLASH else 1
    return j + 1


def spans(src: str, kind: str) -> list[tuple[int, int]]:
    found = []
    i, n = 0, len(src)
    heredoc = None
    while i < n:
        c = src[i]
        if heredoc is not None:
            end = src.find(NL, i)
            end = n if end < 0 else end
            if src[i:end].strip() == heredoc:
                heredoc = None
            i = end + 1
            continue
        if kind == "hash" and src.startswith(('"""', "'''"), i):
            q = src[i:i + 3]
            j = i + 3
            while j < n and not src.startswith(q, j):
                j += 2 if src[j] == BACKSLASH else 1
            i = j + 3
            continue
        if kind == "js" and c == "`":
            j = i + 1
            while j < n and src[j] != "`":
                j += 2 if src[j] == BACKSLASH else 1
            i = j + 1
            continue
        if c in "\"'":
            i = _skip_string(src, i, c, not (kind == "sh" and c == "'"))
            continue
        if kind == "sh" and src.startswith("<<", i) and not src.startswith("<<<", i):
            j = i + 2
            while j < n and src[j] in "-~ ":
                j += 1
            k = j
            while k < n and src[k] not in "\n ;)|&":
                k += 1
            word = src[j:k].strip("'\"")
            if word.isidentifier():
                heredoc = word
                nl = src.find(NL, k)
                i = n if nl < 0 else nl + 1
                continue
        if kind == "js" and src.startswith("/*", i):
            end = src.find("*/", i + 2)
            end = n if end < 0 else end + 2
            found.append((i, end))
            i = end
            continue
        starts_comment = (
            kind == "hash" and c == "#"
            or kind == "sh" and c == "#" and (i == 0 or src[i - 1] in " \t\n") and not (i == 0 and src.startswith("#!"))
            or kind == "js" and src.startswith("//", i))
        if starts_comment:
            end = src.find(NL, i)
            end = n if end < 0 else end
            found.append((i, end))
            i = end
            continue
        i += 1
    return found


def docstring_lines(src: str, path: str) -> list[tuple[int, int]]:
    if not path.endswith(".py"):
        return []
    tree = ast.parse(src)
    out = []
    for node in [tree, *ast.walk(tree)]:
        if not isinstance(node, (ast.Module, ast.FunctionDef, ast.AsyncFunctionDef, ast.ClassDef)) or not node.body:
            continue
        first = node.body[0]
        if isinstance(first, ast.Expr) and isinstance(first.value, ast.Constant) and isinstance(first.value.value, str):
            if isinstance(node, ast.Module) and "__doc__" in src:
                continue
            out.append((first.lineno, first.end_lineno))
    return sorted(set(out))


def comments(path: str) -> list[tuple[int, str]]:
    src = (ROOT / path).read_text(encoding="utf-8")
    found = [(src.count(NL, 0, s) + 1, src[s:e].strip()) for s, e in spans(src, lang(path))]
    lines = src.split(NL)
    for a, b in docstring_lines(src, path):
        found.append((a, " ".join(ln.strip() for ln in lines[a - 1:b])))
    return sorted(found)


def strip_src(src: str, kind: str, keep_lines: set[int] = frozenset(), path: str = "") -> str:
    for a, b in reversed(docstring_lines(src, path)):
        if a not in keep_lines:
            rows = src.split(NL)
            src = NL.join(rows[:a - 1] + rows[b:])
    lines = src.split(NL)
    starts = []
    pos = 0
    for ln in lines:
        starts.append(pos)
        pos += len(ln) + 1
    drop = set()
    pieces = list(lines)
    for s, e in reversed(spans(src, kind)):
        row = src.count(NL, 0, s)
        if row + 1 in keep_lines:
            continue
        end_row = src.count(NL, 0, e)
        before = pieces[row][:s - starts[row]]
        after = pieces[end_row][e - starts[end_row]:]
        drop.update(range(row + 1, end_row + 1))
        if not before.strip() and not after.strip():
            drop.add(row)
        else:
            pieces[row] = before.rstrip() + (after if after.strip() else "")
    out = []
    blank = 0
    for r, p in enumerate(pieces):
        if r in drop:
            continue
        blank = blank + 1 if not p.strip() else 0
        if blank <= 2:
            out.append(p)
    return NL.join(out)


def code_only(src: str, kind: str, path: str = "") -> list[str]:
    return [ln.rstrip() for ln in strip_src(src, kind, frozenset(), path).split(NL) if ln.strip()]


def load_allowed() -> set[tuple[str, str]]:
    if not ALLOWED.exists():
        return set()
    out = set()
    for ln in ALLOWED.read_text(encoding="utf-8").splitlines():
        if "\t" in ln:
            p, t = ln.split("\t", 1)
            out.add((p, t))
    return out


def main(argv: list[str]) -> int:
    sys.stdout.reconfigure(encoding="utf-8")
    if not argv:
        print(__doc__)
        return 2
    cmd, rest = argv[0], argv[1:]
    if cmd == "check":
        allowed = load_allowed()
        bad = [(p, ln, t) for p in tracked(rest) for ln, t in comments(p) if (p, t) not in allowed]
        for p, ln, t in bad:
            print(f"{p}:{ln}: {t}")
        if bad:
            print(f"\n{len(bad)} comment(s) not allowed. This repo has no comments (CLAUDE.md): say it with names, types "
                  "or structure instead. A comment that explains a why the code can't (an engine or platform quirk) "
                  "goes in tools/comments_allowed.txt, reviewed like code.")
            return 1
        print("comments: ok")
        return 0
    if cmd == "list":
        for p in tracked(rest):
            for ln, t in comments(p):
                print(f"{p}:{ln}\t{t}")
        return 0
    if cmd == "strip":
        keep: dict[str, set[int]] = {}
        if rest[:1] == ["--keep"]:
            for ln in Path(rest[1]).read_text(encoding="utf-8").splitlines():
                ref = ln.split("\t")[0]
                if ":" in ref:
                    p, n = ref.rsplit(":", 1)
                    keep.setdefault(p, set()).add(int(n))
            rest = rest[2:]
        changed = 0
        for p in tracked(rest):
            src = (ROOT / p).read_text(encoding="utf-8")
            new = strip_src(src, lang(p), keep.get(p, set()), p)
            if new != src:
                (ROOT / p).write_bytes(new.encode("utf-8"))
                changed += 1
        print(f"stripped {changed} file(s)")
        return 0
    if cmd == "same":
        rev, rest = rest[0], rest[1:]
        bad = 0
        for p in tracked(rest):
            old = subprocess.run(["git", "-C", str(ROOT), "show", f"{rev}:{p}"], capture_output=True)
            if old.returncode != 0:
                continue
            a = code_only(old.stdout.decode("utf-8"), lang(p), p)
            b = code_only((ROOT / p).read_text(encoding="utf-8"), lang(p), p)
            if a != b:
                bad += 1
                diff = next((i for i, (x, y) in enumerate(zip(a, b)) if x != y), min(len(a), len(b)))
                print(f"{p}: code differs at code line {diff + 1}:\n  was: {a[diff] if diff < len(a) else '-'}\n"
                      f"  now: {b[diff] if diff < len(b) else '-'}")
        print("same: only comments changed" if not bad else f"same: {bad} file(s) changed code")
        return 1 if bad else 0
    if cmd == "allow":
        lines = sorted({f"{p}\t{t}" for p in tracked(rest) for _, t in comments(p)})
        ALLOWED.write_text(NL.join(lines) + (NL if lines else ""), encoding="utf-8")
        print(f"allowed {len(lines)} comment(s)")
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
