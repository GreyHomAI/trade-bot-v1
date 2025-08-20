from pathlib import Path
import os, sys, time, subprocess
EXCL = {".git",".venv","__pycache__",".pytest_cache",".mypy_cache",".ruff_cache","logs"}
root = Path.cwd()
lines=[]
for dp, dn, fn in os.walk(root):
    p=Path(dp)
    if any(x in EXCL for x in p.parts): continue
    rel = "." if p==root else str(p.relative_to(root))
    lines.append(rel)
    for f in sorted(fn):
        if any(x in EXCL for x in (p/f).parts): continue
        try: sz=(p/f).stat().st_size
        except: sz=0
        lines.append(f"  {f} ({sz}B)")
Path("repo_map_clean.txt").write_text("\n".join(lines), encoding="utf-8")
subprocess.run("git status -sb > git_status.txt", shell=True)
print("Wrote repo_map_clean.txt and git_status.txt")
