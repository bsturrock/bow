import json
import re
import sys

command = json.load(sys.stdin).get("tool_input", {}).get("command", "")
at_command = r"(?:^|[;&|(]|\n)\s*(?:\w+=\S*\s+)*"
bulk = r"git\s+(?:-C\s+\S+\s+)?add\s+(?:-A\b|--all\b|-u\b|--update\b|\.(?=\s|$|;|&|\|))"
if re.search(at_command + bulk, command, re.MULTILINE):
    print("Stage files by explicit path, never git add -A / --all / -u / . (CLAUDE.md): "
          "untracked audio got swept into a commit once.", file=sys.stderr)
    sys.exit(2)
