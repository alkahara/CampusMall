"""Download selected, commit-pinned source files for read-only review."""
import concurrent.futures
import json
import urllib.parse
import urllib.request
from pathlib import Path

OUT = Path(__file__).resolve().parents[1] / "research" / "github"


def download(task):
    repo, sha, path, target = task
    if target.exists():
        return
    url = f"https://raw.githubusercontent.com/{repo}/{sha}/" + urllib.parse.quote(path)
    with urllib.request.urlopen(url, timeout=45) as response:
        content = response.read()
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(content)


tasks = []
for folder in OUT.iterdir():
    metadata = folder / "metadata.json"
    if not metadata.exists():
        continue
    meta = json.loads(metadata.read_text(encoding="utf-8"))
    blobs = [x for x in meta["tree"] if x["type"] == "blob"]
    for item in blobs:
        path = item["path"]
        chosen = path.startswith("ETSUI/List/")
        chosen |= path in ["ShoppingEts/README.md", "ShoppingEts/entry/src/main/ets/default/pages/HomePage.ets"]
        chosen |= path.endswith(".ets") and any(x in path.lower() for x in ["/home/", "/mall/", "/network", "/tabbar/"])
        chosen |= path.endswith("module.json5") and path.count("/") < 5
        if chosen and item.get("size", 0) < 2_000_000:
            tasks.append((meta["repo"], meta["commit"], path, folder / path))

with concurrent.futures.ThreadPoolExecutor(max_workers=8) as pool:
    futures = {pool.submit(download, task): task for task in tasks}
    for future in concurrent.futures.as_completed(futures):
        try:
            future.result()
        except Exception as exc:
            print(f"ERROR {futures[future][2]}: {exc}", flush=True)
print(f"Selected {len(tasks)} files for source review. No downloaded code was executed.")
