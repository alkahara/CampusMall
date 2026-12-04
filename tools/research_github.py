"""Collect public GitHub evidence without executing downloaded project code."""
import concurrent.futures
import json
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "research" / "github"
REPOS = [
    "openharmony/codelabs",
    "huaweicodelabs/harmonyos-codelabs",
    "youfrweb/harmonyProject",
    "wuyukobe24/HMApp_ArkTS",
]


def get_json(url):
    req = urllib.request.Request(url, headers={"User-Agent": "CampusMall-course-review"})
    with urllib.request.urlopen(req, timeout=45) as response:
        return json.load(response)


def collect(repo):
    dest = OUT / repo.replace("/", "__")
    dest.mkdir(parents=True, exist_ok=True)
    api = "https://api.github.com/repos/" + repo
    meta = get_json(api)
    commit = get_json(api + "/commits/" + meta["default_branch"])
    sha = commit["sha"]
    tree = get_json(api + "/git/trees/" + sha + "?recursive=1")
    (dest / "metadata.json").write_text(json.dumps({
        "repo": repo, "commit": sha, "default_branch": meta["default_branch"],
        "pushed_at": meta["pushed_at"], "license": meta["license"],
        "tree_truncated": tree.get("truncated"), "tree": tree["tree"],
    }, ensure_ascii=False, indent=2), encoding="utf-8")
    paths = [item["path"] for item in tree["tree"] if item["type"] == "blob"]
    interesting = [p for p in paths if any(s in p.lower() for s in ["list/", "shopping", "goodslist", "refresh", "license"]) and p.endswith((".ets", ".md", ".json5", ".txt"))]
    selected = [p for p in ["README.md", "LICENSE", "LICENSE.txt", "build-profile.json5", "oh-package.json5", "hvigor/hvigor-config.json5", "entry/oh-package.json5"] if p in paths]
    for path in selected:
        url = "https://raw.githubusercontent.com/" + repo + "/" + sha + "/" + urllib.parse.quote(path)
        try:
            with urllib.request.urlopen(url, timeout=45) as response:
                content = response.read()
            target = dest / path
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(content)
        except Exception as exc:
            print(f"FILE ERROR {repo}/{path}: {exc}", flush=True)
    print(json.dumps({"repo": repo, "commit": sha, "license": meta["license"], "interesting_paths": interesting[:100], "config_files": selected}, ensure_ascii=False), flush=True)


if __name__ == "__main__":
    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
        futures = {pool.submit(collect, repo): repo for repo in REPOS}
        for future in concurrent.futures.as_completed(futures):
            try:
                future.result()
            except Exception as exc:
                print(f"ERROR {futures[future]}: {exc}", flush=True)
