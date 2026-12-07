#!/usr/bin/env bash
# CHANGELOG 结构校验：让「机器读得懂」成为门禁，而不是靠人眼看。
#
# 为什么需要它：RELEASE 正文与 release.sh 的 tag 消息都从 CHANGELOG 派生。
# 一旦某条标题写错（缺方括号、日期格式不对、tag 名打错），派生逻辑会静默取到
# 别的内容，或者干脆取不到、退回一句没信息量的话——**没有任何报错**。
# 这正是本仓库反复修的那类「静默失效」，所以校验必须机器做。
#
# 用法：
#   ./scripts/verify-changelog.py            # 校验仓库根 CHANGELOG.md
#   ./scripts/verify-changelog.py --verbose  # 额外列出已申明的历史特例（默认静默）
#   ./scripts/verify-changelog.py FILE       # 校验指定文件（自测用）
#   ./scripts/verify-changelog.py --tag NAME # 额外校验该 tag 必须有条目
#
# 关于两种「不是错误」的提示，语义不同，处理方式也不同：
#   ⚠ 待处理提示：正常中间态（如最新条目尚未打 tag），发版后自行消失。
#   · 已申明的历史特例：已决策、永久不会消失（如 v1.1.7/8/9 不打 tag 补标）。
#     这类默认**不打印**——恒定噪音会让警告数量失去意义，真正的警告被淹没。
#
# 退出码：0 通过 / 1 校验失败 / 2 参数错误

import re
import subprocess
import sys
from pathlib import Path

# 标题必须严格是这个形状：`## [repo-vX.Y.Z] - YYYY-MM-DD`
# 不允许 `## repo-v1.0.0`（缺方括号）或 `## [repo-v1.0.0] 2026-01-01`（缺破折号），
# 因为 release.sh 与建 Release 的脚本都按这个形状取正文。
HEADING = re.compile(r"^## \[(repo-v(\d+)\.(\d+)\.(\d+))\] - (\d{4}-\d{2}-\d{2})$")

# 一个条目「有效」的最低要求：至少一行 `- ` 开头的顶层条目。
# release.sh 的 derive_msg() 只认 `^[-*] `，没有 bullet 的条目会派生出空消息。
BULLET = re.compile(r"^[-*] ")


def parse(text):
    """切分条目。返回 [(tag, version_tuple, date, body_lines), ...]，按文件顺序。"""
    sections = []
    cur = None
    for line in text.splitlines():
        m = HEADING.match(line)
        if m:
            if cur:
                sections.append(cur)
            cur = {
                "tag": m.group(1),
                "ver": (int(m.group(2)), int(m.group(3)), int(m.group(4))),
                "date": m.group(5),
                "body": [],
                "raw": line,
            }
            continue
        # 任何以 `## ` 开头但不是合法标题的行，都是写坏的标题
        if line.startswith("## "):
            if cur:
                cur["body"].append(line)
            # 记下来，稍后统一报错
            sections.append({"bad_heading": line})
            continue
        if cur:
            cur["body"].append(line)
    if cur:
        sections.append(cur)
    return sections


