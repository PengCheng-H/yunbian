#!/usr/bin/env python3
"""
从 doc-kit 模板在目标项目生成工程文档体系骨架。

用法：
  python3 init_doc_system.py <目标项目根目录> [--name 项目名] [--mode full|lite] [--force]
  python3 init_doc_system.py <目标项目根目录> --audit          # 只读摸底，不写盘

行为：
  - 复制 assets/doc-kit 下全部模板到目标项目，替换 {{PROJECT_NAME}} 等占位符。
  - 默认不覆盖已存在的同名文件（除非 --force）。
  - --force 覆盖前，先把将被覆盖的文件快照到 <目标>/.doc-system-backup-<时间戳>/，
    并打印备份位置。覆盖已填内容是**不可逆**的：没有版本库的项目此前只能靠手抄，
    而有版本库的项目也得先 git checkout 才捞得回来。
  - --audit：存量项目接入的 A1 摸底。只读扫描既有 .md、代码模块、技术栈与 CI，
    输出盘点表草稿到 stdout（可重定向存盘），不创建/修改任何文件。
    处置决议（保留/合并/改写/废弃）必须人工判定，脚本不代劳。
  - 只新增文件，不改动业务代码；--mode lite 时跳过 ADR / 审计 / 帮助手册 / 配置 / 发布记录 /
    视觉方案，并把指向这些未生成产物的相对链接降级为纯文本（避免生成即死链）。
  - 模板可用 {{#full}}…{{/full}} / {{#lite}}…{{/lite}} 条件块按模式保留不同表述，
    条件块须写在同一行内（整行条件块在丢弃时连换行一起去掉）。
  - 输出生成清单与 TODO 提示。

注意 --force 的作用范围：它覆盖**模板生成的文件**（AGENTS.md / docs/ 下全部文档 /
  CLAUDE.md）。覆盖前一律先备份到 .doc-system-backup-<时间戳>/。
  业务代码、docs/ 下用户自建的文件不在模板清单里，--force 不会碰。
"""
from __future__ import annotations

import argparse
import datetime
import json
import posixpath
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

SKILL_ROOT = Path(__file__).resolve().parent.parent
KIT = SKILL_ROOT / "assets" / "doc-kit"

# 生成物里的版本台账。记录"这套骨架是哪一版 skill 生成的"，
# 否则 skill 升级后无法判断某个项目的 docs 是否需要迁移——
# 只能看出 skill 副本旧了，看不出项目骨架过不过时。
MANIFEST_REL = "docs/.doc-system.json"

# Claude Code 的入口文件名与 AGENTS.md 不同。这个指针文件让两者读到同一份规则，
# 同时**不复制内容**——复制就会产生第二份真源，改一处忘另一处。
# 刻意保持极短：它本身也在每次请求的常驻上下文里。
CLAUDE_POINTER = """\
# CLAUDE.md

**本文件不是规则本身，是入口指针。** 项目规则全部在 [`AGENTS.md`](./AGENTS.md)。

开工前请读：

1. `AGENTS.md` —— 项目规范、agent 边界、AI 工作流（**唯一真源**）
2. `docs/context.md` —— 当前实现状态快照

其余文档（`docs/WORKFLOW.md`、`docs/versions/`、`docs/design/` 等）**按阶段查**，不要开工时全读。
各文档「何时读」见 `AGENTS.md` §6 文档导航。

> 为什么这里是空的：把 `AGENTS.md` 的内容复制进本文件会产生两份规则，必然漂移。
> 想让本文件与 `AGENTS.md` 合体，可改用软链（`ln -sf AGENTS.md CLAUDE.md`），
> 代价是 Windows / zip 分发包 / 部分 IDE 不跟随软链——所以默认用指针。
"""


def skill_version() -> str:
    try:
        return (SKILL_ROOT / "VERSION").read_text(encoding="utf-8").strip()
    except OSError:
        return ""

LITE_SKIP = {
    "architecture/adr",
    "audit",
    "help",
    "config",
    "cicd/04-发布记录.md.tpl",
    "design/05-视觉方案.md.tpl",
    # 视觉资源目录：lite 模式不铺 design-src / mockups（重资产），
    # 但保留 export / icons / fonts / reference / ui-demo 的 README——
    # 图标与切图是编码必需品，缺了目录只能随手塞。
    "assets/design-src",
    "assets/mockups",
    "versions/assets",
}

# lite 模式下不会生成的产物（相对项目根）。指向这些位置的链接会被降级为纯文本，
# 否则生成的文档一落地就是死链（verify_doc_system.py 会全部报出来）。
LITE_SKIP_OUTPUTS = (
    "docs/config/",
    "docs/help/",
    "docs/audit/",
    "docs/architecture/adr/",
    "docs/cicd/04-发布记录.md",
    "docs/design/05-视觉方案.md",
    "docs/assets/design-src/",
    "docs/assets/mockups/",
    "docs/versions/assets/",
)

LINK_RE = re.compile(r"\[([^\]]*)\]\(([^)]*)\)")
EXTERNAL_PREFIXES = ("http://", "https://", "#", "mailto:", "/", "file:")

# 非界面项目（--ui no：纯后端 / CLI / SDK / 定时任务）不会生成的产物。
# 视觉方案与整套视觉资源目录都对它无意义——生成了只会是一堆填不动的空表与空目录。
UI_SKIP = {
    "assets",                    # docs/assets/ 整套（含 export 各载体层）
    "versions/assets",           # 版本归档截图——纯后端没有"界面长什么样"可归档
    "design/05-视觉方案.md.tpl",
}

UI_SKIP_OUTPUTS = (
    "docs/assets/",
    "docs/versions/assets/",
    "docs/design/05-视觉方案.md",
)

UI_NOTE = (
    "> **非界面项目**（`--ui no`）：本体系未生成 `design/05-视觉方案.md` 与 `assets/` 视觉资源目录，"
    "文中相关条目已改写为不涉界的表述。若后续增加界面（Web / 小程序 / 原生 App），"
    "用 `--ui yes` 重跑即可补齐。\n"
)

LITE_NOTE = (
    "> **lite 模式**：本体系未生成 `config/`、`help/`、`audit/`、`architecture/adr/`、"
    "`cicd/04-发布记录.md`、`design/05-视觉方案.md`，文中相关条目已改写为 lite 下可执行的落点。"
    "需要时改用完整模式重跑，或从 `eng-workflow` 模板单独补齐。\n"
)

