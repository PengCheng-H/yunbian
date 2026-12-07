#!/usr/bin/env bash
# 本 skill 的版本自检：把「已安装副本」与「上游」比一比，落后就提示更新。
#
# 用法：
#   bash <skill目录>/scripts/skill_selfcheck.sh            # 人读
#   bash <skill目录>/scripts/skill_selfcheck.sh --quiet    # 只在落后时输出（给 agent 用）
#   bash <skill目录>/scripts/skill_selfcheck.sh --offline  # 不联网，只与本地仓库比
#   bash <skill目录>/scripts/skill_selfcheck.sh --force    # 忽略 24h 缓存，立即查
#
# 退出码：0 最新 / 无法判断（静默安全，不阻塞任务）；10 有更新；2 参数错误。
#
# 为什么需要它：install.sh 是 rsync 一次性复制，装完副本与仓库再无关联，
# skill 加载时只读本地文本、不检查版本。没有这个脚本，副本会一直停在安装
# 那天的版本且无人察觉（实测本机副本曾落后三个版本）。
#
# 关键设计：比对对象必须是**上游**，不能是本地 clone 的 HEAD——用户 clone
# 后长期不 pull 时，本地 HEAD 自己就是旧的，比它只会得出「一致」的假通过。
set -uo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if ! command -v python3 >/dev/null 2>&1; then
  echo "自检跳过：未找到 python3" >&2
  exit 0
fi

exec python3 - "$SKILL_DIR" "$@" <<'PY'
import json, os, re, subprocess, sys, time, urllib.error, urllib.request

SKILL_DIR = sys.argv[1]
ARGS = sys.argv[2:]
QUIET = "--quiet" in ARGS or "-q" in ARGS
OFFLINE = "--offline" in ARGS
FORCE = "--force" in ARGS
if any(a in ("-h", "--help") for a in ARGS):
    print(__doc__ or "见脚本头部注释")
    sys.exit(0)
unknown = [a for a in ARGS if a not in ("--quiet", "-q", "--offline", "--force")]
if unknown:
    print(f"error: 未知参数 {' '.join(unknown)}", file=sys.stderr)
    sys.exit(2)

CACHE_SECONDS = 24 * 3600
META_PATH = os.path.join(SKILL_DIR, ".install.json")


def say(msg, err=False):
    if not QUIET:
        print(msg, file=sys.stderr if err else sys.stdout)


def fail_soft(msg):
    say(msg)
    sys.exit(0)