def main(argv):
    args = [a for a in argv[1:]]
    if args and args[0] in ("-h", "--help"):
        print(__doc__ or "verify-changelog.py")
        return 0

    # --verbose：把「已决策的永久历史事实」也列出来（默认静默）。
    # 为什么要这条：v1.1.7/8/9 的 tag 永远不会有（已决策不补标），若每次都打印
    # 警告，就等于养着 3 条**永远消不掉**的警告——真正的警告会被这 3 条淹没。
    # 警告的价值在于「数量有意义」，恒定的噪音会让它失值。
    verbose = False
    args = [a for a in args if a != "--verbose"]
    if "--verbose" in argv[1:]:
        verbose = True

    expect_tag = None
    if len(args) >= 2 and args[0] == "--tag":
        expect_tag = args[1]
        args = args[2:]
    elif args and args[0] == "--tag":
        print("✗ --tag 需要一个值", file=sys.stderr)
        return 2

    if len(args) > 1:
        print(f"✗ 参数过多：{args}", file=sys.stderr)
        return 2

    if args:
        path = Path(args[0])
        explicit_file = True
    else:
        explicit_file = False
        root = subprocess.run(
            ["git", "rev-parse", "--show-toplevel"],
            capture_output=True, text=True,
        )
        if root.returncode != 0:
            print("✗ 不在 git 仓库内，且未指定文件", file=sys.stderr)
            return 2
        path = Path(root.stdout.strip()) / "CHANGELOG.md"

    if not path.is_file():
        print(f"✗ 找不到 {path}", file=sys.stderr)
        return 2

    text = path.read_text(encoding="utf-8")
    sections = parse(text)

    errs = []
    warns = []
    quiet_notes = []

    # ---- 1. 标题语法 ----
    for s in sections:
        if "bad_heading" in s:
            errs.append(
                f"标题格式非法：{s['bad_heading']!r}"
                f"（应为 `## [repo-vX.Y.Z] - YYYY-MM-DD`）"
            )

    good = [s for s in sections if "bad_heading" not in s]

    # ---- 2. 正文必须有可派生的条目 ----
    for s in good:
        bullets = [ln for ln in s["body"] if BULLET.match(ln)]
        if not bullets:
            errs.append(
                f"[{s['tag']}] 没有任何 `- ` 条目；"
                f"release.sh 会派生出空 tag 消息"
            )

    # ---- 3. 倒序（新条目在上）----
    for prev, cur in zip(good, good[1:]):
        if cur["ver"] > prev["ver"]:
            errs.append(
                f"顺序错误：[{cur['tag']}] 比上面的 [{prev['tag']}] 新，应为倒序"
            )

    # ---- 4. 重复 tag ----
    seen = {}
    for s in good:
        if s["tag"] in seen:
            errs.append(f"重复条目：[{s['tag']}] 出现多次（第 {seen[s['tag']]+1} 次起）")
        seen.setdefault(s["tag"], 0)
        seen[s["tag"]] += 1

    # ---- 5. 日历日期合法性（不只看格式）----
    import datetime
    for s in good:
        try:
            datetime.date.fromisoformat(s["date"])
        except ValueError:
            errs.append(f"[{s['tag']}] 日期不存在：{s['date']}")

    # ---- 6. 明确声明未打 tag 的条目要标注原因 ----
    # v1.1.7/8/9 是历史特例：CHANGELOG 有条目但从未建 tag（内容并入了 v1.1.10）。
    # 这类条目必须用引用行写明去向，否则以后没人知道它是漏打还是故意不打。
    for s in good:
        has_note = any(
            ln.startswith(">") and "tag" in ln for ln in s["body"]
        )
        s["declared_no_tag"] = has_note

    # ---- 7. tag 与条目一一对应 ----
    # 只有「校验仓库自己的 CHANGELOG」时才做这层比对。
    # 显式传了别的文件（自测样本、历史备份）时，拿本仓库的 tag 去要求它，
    # 是无意义的跨对象比较——那会让校验器无法被单独测试，也无法校验副本。
    if explicit_file:
        pass
    else:
        tags_out = subprocess.run(
            ["git", "tag", "-l", "repo-v*"],
            capture_output=True, text=True,
        )
        if tags_out.returncode == 0:
            actual = set(tags_out.stdout.split())
            documented = {s["tag"] for s in good}
            # 最高版本条目允许还没有 tag：这是「已写 CHANGELOG、尚未发版」的正常
            # 中间态。把它判成错误，会让流程变成死循环——想发版得先过校验，
            # 想过校验得先有 tag，而有 tag 才是发版本身。
            # 只对**旧条目**要求 tag 必须存在；最新的那条降为提示。
            newest = max(good, key=lambda x: x["ver"])["tag"] if good else None
            for t in sorted(actual - documented):
                errs.append(f"tag {t} 存在，但 CHANGELOG 没有对应条目（无法追溯变更）")
            for t in sorted(documented - actual):
                s = next(x for x in good if x["tag"] == t)
                if s["declared_no_tag"]:
                    # 已申明的历史特例：不是「待处理」，是「已决策的永久事实」。
                    # 默认静默，--verbose 时列出，避免养出永远消不掉的恒定噪音。
                    quiet_notes.append(
                        f"[{t}] 有条目无 tag（已申明原因，历史特例）"
                    )
                elif t == newest:
                    warns.append(
                        f"[{t}] 最新条目尚无 tag（正常中间态：等 release.sh 打 tag）"
                    )
                else:
                    errs.append(
                        f"[{t}] 有条目但不存在该 tag，且未在条目内申明原因"
                    )

    # ---- 8. 调用方指定的 tag 必须存在条目（供 release/CI 使用）----
    if expect_tag and expect_tag not in seen:
        errs.append(f"指定校验的 tag {expect_tag} 在 CHANGELOG 中找不到条目")

    # ---- 输出 ----
    if verbose:
        for q in quiet_notes:
            print(f"  · {q}")
    for w in warns:
        print(f"  ⚠ {w}")
    if errs:
        for e in errs:
            print(f"  ✗ {e}")
        print(f"\nCHANGELOG 校验失败：{len(errs)} 个错误")
        return 1

    n = len(good)
    print(f"  ✓ {n} 条条目结构合法（标题 / 倒序 / 无重复 / 日期真实 / 正文可派生）")
    if quiet_notes and not verbose:
        print(
            f"  · {len(quiet_notes)} 条已申明的历史特例未列出"
            f"（--verbose 查看；不是待处理项，不会消失）"
        )
    if warns:
        print(f"  ⚠ {len(warns)} 条待处理提示")
    print("CHANGELOG 校验通过")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))