# 模板条件块：{{#full}}…{{/full}} / {{#lite}}…{{/lite}} / {{#ui}}…{{/ui}} / {{#noui}}…{{/noui}}
# 整行只含一个条件块时，不匹配则整行删除（用于表格行）；行内使用时只替换片段。
# ui / noui 是第二维裁剪（项目是否涉界面），可与 full/lite 同时出现、可嵌套。
BLOCK_RE = re.compile(r"\{\{#(full|lite|ui|noui)\}\}|\{\{/(full|lite|ui|noui)\}\}")


def apply_mode(text: str, mode: str, where: str = "", ui: bool = True) -> str:
    """按模式裁掉条件块，保留匹配的分支。

    两个维度相互独立：
      - full / lite：生成范围（是否含 config/help/audit 等重目录）
      - ui / noui：项目是否涉界面（是否含视觉方案与 assets 资源目录）

    支持嵌套（如 {{#ui}}{{#full}}…{{/full}}{{/ui}}）：用栈扫描标记，
    逐层判断是否保留。被裁掉的分支整段丢弃，即使内部还有未匹配的标记也一并丢掉，
    不会误伤外层。这是必须的——嵌套时用单遍正则替换会先消解内层、
    外层因残留标记而报"未闭合"。

    - 整行只含一个块（如表格行）且该块被丢弃时，连换行一起去掉，避免表格被空行截断。
    - 处理后仍有残留（未闭合 / 跨行）视为模板写错，直接报错而非静默漏渲染。
    """
    keep = {"full": mode == "full", "lite": mode == "lite", "ui": ui, "noui": not ui}

    out: list[str] = []
    for line in text.splitlines(keepends=True):
        body = line.strip()
        # 整行单块：整行取舍（含换行），供表格行使用
        m = re.fullmatch(r"\{\{#(full|lite|ui|noui)\}\}(.*?)\{\{/\1\}\}", body)
        if m and "{{#" not in m.group(2):
            out.append(line.replace(body, m.group(2), 1) if keep[m.group(1)] else "")
            continue
        out.append(_resolve_line(line, keep))
    result = "".join(out)
    if "{{#" in result or "{{/" in result:
        raise ValueError(f"模板条件块未闭合或跨行（条件块须在同一行内闭合）: {where}")
    return result


def _resolve_line(line: str, keep: dict[str, bool]) -> str:
    """单行内的条件块解析：栈式扫描，支持嵌套。"""
    pieces: list[tuple[bool, str]] = []   # (是否保留, 文本片段)
    pos = 0
    stack: list[bool] = []                # 当前活跃的嵌套层是否保留
    for m in BLOCK_RE.finditer(line):
        if m.start() > pos:
            active = all(stack) if stack else True
            pieces.append((active, line[pos:m.start()]))
        if m.group(1):                    # 开标签
            stack.append(keep[m.group(1)])
        else:                             # 闭标签
            if not stack:
                raise ValueError(f"条件块闭合标记多余: {line.strip()[:60]}")
            stack.pop()
        pos = m.end()
    if stack:
        raise ValueError(f"条件块未闭合（须在同一行内闭合）: {line.strip()[:60]}")
    if pos < len(line):
        pieces.append((True, line[pos:]))
    kept = [t for ok, t in pieces if ok]
    result = "".join(kept)
    # 只处理「原本有内容、裁剪后变空」的行：连换行一起去掉。
    # 否则会留下一串空行——表格中间冒出空行会把表切断（Markdown 从此不再认
    # 后面的行是表格），比丢一行更难看。
    # 嵌套块走不到上面的整行快速路径，所以这个补丁是必需的：
    #   {{#ui}}{{#full}}| 05 | 视觉方案 |…|{{/full}}{{/ui}}
    # lite 下被裁掉，残留的 "\n" 就成了空行。
    # 注意必须区分模板里本来就有的空行（kept 为空但 line 也只有空白）——
    # 那些是正文分段，删了会把整篇挤成一坨。
    if not result.strip() and line.strip():
        return ""
    return result


def _under(path: str, prefixes: tuple[str, ...]) -> bool:
    p = path.rstrip("/")
    for pre in prefixes:
        if p == pre.rstrip("/") or (pre.endswith("/") and p.startswith(pre)):
            return True
    return False


def degrade_links(text: str, dst_rel: str, absent: tuple[str, ...]) -> str:
    """把指向「本模式不会生成的产物」的相对链接改为纯文本（保留标签文字）。

    不降级就会一落地就是死链——verify_doc_system.py 会全部报出来，
    而用户看到的是一堆本不该存在的断链警告。
    """
    base = posixpath.dirname(dst_rel)

    def repl(m: re.Match[str]) -> str:
        label, target = m.group(1), m.group(2).strip()
        if not target or target.startswith(EXTERNAL_PREFIXES) or " " in target:
            return m.group(0)
        resolved = posixpath.normpath(posixpath.join(base, target.split("#")[0]))
        return label if _under(resolved, absent) else m.group(0)

    return LINK_RE.sub(repl, text)


def absent_outputs(mode: str, ui: bool) -> tuple[str, ...]:
    """本模式下不会生成的产物路径集合（用于链接降级与断链豁免）。

    lite 与「非界面项目」是两类独立的裁剪，两者叠加时取并集。
    """
    out = list(LITE_SKIP_OUTPUTS) if mode == "lite" else []
    if not ui:
        out += list(UI_SKIP_OUTPUTS)
    return tuple(out)


def insert_note(text: str, note: str) -> str:
    """在首个一级标题之后插入说明块，便于读者一眼看出哪些目录被跳过。

    lite 与非界面两类说明可能同时存在，故按「一级标题后」逐次插入：
    后插入的排在前面，读起来是先总述后细节。
    """
    lines = text.splitlines(keepends=True)
    for i, line in enumerate(lines):
        if line.startswith("# "):
            return "".join(lines[: i + 1]) + "\n" + note + "".join(lines[i + 1 :])
    return note + text


def dst_rel_for(tpl_rel: str) -> str:
    """模板相对路径 → 生成后的相对路径（_root/ 放根目录，其余放 docs/，去掉 .tpl）。"""
    if tpl_rel.startswith("_root/"):
        dst_rel = tpl_rel[len("_root/"):]
    else:
        dst_rel = "docs/" + tpl_rel
    if dst_rel.endswith(".tpl"):
        dst_rel = dst_rel[:-4]
    return dst_rel