def load_meta():
    try:
        with open(META_PATH, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return None


def save_meta(meta):
    try:
        with open(META_PATH, "w", encoding="utf-8") as f:
            json.dump(meta, f, ensure_ascii=False, indent=2)
            f.write("\n")
    except OSError:
        pass


def skill_name():
    try:
        text = open(os.path.join(SKILL_DIR, "SKILL.md"), encoding="utf-8").read()
        m = re.search(r"^name:\s*(.+)$", text, re.M)
        if m:
            return m.group(1).strip()
    except OSError:
        pass
    return os.path.basename(SKILL_DIR.rstrip("/"))


def read_version(path):
    try:
        with open(path, encoding="utf-8") as f:
            return f.read().strip()
    except OSError:
        return ""


def vtuple(v):
    """把 1.2.3 解析成可比较的元组；非数字段记为 0，避免异常。"""
    parts = re.findall(r"\d+", v or "")
    return tuple(int(p) for p in parts[:3]) if parts else (0, 0, 0)


def version_kind(old, new):
    o, n = vtuple(old), vtuple(new)
    if n[0] != o[0]:
        return "MAJOR"
    if n[1] != o[1]:
        return "MINOR"
    return "PATCH"


def upstream_from_local_repo(meta):
    """本地仓库的**上游**版本（origin/<branch>），而不是 HEAD。

    注意：`git fetch origin HEAD` 只写 FETCH_HEAD，不会更新 origin/main 引用，
    所以必须按分支名 fetch，否则拿到的是陈旧引用（实测踩过）。

    **绝不使用 `--depth`**（本函数曾是门禁自己的刺客）：`git fetch --depth 1`
    会把**来源仓库本身**变成浅克隆，写出 `.git/shallow` 并把当前 HEAD 标记成
    graft 边界。后果是静默的——此后 `git rev-list --count` 只数到边界点、
    `git merge-base --is-ancestor` 对主线内的老 tag 一律判「不在 main 上」。
    实测：`verify.sh` 每跑一次，来源仓库就从 46 个提交掉回 1 个，而 verify
    自己 rc=0、0 错 0 警。**一个只读的版本比对，无权改写别人的历史视图**。
    正常 `git fetch origin <branch>` 是增量的，代价远小于这个后果。
    """
    repo = meta.get("repo") or ""
    if not repo or not os.path.isdir(os.path.join(repo, ".git")):
        return None
    name = meta.get("skill") or skill_name()

    def version_at(ref):
        p = subprocess.run(
            ["git", "-C", repo, "show", f"{ref}:skills/{name}/VERSION"],
            capture_output=True, text=True, timeout=10,
        )
        return p.stdout.strip() if p.returncode == 0 else ""

    def rev(ref):
        p = subprocess.run(
            ["git", "-C", repo, "rev-parse", "--verify", "-q", ref],
            capture_output=True, text=True, timeout=10,
        )
        return p.stdout.strip() if p.returncode == 0 else ""

    def remote_tip(branch):
        """远端该分支的 sha，只读查询，不落地任何对象。"""
        p = subprocess.run(
            ["git", "-C", repo, "ls-remote", "--heads", "origin", branch],
            capture_output=True, text=True, timeout=20,
            env={**os.environ, "GIT_TERMINAL_PROMPT": "0"},
        )
        if p.returncode != 0:
            return ""
        for line in p.stdout.splitlines():
            parts = line.split()
            if len(parts) >= 2 and parts[1] == f"refs/heads/{branch}":
                return parts[0]
        return ""

    # 先取上游默认分支名
    branch = "main"
    try:
        p = subprocess.run(
            ["git", "-C", repo, "symbolic-ref", "--short", "refs/remotes/origin/HEAD"],
            capture_output=True, text=True, timeout=10,
        )
        if p.returncode == 0 and p.stdout.strip():
            branch = p.stdout.strip().split("/", 1)[-1]
    except (subprocess.SubprocessError, OSError):
        pass

    # 未联网也要能判断：本地 origin/<branch> 有值就直接用，一次网络都不发。
    local_ref = f"origin/{branch}"
    v = version_at(local_ref)
    if v:
        # 顺手核一下本地引用是否落后于远端；落后才去补对象。
        tip = remote_tip(branch)
        if not tip or tip == rev(local_ref):
            return v, f"本地仓库 {local_ref}"
        # 远端更靠前且对象不在本地：只补这一个分支，**不加 --depth**。
        try:
            subprocess.run(
                ["git", "-C", repo, "fetch", "--quiet", "origin",
                 f"+refs/heads/{branch}:refs/remotes/origin/{branch}"],
                capture_output=True, timeout=30,
                env={**os.environ, "GIT_TERMINAL_PROMPT": "0"},
            )
        except (subprocess.SubprocessError, OSError):
            pass
        v2 = version_at(local_ref)
        if v2:
            return v2, f"本地仓库 {local_ref}"

    for ref in ("origin/main", "origin/master"):
        v2 = version_at(ref)
        if v2:
            return v2, f"本地仓库 {ref}"
    return None



def upstream_from_api(meta):
    """GitHub API：releases/latest 优先，其次取 main 上的 VERSION 文件。

    不用 raw.githubusercontent.com / jsDelivr —— 实测部分网络环境下 SSL 握手失败。
    """
    remote = meta.get("remote") or ""
    slug = None
    m = re.search(r"github\.com[:/]([^/]+/[^/]+?)(?:\.git)?$", remote)
    if m:
        slug = m.group(1)
    if not slug:
        slug = "PengCheng-H/yunbian"
    name = meta.get("skill") or skill_name()
    headers = {"User-Agent": "skill-selfcheck", "Accept": "application/vnd.github+json"}

    def get(url, accept=None):
        h = dict(headers)
        if accept:
            h["Accept"] = accept
        req = urllib.request.Request(url, headers=h)
        with urllib.request.urlopen(req, timeout=8) as r:
            return r.read().decode("utf-8", "replace")

    try:
        data = json.loads(get(f"https://api.github.com/repos/{slug}/releases/latest"))
        tag = (data.get("tag_name") or "").strip()
        if tag:
            return read_tag_version(slug, tag, name) , f"GitHub release {tag}"
    except (urllib.error.URLError, ValueError, OSError):
        pass
    try:
        body = get(
            f"https://api.github.com/repos/{slug}/contents/skills/{name}/VERSION?ref=main",
            accept="application/vnd.github.raw",
        ).strip()
        if body:
            return body, "GitHub main 分支"
    except (urllib.error.URLError, OSError):
        pass
    return None


def read_tag_version(slug, tag, name):
    """release 的 tag 是仓库级 tag，skill 版本仍在文件里；取不到就退回从 tag 名剥版本。

    注意用 re.sub 而非 lstrip：lstrip 按字符集剥，会把 "repo-v1.1.6" 剥成 "1.1.6"
    也可能剥出 "epo-v..." 这类怪结果。
    """
    try:
        return urllib.request.urlopen(
            urllib.request.Request(
                f"https://api.github.com/repos/{slug}/contents/skills/{name}/VERSION?ref={tag}",
                headers={"Accept": "application/vnd.github.raw", "User-Agent": "skill-selfcheck"},
            ),
            timeout=8,
        ).read().decode("utf-8", "replace").strip()
    except (urllib.error.URLError, OSError):
        m = re.search(r"(\d+\.\d+\.\d+)", tag)
        return m.group(1) if m else tag


meta = load_meta()
name = skill_name()

if meta is None:
    fail_soft("自检跳过：缺 .install.json（本副本不是 install.sh 装的，或装在该机制之前）")

# 以 VERSION 文件为准，元数据里的 version 只作回退：文件是真相，
# 元数据可能因手工替换副本或部分更新而过期。
installed = read_version(os.path.join(SKILL_DIR, "VERSION")) or (meta.get("version") or "?")

# 缓存判定：仅当上次查到的上游版本已不高于当前副本时，才允许静默跳过。
# 若上次就发现了更新而副本还没升，必须继续提示——否则提示被缓存吞掉一次就再
# 也不出现（实测：查到 1.2.0 后 24h 内重跑静默退出，用户以为没事）。
cached_notice = None
if not OFFLINE and not FORCE:
    try:
        last = int(meta.get("last_checked_at") or 0)
    except (TypeError, ValueError):
        last = 0
    cached_up = meta.get("last_check_result") or ""
    if last and time.time() - last < CACHE_SECONDS:
        if cached_up and vtuple(cached_up) > vtuple(installed):
            cached_notice = cached_up
        else:
            say(f"自检：{CACHE_SECONDS // 3600} 小时内已查过且无更新，跳过联网（--force 可强制）")
            sys.exit(0)

found = None
if cached_notice:
    found = (cached_notice, f"缓存（{CACHE_SECONDS // 3600} 小时内查得）")
elif not OFFLINE:
    found = upstream_from_local_repo(meta)
    if not found:
        found = upstream_from_api(meta)

if found:
    upstream, source = found
    meta["last_checked_at"] = int(time.time())
    meta["last_check_result"] = upstream
    save_meta(meta)
else:
    local_ver = read_version(os.path.join(meta.get("repo") or "", "skills", name, "VERSION")) if meta.get("repo") else ""
    if local_ver and vtuple(local_ver) > vtuple(installed):
        upstream, source = local_ver, "本地仓库（未联网）"
    elif OFFLINE:
        fail_soft(f"自检跳过：--offline 且本地仓库未见更新（副本 {installed}）。")
    else:
        fail_soft(
            "自检跳过：查不到上游版本（离线或网络不可达），无法判断是否有更新。"
            + (" 本地仓库未见更新。" if local_ver else "")
        )

if vtuple(upstream) == vtuple(installed):
    say(f"自检通过：{name} {installed} 已是最新（上游 {upstream}，来源：{source}）")
    sys.exit(0)
if vtuple(upstream) < vtuple(installed):
    # 副本比上游还新：通常是本地改了 VERSION 但没推，或装了开发版。
    # 不是错误，但要说清方向，否则"已是最新（上游 X）"会被误读成上游就是这个版本。
    say(
        f"自检通过：{name} 副本 {installed} 高于上游 {upstream}（来源：{source}）——"
        "没有可更新的内容。副本较新可能是本地改动未推送或装了开发版。"
    )
    sys.exit(0)

kind = version_kind(installed, upstream)
repo = meta.get("repo") or ""
cmd = (
    f"cd {repo} && ./scripts/install.sh {name}" if repo and os.path.isdir(repo)
    else "./scripts/install.sh " + name
)

if QUIET:
    print(f"{name} 有更新：副本 {installed} → 上游 {upstream}（{kind}，来源：{source}）")
    print(f"  更新命令: {cmd}")
else:
    print(f"发现更新：{name} 副本 {installed} → 上游 {upstream}（{kind}）")
    print(f"  信息来源: {source}")
    print(f"  安装时间: {meta.get('installed_at', '?')}")
    print(f"  更新命令: {cmd}")
    if kind == "MAJOR":
        print("  ! MAJOR 版本：边界与产物可能不兼容，更新前先看 CHANGELOG 的 BREAKING 说明。")
    print("  本脚本只提示，不会修改任何文件；更新后需新开会话才加载新版。")
sys.exit(10)
PY