BACKUP_PREFIX = ".doc-system-backup-"


def fix_exec_bit(path: Path, dst_rel: str, repaired: list[str]) -> None:
    """给已存在的生成脚本补执行位（幂等）。

    只为修历史缺陷：1.14.0 及更早的生成器用 `write_text` 落 `.sh`，权限是 0644，
    而文档与 WORKFLOW.md 教的是 `./scripts/version-claim.sh claim ...`。
    陌生人第一次照文档走就会 `permission denied`，且错误信息完全指不到成因。

    只加执行位（0o111），不动读写位；文件内容一字不改，因此对用户已填的
    内容零风险。非 .sh 文件与已可执行的文件直接跳过。
    """
    if not dst_rel.endswith(".sh") or not path.is_file():
        return
    mode_bits = path.stat().st_mode
    if mode_bits & 0o111 == 0o111:
        return
    path.chmod(mode_bits | 0o111)
    repaired.append(dst_rel)


def install_git_hooks(target: Path, installed: list[str], skipped: list[str]) -> None:
    """把流程门禁 hook 装进目标仓库的 .git/hooks/（幂等，可重复运行）。

    为什么由生成器来装：`AGENTS.md` 里写的是「强制，不是建议」，但**文档没有执行力**。
    实测在生成后的项目里 `git commit -m "直接改 main"` 一路畅通——规则全靠 agent 自觉，
    而 agent 换一个会话就忘了。hook 是唯一能让「忘了」产生成本的东西。

    三处刻意保守：
    - 目标不是 git 仓库则跳过（不是错误：有人先建文档再 git init）。
    - 已有**非本工具安装**的 hook 不覆盖，先备份成 `<hook>.bak.<时间戳>`——
      别人写的 hook 可能做着别的事，悄悄盖掉等于删人家的代码。
    - 只写两个薄壳（`exec bash <root>/scripts/githook-gate.sh <stage>`），
      规则集中在 `scripts/githook-gate.sh` 一处，升级骨架时跟着升。
    """
    # 标记里的 skill 名改过一次（eng-doc-system → eng-workflow，repo-v1.1.48）。
    # 判定「是不是本工具装的」时必须**同时认新旧两种**：只认新名的话，老项目里
    # 由旧版写下的 hook 会被当成「别人的 hook」而备份一份——不丢东西，但会让人
    # 以为撞车了；只认旧名则新项目反而不认。写入一律用新名。
    mark = "# managed-by: install-hooks.sh (eng-workflow)"
    legacy_marks = ("# managed-by: install-hooks.sh (eng-doc-system)",)
    gate = target / "scripts" / "githook-gate.sh"
    if not gate.is_file():
        skipped.append(".git/hooks/pre-commit（缺少 scripts/githook-gate.sh）")
        return
    if not (target / ".git").exists():
        # worktree 里 .git 是文件而不是目录，用 git 自己判断更稳。
        probe = subprocess.run(["git", "-C", str(target), "rev-parse", "--git-common-dir"],
                               capture_output=True, text=True)
        if probe.returncode != 0:
            skipped.append(".git/hooks/（目标不是 git 仓库）")
            return
        hooks_dir = Path(probe.stdout.strip())
        if not hooks_dir.is_absolute():
            hooks_dir = target / hooks_dir
        hooks_dir = hooks_dir / "hooks"
    else:
        hooks_dir = target / ".git" / "hooks"

    hooks_dir.mkdir(parents=True, exist_ok=True)
    stamp = time.strftime("%Y%m%d%H%M%S")
    for stage in ("pre-commit", "pre-push"):
        dst = hooks_dir / stage
        if dst.exists():
            body = dst.read_text(encoding="utf-8", errors="replace")
            if not any(m in body for m in (mark,) + legacy_marks):
                bak = dst.with_name(f"{stage}.bak.{stamp}")
                shutil.copy2(dst, bak)
                print(f"  ! .git/hooks/{stage} 已存在且非本工具安装，已备份到 {bak.name}",
                      file=sys.stderr)
        dst.write_text(
            "#!/usr/bin/env bash\n"
            f"{mark}\n"
            "# 真实逻辑在 scripts/githook-gate.sh——升级骨架时自动跟着升级。\n"
            'root="$(git rev-parse --show-toplevel 2>/dev/null)" || exit 0\n'
            f'exec bash "$root/scripts/githook-gate.sh" {stage} "$@"\n',
            encoding="utf-8",
        )
        dst.chmod(0o755)
        installed.append(f".git/hooks/{stage}")


def prune_stale_outputs(target: Path, absent: tuple[str, ...], pruned: list[str],
                        old_mode: str = "full", old_ui: bool = True) -> None:
    """删掉「本模式不该有、但上一轮生成时留下了」的产物。

    为什么需要这一步：`--ui yes` 生成的项目改跑 `--ui no`（或 full 改跑 lite）时，
    生成器只负责"写该有的"，从来不负责"删不该有的"。结果是项目嘴上说
    "本项目不涉界面"，目录里却还躺着 `design/05-视觉方案.md` 和整套 `assets/`——
    **两份互相矛盾的信号**。实测踩到：芸编自身没有界面，`--ui no` 重跑后
    视觉方案 39 处 TODO 与 13 个空资源目录原样还在，verify 于是继续按
    "涉界面"提醒，永远消不掉。

    **只删仍未改动的模板产物**。判定方式是「拿旧参数重新渲染一遍，逐字节比对」——
    相等就是没人填过，可以删；不等说明用户写过东西，**一律保留**。
    生成器无权判断"你写的这份视觉方案已经没用了"，那必须由人决定。

    注意 old_mode / old_ui 必须是**上一轮**的参数（从台账读），不是本轮。
    用本轮参数去渲染比对永远不相等，于是什么都删不掉——这正是本函数第一版的错。
    """
    if not absent:
        return
    import shutil as _shutil

    def _is_untouched(f: Path) -> bool | None:
        """True=未改动可删；False=用户填过；None=找不到模板/读不了（保守不删）。"""
        tpl = _template_for_output(f, target)
        if tpl is None:
            return None
        try:
            cur = f.read_text(encoding="utf-8", errors="replace")
        except OSError:
            return None
        if not cur.strip():
            return True
        try:
            want = _render(tpl, old_mode, target.name,
                           f.relative_to(target).as_posix(), old_ui)
        except (OSError, ValueError):
            return None
        return cur == want

    for rel in absent:
        p = target / rel
        if not p.exists():
            continue
        if p.is_dir():
            files = [f for f in p.rglob("*") if f.is_file()]
            if not files:
                _shutil.rmtree(p)
                pruned.append(f"{rel.rstrip('/')}/（空目录）")
                continue
            verdicts = [(f, _is_untouched(f)) for f in files]
            deletable = [f for f, v in verdicts if v is True]
            kept_cnt = len(files) - len(deletable)
            if not deletable:
                continue
            for f in deletable:
                f.unlink()
            # 清掉因此变空的目录（含空子目录链）
            for d in sorted((x for x in p.rglob("*") if x.is_dir()),
                            key=lambda x: len(x.parts), reverse=True):
                if not any(d.iterdir()):
                    d.rmdir()
            if not any(p.iterdir()):
                p.rmdir()
                pruned.append(f"{rel.rstrip('/')}/（整目录，{len(deletable)} 个文件均未改动）")
            else:
                pruned.append(f"{rel.rstrip('/')}/（删 {len(deletable)} 个未改动的模板文件，"
                              f"保留 {kept_cnt} 个你填过的）")
        else:
            if _is_untouched(p) is True:
                p.unlink()
                pruned.append(rel)


def _template_for_output(path: Path, target: Path) -> Path | None:
    """反查某个产物文件对应的模板。找不到返回 None（不删来源不明的文件）。

    `dst_rel_for` 的正向映射是：`_root/x` → `x`，其余 `p` → `docs/p`，末尾去 `.tpl`。
    这里做逆运算，且必须覆盖两种命名（`x.tpl` 与 `x.md.tpl` 都存在）。
    """
    try:
        rel = path.relative_to(target).as_posix()
    except ValueError:
        return None

    cands: list[Path] = []
    if rel.startswith("docs/"):
        inner = rel[len("docs/"):]
        cands.append(KIT / (inner + ".tpl"))
        cands.append(KIT / (inner + ".md.tpl"))
    else:
        cands.append(KIT / "_root" / (rel + ".tpl"))
        cands.append(KIT / (rel + ".tpl"))
        cands.append(KIT / (rel + ".md.tpl"))
    for c in cands:
        if c.is_file():
            return c
    return None


def backup_before_force(target: Path, dst_rels: list[str]) -> Path | None:
    """--force 覆盖前，把将被覆盖的**已有文件**快照到备份目录。

    为什么必须有这一步：`--force` 是全量重生成，会把用户已经手填的
    context.md / changelog.md / AGENTS.md 等直接换回模板。实测一个
    "运行半年"的项目，6 个含真实内容的文件被覆盖成模板，**零备份**，
    而且脚本还接着打印"下一步：填充 TODO"。有版本库的能 git checkout 捞回来，
    没有版本库或未提交的就是**永久丢失**。

    备份目录放在项目根的 .doc-system-backup-<UTC 时间戳>/，保持原有的
    相对路径结构，便于整目录覆盖回去。只备份确实存在的文件——
    新建文件不需要备份，否则备份目录里会混入一堆模板副本，
    反而看不出哪些是真正被覆盖的用户内容。

    返回备份目录；没有任何文件被覆盖时返回 None（不留空目录）。
    """
    existing = []
    for rel in dst_rels:
        src = target / rel
        if src.is_file():
            existing.append((rel, src))
    if not existing:
        return None

    stamp = datetime.datetime.now(datetime.timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    backup_root = target / f"{BACKUP_PREFIX}{stamp}"
    # 同一秒内连跑两次（脚本重入）时不能撞车覆盖掉上一份备份
    seq = 1
    while backup_root.exists():
        backup_root = target / f"{BACKUP_PREFIX}{stamp}-{seq}"
        seq += 1

    for rel, src in existing:
        dst = backup_root / rel
        dst.parent.mkdir(parents=True, exist_ok=True)
        dst.write_bytes(src.read_bytes())

    (backup_root / "RESTORE.md").write_text(
        "# 覆盖前备份\n\n"
        f"生成时间：{stamp}（UTC）\n"
        f"被覆盖文件数：{len(existing)}\n\n"
        "本次 `--force` 全量重生成覆盖了下列文件的原有内容。要恢复某一个：\n\n"
        "```bash\n"
        "cp <本目录>/<相对路径> <项目根>/<相对路径>\n"
        "```\n\n"
        "要整批恢复（会覆盖回备份时的状态，之后的新改动会丢）：\n\n"
        "```bash\n"
        f"cd \"{backup_root.name}\" && find . -type f ! -name RESTORE.md "
        "-exec sh -c 'mkdir -p \"$0/$(dirname \"$1\")\" && cp \"$1\" \"$0/$1\"' .. {} \\;\n"
        "```\n\n"
        "确认无需恢复后，整个目录可以直接删掉（它不在文档索引里，不会被 verify 判为孤儿）。\n\n"
        "## 被覆盖的文件\n\n"
        + "\n".join(f"- `{rel}`" for rel, _ in existing)
        + "\n",
        encoding="utf-8",
    )
    return backup_root



# ---------------------------------------------------------------- A1 摸底（只读）

SCAN_SKIP_DIRS = {
    ".git", ".hg", ".svn", ".workbuddy", ".idea", ".vscode",
    "node_modules", "dist", "build", "out", "target", "vendor",
    ".venv", "venv", "env", "__pycache__", ".next", ".nuxt", ".cache",
}

STACK_FILES = {
    "package.json": "Node / 前端",
    "pnpm-lock.yaml": "pnpm",
    "yarn.lock": "Yarn",
    "pyproject.toml": "Python",
    "requirements.txt": "Python",
    "Pipfile": "Python",
    "go.mod": "Go",
    "Cargo.toml": "Rust",
    "pom.xml": "Java (Maven)",
    "build.gradle": "Java/Kotlin (Gradle)",
    "composer.json": "PHP",
    "Gemfile": "Ruby",
    "Dockerfile": "容器化",
    "docker-compose.yml": "Compose",
}

CI_FILES = (".gitlab-ci.yml", "Jenkinsfile", ".circleci", "azure-pipelines.yml", ".travis.yml")

LINK_RE_AUDIT = re.compile(r"\[[^\]]*\]\(([^)#\s]+)\)")


def _scan_files(root: Path) -> list[Path]:
    out: list[Path] = []
    for p in root.rglob("*"):
        if p.is_file() and not any(part in SCAN_SKIP_DIRS for part in p.relative_to(root).parts):
            out.append(p)
    return out


def _referenced(root: Path, md_files: list[Path]) -> set[Path]:
    """哪些文件被其他 .md 的相对链接引用过（用于识别孤儿文档）。

    链接指向目录时（如 `./prd/`），该目录下的 README.md 视为被引用——
    这是本体系的索引惯例，否则每个子目录 README 都会被误报成孤儿。
    """
    refs: set[Path] = set()
    for md in md_files:
        try:
            text = md.read_text(encoding="utf-8", errors="replace")
        except OSError:
            continue
        for raw in LINK_RE_AUDIT.findall(text):
            if raw.startswith(("http://", "https://", "mailto:", "file:", "/")):
                continue
            try:
                resolved = (md.parent / raw).resolve()
            except OSError:
                continue
            refs.add(resolved)
            if resolved.is_dir():
                refs.add(resolved / "README.md")
    return refs


def _render(tpl: Path, mode: str, name: str, dst_rel: str, ui: bool = True) -> str:
    """按模板渲染出一份预期产物，用于判断某文件是否「本体系生成且未被改动」。"""
    text = tpl.read_text(encoding="utf-8")
    text = apply_mode(text, mode, where=tpl.name, ui=ui)
    text = text.replace("{{PROJECT_NAME}}", name).replace("{{TARGET}}", name)
    absent = absent_outputs(mode, ui)
    if absent:
        text = degrade_links(text, dst_rel, absent)
    if dst_rel == "docs/README.md":
        if mode == "lite":
            text = insert_note(text, LITE_NOTE)
        if not ui:
            text = insert_note(text, UI_NOTE)
    return text


def _infer_names(target: Path) -> list[str]:
    """推断项目名候选：目录名 + 从既有 AGENTS.md / docs/README.md 标题反读。

    生成时可能用了 --name，与目录名不同；只用目录名比对会把所有产物误判成"已改动"。
    """
    names = [target.name]
    patterns = (
        ("AGENTS.md", re.compile(r"^#\s+AGENTS\.md\s*[—\-]\s*(.+?)\s*AI\s*编程助手指南")),
        ("docs/README.md", re.compile(r"^#\s+(.+?)\s*文档中心")),
    )
    for rel, pat in patterns:
        p = target / rel
        if not p.is_file():
            continue
        try:
            for line in p.read_text(encoding="utf-8", errors="replace").splitlines()[:10]:
                m = pat.match(line.strip())
                if m and m.group(1) not in names:
                    names.append(m.group(1))
        except OSError:
            continue
    return names


def _is_generated(path: Path, tpl: Path, dst_rel: str, names: list[str]) -> bool:
    try:
        actual = path.read_text(encoding="utf-8")
    except (OSError, UnicodeDecodeError):
        return False
    for name in names:
        for mode in ("full", "lite"):
            for ui in (True, False):
                try:
                    if _render(tpl, mode, name, dst_rel, ui=ui) == actual:
                        return True
                except ValueError:
                    continue
    return False


def _first_heading(path: Path) -> str:
    try:
        for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
            if line.startswith("#"):
                return line.lstrip("#").strip()[:40]
    except OSError:
        pass
    return ""


def run_audit(target: Path) -> int:
    """A1 摸底：只读扫描，输出盘点表草稿。不写任何文件。"""
    files = _scan_files(target)
    md_files = [p for p in files if p.suffix.lower() in (".md", ".mdx")]
    referenced = _referenced(target, md_files)
    tpl_by_output = {dst_rel_for(s.relative_to(KIT).as_posix()): s for s in KIT.rglob("*") if s.is_file()}
    names = _infer_names(target)

    stacks = [f"{label}（{name}）" for name, label in STACK_FILES.items() if (target / name).exists()]
    ci = [n for n in CI_FILES if (target / n).exists()]
    if (target / ".github/workflows").is_dir():
        ci.insert(0, ".github/workflows")

    dirs: dict[str, list[Path]] = {}
    for p in files:
        parts = p.relative_to(target).parts
        if len(parts) < 2:  # 根目录单文件（package.json 等）不算模块
            continue
        top = parts[0]
        if top == "docs" or top.startswith(".") or p.suffix.lower() in (".md", ".mdx"):
            continue
        dirs.setdefault(top, []).append(p)

    print(f"# {target.name} 接入盘点草稿（A1 摸底）\n")
    print("> 由 `init_doc_system.py --audit` 只读生成，**未创建或修改任何文件**。")
    print("> 处置决议（保留 / 合并 / 改写 / 废弃）须人工判定，脚本不代劳。\n")

    print("## 扫描概况\n")
    print("| 项 | 值 |")
    print("|---|---|")
    print(f"| 目标目录 | `{target}` |")
    print(f"| 既有 Markdown | {len(md_files)} 个 |")
    print(f"| 代码模块（顶层目录） | {len(dirs)} 个 |")
    print(f"| 技术栈信号 | {'、'.join(stacks) if stacks else '未识别'} |")
    print(f"| CI 配置 | {'、'.join(ci) if ci else '未发现'} |")
    already = (target / "docs/WORKFLOW.md").exists() and (target / "docs/README.md").exists()
    print(f"| 是否已接入过 | {'是（已有 docs/WORKFLOW.md）' if already else '否'} |")
    print()

    print("## 1. 既有文档盘点（草稿）\n")
    print("| # | 既有文件 | 行数 | 首标题 | 被索引引用 | 建议去向 |")
    print("|---|---|---|---|---|---|")
    rows: list[tuple[str, str]] = []  # (rel, 分类)
    for i, md in enumerate(sorted(md_files), 1):
        rel = md.relative_to(target).as_posix()
        n = len(md.read_text(encoding="utf-8", errors="replace").splitlines())
        head = _first_heading(md) or "—"
        ref = "是" if md.resolve() in referenced else "**否**"
        tpl = tpl_by_output.get(rel)
        if tpl is not None and _is_generated(md, tpl, rel, names):
            hint, key = "本体系生成（未改动，无需处置）", "generated"
        elif tpl is not None:
            hint, key = "**已改动**：与模板同名但内容不同，需人判废", "modified"
        elif "/" not in rel:
            hint, key = "项目根文档（不属 docs/ 体系，按需保留）", "root"
        elif md.resolve() not in referenced:
            hint, key = "**孤儿**：无索引引用，需人判废", "orphan"
        else:
            hint, key = "待判定", "ok"
        rows.append((rel, key))
        print(f"| {i} | `{rel}` | {n} | {head} | {ref} | {hint} |")
    if not md_files:
        print("| - | （无既有 Markdown） | - | - | - | - |")
    print()

    print("## 2. 代码模块（反推来源）\n")
    print("| 顶层目录 | 文件数 | 主要类型 | 反推落点 |")
    print("|---|---|---|---|")
    for d in sorted(dirs, key=lambda k: -len(dirs[k]))[:20]:
        ps = dirs[d]
        exts: dict[str, int] = {}
        for p in ps:
            exts[p.suffix.lower() or "(无)"] = exts.get(p.suffix.lower() or "(无)", 0) + 1
        top_ext = ", ".join(f"{k}×{v}" for k, v in sorted(exts.items(), key=lambda kv: -kv[1])[:3])
        print(f"| `{d}/` | {len(ps)} | {top_ext} | `architecture/01-系统架构.md` |")
    if not dirs:
        print("| （未发现代码目录） | - | - | - |")
    print()

    modified = [rel for rel, k in rows if k == "modified"]
    orphan = [rel for rel, k in rows if k == "orphan"]
    generated = [rel for rel, k in rows if k == "generated"]
    print("## 3. 需要你决定的事\n")
    if generated:
        print(f"- {len(generated)} 个文件与本体系模板完全一致 → 已接入且未改动，**无需处置**（`--force` 重跑才会覆盖）。")
    if modified:
        print(f"- **{len(modified)} 个文件与模板同名但内容已被改动** → 这是真实的双真源风险，逐个判定保留/合并/改写/废弃：")
        for rel in modified:
            print(f"  - `{rel}`")
    if orphan:
        print(f"- **{len(orphan)} 个文件无任何索引引用** → 接入后仍是孤儿，要么挂进索引（保留），要么并入他处（合并）：")
        for rel in orphan[:10]:
            print(f"  - `{rel}`")
        if len(orphan) > 10:
            print(f"  - ...另有 {len(orphan) - 10} 个")
    if not modified and not orphan:
        print("- 无改动冲突、无孤儿文档，可直接 `init` 后填 A2 盘点表。")
    print()
    print("## 4. 下一步\n")
    print("1. 把本表补全（含「去向」列）存为 `docs/adoption/00-接入盘点.md`，可先重定向：")
    print("   ```")
    print(f"   python3 init_doc_system.py {target} --audit > /tmp/adoption-draft.md")
    print("   ```")
    print("2. 跑 `init_doc_system.py` 生成骨架，把草稿并入盘点表。")
    print("3. 按 `references/adoption.md` 的 A3 由人确认判废决议，再执行 A4 反推。")
    print("4. `verify_doc_system.py` 校准，孤儿文档为 0 才算接入完成。")
    return 0


def write_manifest(target: Path, name: str, mode: str, created: list[str], kept: list[str],
                   force: bool = False, ui: bool = True) -> None:
    """写 docs/.doc-system.json，记录生成时的 skill 版本与项目形态。

    语义：
      - version 是"这套骨架当前所处版本"。
      - --force 全量重生成 → version 更新为当前 skill 版本。
      - 不加 --force 且已有台账 → 保留原 version（骨架仍是旧版混着新补的文件），
        但在 history 里追加一条，注明本次只补了哪些、保留了多少，不做虚假升级。
      - ui 记录"这个项目涉不涉及界面"。verify 据此决定要不要提醒补视觉方案与资源目录，
        而不是对所有项目一律警告（纯后端项目被提醒视觉规范是噪音）。
    """
    path = target / MANIFEST_REL
    now = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    cur = skill_version()

    old = None
    if path.is_file():
        try:
            old = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            old = None

    entry = {
        "version": cur,
        "mode": mode,
        "ui": ui,
        "generated_at": now,
        "created": len(created),
        "kept": len(kept),
        "note": ("首次生成" if old is None
                 else ("force 全量重生成" if force else "增量补齐（未覆盖已存在文件）")),
    }

    if old is None:
        manifest = {"skill": "eng-workflow", "project": name, "version": cur,
                    "mode": mode, "ui": ui, "generated_at": now, "history": [entry]}
    else:
        manifest = dict(old)
        manifest["skill"] = "eng-workflow"
        manifest.setdefault("project", name)
        # mode / ui 是「项目当前形态」而非「本次调用参数」：只要调用方显式给了，
        # 就该更新。此前只在 --force 时更新，导致 `--ui no` 重跑后顶层 ui 仍是 true，
        # verify 继续按"涉界面"校验并要求视觉方案，而视觉方案已被裁掉——项目永远无法收敛。
        # version 仍只在 --force 时更新（那是"骨架整体版本"，增量补文件不算升级）。
        if force or manifest.get("mode") != mode:
            manifest["mode"] = mode
        if force or bool(manifest.get("ui", True)) != ui:
            manifest["ui"] = ui
        if force:
            manifest["version"] = cur
            manifest["generated_at"] = now
        hist = manifest.get("history")
        manifest["history"] = (hist if isinstance(hist, list) else []) + [entry]

    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def main() -> int:
    ap = argparse.ArgumentParser(description="Initialize an engineering doc system from templates")
    ap.add_argument("target", help="target project root directory")
    ap.add_argument("--name", default=None, help="project name (default: target dir name)")
    ap.add_argument("--mode", choices=["full", "lite"], default="full")
    ap.add_argument("--ui", choices=["yes", "no"], default=None,
                    help="项目是否涉及界面（浏览器端前端 / 小程序 / 原生 App）。"
                         "no 时不生成 05-视觉方案.md 与 assets/ 资源目录；"
                         "不指定则视为 yes（涉界面是更常见的情形，且缺了比多了更难补救）")
    ap.add_argument("--force", action="store_true",
                    help="overwrite existing files（覆盖前会先把原文件备份到 "
                         ".doc-system-backup-<时间戳>/，覆盖已填内容不可逆）")
    ap.add_argument("--no-claude", action="store_true",
                    help="不生成 CLAUDE.md 指针文件（默认生成：Claude Code 只读 CLAUDE.md，不读 AGENTS.md）")
    ap.add_argument("--no-hooks", action="store_true",
                    help="不安装流程门禁 git hook（默认安装：AGENTS.md §8 写的是强制，"
                         "而文档本身没有执行力，直接提交 main 不会被拦）")
    ap.add_argument("--audit", action="store_true",
                    help="只读摸底：扫描既有文档/代码并输出盘点表草稿，不写任何文件")
    args = ap.parse_args()
    # 未指定 --ui 时按「涉界面」处理：绝大多数要建文档体系的项目都有界面，
    # 而少生成一套资源目录后再补，比多生成几个 README 麻烦得多。
    # 但一旦显式给 --ui no，就按非界面裁剪并写进台账，后续不再对它念叨视觉规范。
    args.ui = (args.ui or "yes") == "yes"

    # 项目名防护：`--name ""` / `--name "  "` 此前静默通过，生成的文档标题、
    # 台账里的项目名全是空的。显式给了就该是有效名字，不能和"未传"混为一谈
    # （未传时 args.name is None，回退到目录名，这是合法的）。
    if args.name is not None and not args.name.strip():
        print(
            "ERROR: --name 不能为空或全是空白；不指定时会用目标目录名作为项目名。",
            file=sys.stderr,
        )
        return 2

    # 空路径防护：Path("") / Path(".") 都能 resolve 成当前目录，是合法目录，
    # 于是"目标存在"检查会放行，把骨架写进调用者的工作目录（实测真的发生过，
    # 一次测试把 16 个文件写进了仓库根）。这里必须先拦，且要拦得比 is_dir 早。
    raw = (args.target or "").strip()
    if raw in ("", ".", "./", ".\\"):
        print(
            "ERROR: 目标路径不能为空、不能是当前目录（. / ./）——\n"
            "       这会直接在调用者的工作目录里生成文档骨架。\n"
            "       请显式给出项目根目录，例如：init_doc_system.py /path/to/project",
            file=sys.stderr,
        )
        return 2

    target = Path(raw).expanduser().resolve()
    if not target.is_dir():
        print(f"ERROR: target is not a directory: {target}", file=sys.stderr)
        return 2

    # --audit 是只读摸底，必须在下面的写入防护之前放行：
    # 接入存量项目时的目标本来就是"某个项目的仓库根"，挡掉就没法用了。
    if args.audit:
        return run_audit(target)

    # 家目录 / 文件系统根：写进去会污染整台机器，无条件拒绝（不给 --force 例外，
    # 免得"覆盖已存在文件"这个开关被当成"我确定要写坏系统"用）。
    if target == Path.home().resolve() or target == Path(target.anchor):
        print(
            f"ERROR: 目标是家目录或文件系统根：{target}\n"
            "       几乎不可能是项目根，拒绝在此生成文档骨架。请改传具体项目目录。",
            file=sys.stderr,
        )
        return 2

    # skill 自身所在的仓库：往里生成等于把模板塞进自己的源码树（实测踩过一次，
    # 一次测试因空变量把 16 个文件写进了本仓库根目录）。
    # 新旧目录名都认：改名（eng-doc-system → eng-workflow）后，别人手里可能还留着
    # 旧克隆或旧 worktree，只认新名会让这道防呆在那份仓库上失效——而它存在的
    # 理由恰恰是「一次实测把 16 个文件写进了本仓库根目录」，失效代价很高。
    _self_names = ("eng-workflow", "eng-doc-system")
    _self_hit = next((n for n in _self_names
                      if (target / "skills" / n / "SKILL.md").is_file()), None)
    if _self_hit:
        print(
            f"ERROR: 目标是本 skill（{_self_hit}）自身的仓库：{target}\n"
            "       这里已经是模板源头，不应再生成骨架。请指定别的项目目录。",
            file=sys.stderr,
        )
        return 2

    if not KIT.is_dir():
        print(f"ERROR: template kit missing: {KIT}", file=sys.stderr)
        return 2

    name = args.name.strip() if args.name else target.name
    created, kept, skipped, repaired, pruned = [], [], [], [], []
    hooks_installed, hooks_skipped = [], []

    # 上一轮的参数：清理陈旧产物时要拿它渲染比对（用本轮参数永远比不相等）。
    old_mode, old_ui = "full", True
    _old_manifest = target / MANIFEST_REL
    if _old_manifest.is_file():
        try:
            _om = json.loads(_old_manifest.read_text(encoding="utf-8"))
            old_mode = _om.get("mode") or "full"
            old_ui = bool(_om.get("ui", True))
        except (OSError, ValueError):
            pass

    # --force 会全量重生成，把用户已填的内容换回模板。先算出「内容真的会变」的清单并备份，
    # 再动任何文件——顺序反了就等于"先毁再备份"。
    #
    # 只备份内容有差异的文件：模板原样未动的文件覆盖回去也没损失，
    # 把它们一起备份会让备份目录塞进几十个模板副本，反而看不出哪些是真被改过的。
    backup_root = None
    if args.force:
        would_overwrite = []
        for src in sorted(KIT.rglob("*")):
            if not src.is_file():
                continue
            rel = src.relative_to(KIT).as_posix()
            if args.mode == "lite" and any(rel.startswith(s) or rel == s for s in LITE_SKIP):
                continue
            if not args.ui and any(rel.startswith(s) or rel == s for s in UI_SKIP):
                continue
            dst_rel = dst_rel_for(rel)
            dst = target / dst_rel
            if not dst.is_file():
                continue
            try:
                rendered = _render(src, args.mode, name, dst_rel, args.ui)
            except ValueError as exc:
                print(f"ERROR: {exc}", file=sys.stderr)
                return 2
            if dst.read_text(encoding="utf-8", errors="replace") != rendered:
                would_overwrite.append(dst_rel)
        backup_root = backup_before_force(target, would_overwrite)

    for src in sorted(KIT.rglob("*")):
        if not src.is_file():
            continue
        rel = src.relative_to(KIT).as_posix()
        # 两套独立的裁剪：lite（轻量）与非界面（--ui no）。
        if args.mode == "lite" and any(rel.startswith(s) or rel == s for s in LITE_SKIP):
            skipped.append(rel)
            continue
        if not args.ui and any(rel.startswith(s) or rel == s for s in UI_SKIP):
            skipped.append(rel)
            continue

        # _root/ 下的模板放项目根目录（AGENTS.md / DEPLOYMENT.md），
        # 其余全部放 docs/ 下，避免覆盖项目已有 README.md。
        dst_rel = dst_rel_for(rel)

        dst = target / dst_rel
        if dst.exists() and not args.force:
            kept.append(dst_rel)
            # 旧版本生成器落的 .sh 是 0644（缺陷，已在上面修）。存量项目重跑一次
            # 应当顺手修好，否则用户必须手动 chmod 才能用文档里写的 `./scripts/...`。
            # 只加执行位、不碰读写位，也不动文件内容，属安全修补。
            fix_exec_bit(dst, dst_rel, repaired)
            continue

        dst.parent.mkdir(parents=True, exist_ok=True)
        text = src.read_text(encoding="utf-8")
        try:
            text = apply_mode(text, args.mode, where=rel, ui=args.ui)
        except ValueError as exc:
            print(f"ERROR: {exc}", file=sys.stderr)
            return 2
        text = text.replace("{{PROJECT_NAME}}", name).replace("{{TARGET}}", name)
        absent = absent_outputs(args.mode, args.ui)
        if absent:
            text = degrade_links(text, dst_rel, absent)
        if dst_rel == "docs/README.md":
            if args.mode == "lite":
                text = insert_note(text, LITE_NOTE)
            if not args.ui:
                text = insert_note(text, UI_NOTE)
        dst.write_text(text, encoding="utf-8")
        # 生成的 .sh 必须可执行。文档里教的是 `./scripts/version-claim.sh claim ...`，
        # 而 write_text 落盘是 0644——陌生人照 README 走第二步就吃
        # `permission denied`，且报错信息完全指不到"是安装器忘了加执行位"。
        # 模板文件在仓库里本身是 0644（.tpl 不需要可执行），所以只能在这里补。
        if dst_rel.endswith(".sh"):
            mode_bits = dst.stat().st_mode
            dst.chmod(mode_bits | 0o111)
        created.append(dst_rel)

    # Claude Code 读 CLAUDE.md，不读 AGENTS.md。不生成这个指针，精心写的边界规则
    # 在 Claude Code 里根本不会被加载——这是"规则写了但没生效"的隐形故障。
    # 用纯文本指针而不是符号链接：软链在 Windows、zip 分发包、部分 Web IDE 与
    # 代码审查视图里会丢或不被跟随，而指针文件处处可读、diff 里也看得见。
    if not args.no_claude:
        claude = target / "CLAUDE.md"
        if claude.exists() and not args.force:
            kept.append("CLAUDE.md")
        else:
            claude.parent.mkdir(parents=True, exist_ok=True)
            claude.write_text(CLAUDE_POINTER, encoding="utf-8")
            created.append("CLAUDE.md")

    # 反过来：本模式不生成的产物，如果上一轮留下来了，要清掉。
    # 放在写台账之前——先清掉"不该有的"，再记"现在是什么状态"，
    # 否则台账说"不涉界面"而文件还在，两份信号互相矛盾。
    prune_stale_outputs(target, absent_outputs(args.mode, args.ui), pruned,
                        old_mode=old_mode, old_ui=old_ui)

    # 流程门禁：文档里写「强制」不等于强制。装在写台账之前——hook 装不上时，
    # 台账里「已接入」的状态就说不清是哪种接入。
    if not args.no_hooks:
        install_git_hooks(target, hooks_installed, hooks_skipped)

    write_manifest(target, name, args.mode, created, kept, force=args.force, ui=args.ui)

    print(f"工程文档体系已生成到: {target}")
    print(f"项目名: {name}   模式: {args.mode}   涉界面: {'是' if args.ui else '否'}   "
          f"skill 版本: {skill_version() or '?'}")
    print(f"版本台账: {MANIFEST_REL}")
    if backup_root is not None:
        covered = len(list((backup_root).rglob("*"))) - 1  # 减去 RESTORE.md
        print(f"\n⚠️  --force 已覆盖 {covered} 个原有文件，覆盖前已备份到:")
        print(f"     {backup_root}")
        print(f"     恢复方法见 {backup_root.name}/RESTORE.md（确认无需恢复可整个目录删掉）")
    print(f"\n新建 {len(created)} 个文件:")
    for f in created:
        print(f"  + {f}")
    if kept:
        print(f"\n保留 {len(kept)} 个已存在文件（未覆盖，用 --force 强制）:")
        for f in kept:
            print(f"  = {f}")
    if skipped:
        print(f"\n模式 lite 跳过 {len(skipped)} 项:")
        for f in skipped:
            print(f"  - {f}")
    if repaired:
        print(f"\n顺手修好 {len(repaired)} 个脚本的执行位（历史缺陷，内容未改）:")
        for f in repaired:
            print(f"  + {f}  → 现在可以直接 ./{f} 运行")
    if pruned:
        print(f"\n清掉 {len(pruned)} 项本模式不该有的陈旧产物（只删未改动的模板副本）:")
        for f in pruned:
            print(f"  - {f}")
    if hooks_installed:
        print(f"\n安装 {len(hooks_installed)} 个流程门禁 hook（AGENTS.md §8.3）:")
        for f in hooks_installed:
            print(f"  + {f}  → 在 main 上直接提交、提交信息无版本号、推送未登记 tag 都会被拒绝")
        print("     应急逃生口见 AGENTS.md §8.3；卸载：./scripts/install-hooks.sh --remove")
    for why in hooks_skipped:
        print(f"\n跳过流程门禁 hook：{why}")
        print("     hook 需要 git 仓库；git init 后跑 ./scripts/install-hooks.sh 补装。")
    print("\n下一步：")
    if kept:
        print("  0. ⚠️ 检测到既有文件（存量项目）：不要到此为止。先跑")
        print(f"     python3 init_doc_system.py {target} --audit")
        print("     按 references/adoption.md 的 A1–A5 完成盘点与判废，")
        print("     否则旧索引与新骨架并存，等于两份真源。")
    print("  1. 填充 <!-- TODO --> 标记处（技术栈、命令、配置键、业务模块）。")
    print("  2. 存量项目：填 docs/adoption/00-接入盘点.md，每个旧文档选定去向。")
    print("  3. 按 AGENTS.md §7 登记设计与实际的偏离。")
    print("  4. 运行 verify_doc_system.py 验收。")
    print("  5. 需要在线阅读/知识库时，参考 skill 的 references/online-reading.md 与 knowledge-base.md。")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
