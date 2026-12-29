#!/usr/bin/env bash
# 版本号抢占的行为契约测试：注册表 + version-claim.sh。
#
# 用法：
#   bash scripts/test-version-claim.sh            # 跑全部断言
#   bash scripts/test-version-claim.sh --quiet    # 只在失败时输出
#
# 退出码：0 全部通过；1 有断言失败；2 环境/参数错误。
#
# 为什么单独成文件（而不是只写在 verify.sh 里）：
#   1.9.0 引入这段时，CI 里手工抄了一份副本。两边很快漂移，且 CI 那份**从未真正跑过**
#   （1.9.0 一直未提交），第一次进 CI 就炸了两个错：
#     ① 漏了 `mkdir -p "$TMP/gen"`——init 要求目标目录已存在（1.7.1 的危险路径防护），
#        于是直接报 "target is not a directory"。
#     ② claim v2.1.0 排在了 `git tag v2.1.0` 之后——claim 因"本地已存在 tag"退出 1，
#        子 shell 把非零码带回父 shell，set -e 直接杀掉整个 step。
#   两份实现手工同步是治标：**同一段逻辑只能有一份**。现在 verify.sh 与 CI 都调这里。
#
# 断言设计原则：每条都必须**可证伪**。像"一成一败"这种看起来能过的现象，
# 强推覆盖也能凑出来，所以额外要求失败方收到终态拒绝、且注册表留下的是成功方的登记。
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

QUIET=0
for a in "$@"; do
  case "$a" in
    -q|--quiet) QUIET=1 ;;
    -h|--help) sed -n '2,20p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "error: 未知参数 $a" >&2; exit 2 ;;
  esac
done

FAIL=0
ok()  { [ "$QUIET" = "1" ] || echo "  ✓ $*"; }
bad() { echo "  ✗ $*" >&2; FAIL=$((FAIL+1)); }

command -v git >/dev/null 2>&1 || { echo "error: 需要 git" >&2; exit 2; }
command -v python3 >/dev/null 2>&1 || { echo "error: 需要 python3" >&2; exit 2; }

SKILLS_DIR="$REPO_ROOT/skills"
INIT="$SKILLS_DIR/eng-workflow/scripts/init_doc_system.py"
KIT="$SKILLS_DIR/eng-workflow/assets/doc-kit"
VC_SRC="$KIT/_root/scripts/version-claim.sh.tpl"

for f in "$INIT" "$VC_SRC" "$KIT/versions/registry.md.tpl"; do
  [ -f "$f" ] || { echo "error: 缺少 $f" >&2; exit 2; }
done

VC_TMP="$(mktemp -d)"
cleanup() { rm -rf "$VC_TMP"; }
trap cleanup EXIT

# 生成骨架时必须带出注册表与抢占脚本（少了任何一个，机制都不成立）。
# 注意 mkdir：init 要求目标目录已存在（危险路径防护），漏了会报 target is not a directory。
mkdir -p "$VC_TMP/have"
python3 "$INIT" "$VC_TMP/have" --name 演示 >/dev/null 2>&1
[ -f "$VC_TMP/have/docs/versions/registry.md" ] && ok "生成骨架带出版本注册表" \
  || bad "生成骨架缺 docs/versions/registry.md（并行时会抢号）"
[ -f "$VC_TMP/have/scripts/version-claim.sh" ] && ok "生成骨架带出抢占脚本" \
  || bad "生成骨架缺 scripts/version-claim.sh"

# 脚本语法（bash 3.2 兼容；仓库里反复踩过全角括号吞变量名的坑）
if bash -n "$VC_SRC" 2>/dev/null; then ok "抢占脚本语法通过"; else bad "抢占脚本语法错误"; fi
if grep -qE '\$[a-zA-Z_][a-zA-Z0-9_]*[（(]' "$VC_SRC"; then
  bad "抢占脚本有变量名后紧跟全角括号（bash 3.2 会吞掉变量名）"
else
  ok "抢占脚本无 bash 3.2 变量边界坑"
fi

# 真实并发仲裁：两个克隆同时抢同一个号，必须恰好一个成功
CC="$VC_TMP/cc"; mkdir -p "$CC"
git init -q --bare "$CC/r.git"
# 必须在 push 之前把裸仓库的 HEAD 指向 main，否则 clone 出来的是空的 master，
# 另一半的脚本根本不存在（这个坑实测踩到过：B 侧 rc 取不到、日志为空）
git -C "$CC/r.git" symbolic-ref HEAD refs/heads/main
git clone -q "$CC/r.git" "$CC/a" 2>/dev/null
mkdir -p "$CC/a/docs/versions" "$CC/a/scripts"
cp "$KIT/versions/registry.md.tpl" "$CC/a/docs/versions/registry.md"
cp "$VC_SRC" "$CC/a/scripts/version-claim.sh"
chmod +x "$CC/a/scripts/version-claim.sh"
git -C "$CC/a" -c user.email=a@t -c user.name=agentA add -A
git -C "$CC/a" -c user.email=a@t -c user.name=agentA commit -qm init
git -C "$CC/a" branch -M main
git -C "$CC/a" push -q origin main
git clone -q "$CC/r.git" "$CC/b" 2>/dev/null
git -C "$CC/b" config user.email b@t
git -C "$CC/b" config user.name agentB

# 注意重定向用绝对路径：cd 之后相对路径会落到子目录里，读回来时找不到
# 子 shell 里必须 set +e：外层 set -e，失败的那一路会被直接终止，
# 连 "rc=$?" 这行都写不进去，断言只能拿到空值（实测踩过）
( set +e; cd "$CC/a" && ./scripts/version-claim.sh claim v1.0.0 --topic "A 的任务" >"$CC/a.log" 2>&1; echo "rc=$?" >>"$CC/a.log" ) &
( set +e; cd "$CC/b" && ./scripts/version-claim.sh claim v1.0.0 --topic "B 的任务" >"$CC/b.log" 2>&1; echo "rc=$?" >>"$CC/b.log" ) &
wait
a_rc="$(sed -n 's/^rc=//p' "$CC/a.log" 2>/dev/null | tail -1)"
b_rc="$(sed -n 's/^rc=//p' "$CC/b.log" 2>/dev/null | tail -1)"
if { [ "$a_rc" = "0" ] && [ "$b_rc" = "1" ]; } || { [ "$a_rc" = "1" ] && [ "$b_rc" = "0" ]; }; then
  ok "并发抢同一号：恰好一个成功、一个被拒（CAS 生效）"
else
  bad "并发抢同一号的结果不对（A rc=${a_rc:-?} / B rc=${b_rc:-?}，应一成一败）"
fi
# 光"恰好一成一败"还不够：两边各读各的旧快照，也可能凑出一成一败（后到者强推覆盖），
# 但那不是仲裁、是静默覆盖——先占的人以为占了号，实际登记被抹成别人的。
# 所以必须只认**失败方日志里的终态拒绝**，且成功方必须是那个留在注册表里的人。
if [ "$a_rc" = "0" ]; then win_topic="A 的任务"; lose_log="$CC/b.log"; else win_topic="B 的任务"; lose_log="$CC/a.log"; fi
if grep -q '已被占用' "$lose_log" 2>/dev/null && ! grep -q '抢占成功' "$lose_log" 2>/dev/null; then
  ok "失败一方收到的是终态拒绝（已被占用），不是重试后静默成功"
else
  bad "失败一方没有收到终态拒绝信号：可能是各读旧快照后静默覆盖（先占者的登记被抹掉了）"
fi

# 注册表里该号只能出现一次——两人都占到同一号是最坏情况
REG_AT_HEAD="$(git -C "$CC/a" show "$(git -C "$CC/a" ls-remote origin refs/heads/main | awk '{print $1}'):docs/versions/registry.md" 2>/dev/null)"
dup="$(printf '%s\n' "$REG_AT_HEAD" | grep -cE '^\| v1\.0\.0 \|' || true)"
[ "$dup" = "1" ] && ok "并发后注册表里该号只有一行" \
  || bad "并发后注册表里该号出现 ${dup:-0} 行（应为 1）"

# 最关键的一条：注册表里这一行必须就是"报成功的那一方"登记的。
# 少了它，强推覆盖与真仲裁无法区分（两者都是"一成一败 + 只剩一行"）。
# 必须精确比对主题字段，不能用子串匹配——"B 的任务"是"B 的任务-被覆盖"的子串。
reg_topic="$(printf '%s\n' "$REG_AT_HEAD" | awk -F'|' '$2 ~ /v1\.0\.0/ { gsub(/^[ \t]+|[ \t]+$/, "", $5); print $5; exit }')"
if [ "$reg_topic" = "$win_topic" ]; then
  ok "注册表里留下的是成功一方的登记（没有把先占者抹成别人）"
else
  bad "注册表里 v1.0.0 的主题是「${reg_topic}」，成功方是「${win_topic}」——说明发生了覆盖"
fi

# --if-free：号被占时自动顺延，而不是失败
git -C "$CC/b" pull -q --ff-only origin main 2>/dev/null || true
( set +e; cd "$CC/b" && ./scripts/version-claim.sh claim v1.0.0 --if-free --topic "B 顺延" >"$CC/if.log" 2>&1 ); if_rc=$?
if [ "$if_rc" -eq 0 ] && grep -qE '改用 v1\.0\.[1-9]' "$CC/if.log"; then
  ok "--if-free 遇到占用会自动顺延"
else
  bad "--if-free 未正确顺延（rc=${if_rc}）"
fi

# land 记的是「当前 HEAD」，所以它必须在 commit 之后、tag 之前跑。
# 顺序反了会记到改动之前的提交，事后从注册表反查"这次发版对应哪段代码"就指错了。
# 这条断言用一个干净的克隆把正确顺序走一遍，再核对注册表记的 sha 与 tag 指向一致。
LC="$VC_TMP/land"; rm -rf "$LC"; mkdir -p "$LC"
git clone -q "$CC/r.git" "$LC/p" 2>/dev/null
git -C "$LC/p" config user.email l@t; git -C "$LC/p" config user.name agentL
# 用最新脚本覆盖（clone 里的可能已是同版本，commit 会因"无改动"返回 1——set -e 下会静默中断整段）
cp "$VC_SRC" "$LC/p/scripts/version-claim.sh"; chmod +x "$LC/p/scripts/version-claim.sh"
git -C "$LC/p" add -A
git -C "$LC/p" commit -qm "sync script" >/dev/null 2>&1 || true
LAND_VER="v2.0.0"
( set +e; cd "$LC/p" && ./scripts/version-claim.sh claim "$LAND_VER" --topic "land 顺序" >"$LC/claim.log" 2>&1; echo "rc=$?" >>"$LC/claim.log" )
# 正确顺序：先改+提交，再 land，再 tag
( cd "$LC/p" && printf 'x\n' > feature.txt && git add feature.txt && git -c user.email=l@t -c user.name=agentL commit -qm "feat: 真正的改动" ) >/dev/null 2>&1 || true
( set +e; cd "$LC/p" && ./scripts/version-claim.sh land "$LAND_VER" >"$LC/land.log" 2>&1; echo "rc=$?" >>"$LC/land.log" )
( cd "$LC/p" && git tag -a "$LAND_VER" -m "release $LAND_VER" ) >/dev/null 2>&1
reg_sha="$(cd "$LC/p" && git show "origin/main:docs/versions/registry.md" 2>/dev/null \
  | awk -F'|' -v v="$LAND_VER" '$2 ~ v { gsub(/[ \t]/,"",$8); print $8; exit }')"
tag_sha="$(git -C "$LC/p" rev-parse --short "${LAND_VER}^{commit}" 2>/dev/null || true)"
if [ -n "$reg_sha" ] && [ "$reg_sha" = "$tag_sha" ]; then
  ok "land 在 commit 之后登记：注册表记的提交与 tag 指向一致"
else
  bad "land 记的提交是 ${reg_sha:-?}，tag 指向 ${tag_sha:-?}——顺序错了会记到改动之前的提交"
fi

# 顺序反了必须能被识别：对已 land 的号用 --at 指向别的提交，必须报"不一致"。
# 注意判定条件要收紧到只看"不一致"——把"状态已 land 被拒"也算通过是错的：
# 那样 land 完全不支持 --at 时，会因为"先被状态拦下"而误判成"识别成功"。
#
# 顺序要点：**先 claim 再打 tag**。反过来的话 claim 会因为"本地已存在 tag"直接退出 1，
# 而子 shell 把非零码带回父 shell，set -e 会杀掉整段——这是 CI 那份副本踩过的坑。
( set +e; cd "$LC/p" && ./scripts/version-claim.sh claim v2.1.0 --topic "at 校验" >"$LC/claim2.log" 2>&1; echo "rc=$?" >>"$LC/claim2.log" )
( cd "$LC/p" && printf 'y\n' > feat2.txt && git add feat2.txt && git -c user.email=l@t -c user.name=agentL commit -qm "feat: 第二个改动" ) >/dev/null 2>&1 || true
# 必须先让 tag 存在，否则"与 tag 不一致"这个检查无从触发（警告读的是真实 tag）
( cd "$LC/p" && git tag -a v2.1.0 -m "release v2.1.0" ) >/dev/null 2>&1 || true
# --at 必须指向一个真实存在的提交：用 HEAD~1（早于刚打的 v2.1.0 tag）。
# 曾用 v1.0.0 —— 那个 tag 在并发测试里根本没有，rev-parse 报错，警告永远不会触发。
( set +e; cd "$LC/p" && ./scripts/version-claim.sh land v2.1.0 --at HEAD~1 >"$LC/at.log" 2>&1; echo "rc=$?" >>"$LC/at.log" )
if grep -q '不一致' "$LC/at.log" 2>/dev/null; then
  ok "登记提交与 tag 指向不符时给出不一致警告（--at 生效）"
else
  bad "land 未识别登记提交与 tag 不一致（--at 可能被入口丢掉，或警告没触发）"
fi

# 无远端时的报错必须「可据以行动」，不能只说一句"远端没有分支"。
# 真实场景：陌生人照 README 在刚 `git init` 的项目里跑 claim，撞到这句就走了，
# 而正确做法是"单人顺序开发可以跳过占号"——这层意思原报错完全没有。
# 两种成因的修法完全不同（配远端 vs 先推送），必须分开讲，不能混成一句话。
NE="$VC_TMP/noenv"
mkdir -p "$NE/proj"
python3 "$INIT" "$NE/proj" --name 无远端 >/dev/null 2>&1
( cd "$NE/proj" && git init -q -b main . && git config user.email t@t && git config user.name T \
  && git add -A && git commit -qm init ) >/dev/null 2>&1
( set +e; cd "$NE/proj" && ./scripts/version-claim.sh claim v1.0.0 --topic T >"$NE/a.log" 2>&1; echo "rc=$?" >>"$NE/a.log" ) >/dev/null 2>&1
if grep -q 'rc=1' "$NE/a.log" 2>/dev/null && grep -q '还没有配名为 origin 的远端' "$NE/a.log" \
   && grep -q '跳过占号' "$NE/a.log"; then
  ok "无远端时报错点明成因，并给出「单人可跳过占号」的出路"
else
  bad "无远端时未给出可行动提示（只说"远端没有分支"等于让人卡死）"
fi
# 配了远端但没推分支：提示必须指向「先 push」，而不是「去配远端」
printf 'x\n' > "$NE/proj/keep.txt"
( cd "$NE/proj" && git add -A && git commit -qm c2 && git init -q --bare "$NE/bare" \
  && git remote add origin "$NE/bare" ) >/dev/null 2>&1
( set +e; cd "$NE/proj" && ./scripts/version-claim.sh claim v1.0.1 --topic T >"$NE/b.log" 2>&1; echo "rc=$?" >>"$NE/b.log" ) >/dev/null 2>&1
if grep -q '远端已经配好' "$NE/b.log" 2>/dev/null && grep -q 'git push -u origin main' "$NE/b.log"; then
  ok "远端已配未推送时，提示指向先 push 而非去配远端"
else
  bad "远端已配未推送时的提示不对（会把人引去重复配远端）"
fi

# 预发布后缀：项目可以把号打成 `v0.4.0-alpha.1`（见各自 AGENTS.md §17），
# 而注册表的「版本」列被正则绑死为裸 `vX.Y.Z`。check 与 claim 都必须认后缀，
# 否则 landed 会被误报成「找不到同名 tag」、claim 会以为号还空着。
# 反向验证：只把「注册表写裸号 + tag 带后缀」这一组放进来，其余照旧。
# 两个号段都要测——`docs-v0.1.7` 的 `docs-` 前缀本身带连字符，剥后缀时最容易误伤它。
PRE="$VC_TMP/pre"; rm -rf "$PRE"; mkdir -p "$PRE"
git init -q -b main "$PRE" 2>/dev/null
mkdir -p "$PRE/docs/versions" "$PRE/scripts"
cp "$KIT/versions/registry.md.tpl" "$PRE/docs/versions/registry.md"
cp "$VC_SRC" "$PRE/scripts/version-claim.sh"; chmod +x "$PRE/scripts/version-claim.sh"
# 直接改注册表表格：把 TODO 占位行换成三行数据（不经过 claim：claim 要求远端，
# 这里只验 check 的判定）。不能把行 append 到文件末尾——那会落在表外的「常用命令」节里。
python3 - "$PRE/docs/versions/registry.md" <<'PYEOF'
import sys, pathlib
p = pathlib.Path(sys.argv[1])
t = p.read_text(encoding="utf-8")
rows = (
    "| v0.4.0 | v | landed | 预发布后缀测试 | T | 2026-12-06T00:00:00Z | aaaaaaa |\n"
    "| v0.5.0 | v | landed | 预发布后缀测试二 | T | 2026-12-06T00:00:00Z | bbbbbbb |\n"
    "| v0.1.7 | docs-v | landed | 文档号段（无后缀） | T | 2026-12-06T00:00:00Z | ccccccc |\n"
)
old = "| <!-- TODO: v1.0.0 --> | v | — | — | — | — | — |\n"
if old not in t:
    raise SystemExit("registry 模板的 TODO 占位行变了，测试需要同步更新")
p.write_text(t.replace(old, rows), encoding="utf-8")
PYEOF
git -C "$PRE" -c user.email=t@t -c user.name=T add -A
git -C "$PRE" -c user.email=t@t -c user.name=T commit -qm init >/dev/null 2>&1
git -C "$PRE" tag -a v0.4.0-alpha.1 -m "alpha" HEAD >/dev/null 2>&1
git -C "$PRE" tag -a v0.5.0-alpha.1 -m "alpha" HEAD >/dev/null 2>&1
git -C "$PRE" tag -a docs-v0.1.7 -m "docs" HEAD >/dev/null 2>&1
( set +e; cd "$PRE" && ./scripts/version-claim.sh check >"$PRE/c1.log" 2>&1; echo "rc=$?" >>"$PRE/c1.log" )
if ! grep -q '找不到同名 tag' "$PRE/c1.log" 2>/dev/null; then
  ok "check 认预发布后缀：注册表写 v0.4.0、tag 是 v0.4.0-alpha.1 时不误报"
else
  bad "check 把带 -alpha.N 后缀的 tag 误报成「找不到同名 tag」（check 只查 refs/tags/<裸号>）"
fi
if ! grep -qE 'tag v0\.(4|5)\.0-alpha\.1 未登记' "$PRE/c1.log" 2>/dev/null; then
  ok "check 不把已登记的预发布 tag 报成「未登记」"
else
  bad "已登记的 v0.4.0-alpha.1 被报成「未登记」（比对时没把裸号与后缀对齐）"
fi
if grep -qE 'tag docs-v0\.1\.7 未登记' "$PRE/c1.log" 2>/dev/null; then
  bad "docs-v0.1.7 被误报「未登记」（docs- 前缀带连字符，剥后缀时被截断了）"
else
  ok "docs 号段不被后缀剥离逻辑误伤"
fi
# 反过来：没 tag 的 landed 仍然必须报红（否则上面几条只是把检查关掉了）
git -C "$PRE" tag -d v0.4.0-alpha.1 >/dev/null 2>&1
( set +e; cd "$PRE" && ./scripts/version-claim.sh check >"$PRE/c2.log" 2>&1; echo "rc=$?" >>"$PRE/c2.log" )
if grep -qE 'v0\.4\.0 标记 landed 但找不到同名 tag' "$PRE/c2.log" 2>/dev/null; then
  ok "删掉 tag 后 landed 仍报「找不到同名 tag」（修复没有把检查关掉）"
else
  bad "删掉 v0.4.0-alpha.1 后 check 仍说一致——检查被关掉了，误报修成了漏报"
fi

# SIGPIPE 回归：匹配的后缀 tag 多到 for-each-ref 输出超过管道缓冲（>64KB）时，
# 旧实现 `git for-each-ref ... | head -1` 在 `set -o pipefail` 下会因 head 提前关管道、
# git 吃 SIGPIPE(141) 而判整条管道失败——tag 明明在，却被报成「找不到同名 tag」。
# macOS 输出小、一次写完不触发；ubuntu CI 上实测一红一绿，所以必须造大输出。
BIG="$VC_TMP/big"; rm -rf "$BIG"; mkdir -p "$BIG"
git init -q -b main "$BIG" 2>/dev/null
mkdir -p "$BIG/docs/versions" "$BIG/scripts"
cp "$PRE/docs/versions/registry.md" "$BIG/docs/versions/registry.md"
cp "$VC_SRC" "$BIG/scripts/version-claim.sh"; chmod +x "$BIG/scripts/version-claim.sh"
python3 - "$BIG/docs/versions/registry.md" <<'PYEOF'
import sys, pathlib
p = pathlib.Path(sys.argv[1])
t = p.read_text(encoding="utf-8")
row = "| v0.6.0 | v | landed | 大量后缀 tag | T | 2026-12-06T00:00:00Z | ddddddd |\n"
lines = t.splitlines(keepends=True)
# 插到注册表最后一行数据之后（表格内）
idx = max(i for i, l in enumerate(lines) if l.startswith("| "))
lines.insert(idx + 1, row)
p.write_text("".join(lines), encoding="utf-8")
PYEOF
git -C "$BIG" -c user.email=t@t -c user.name=T add -A
git -C "$BIG" -c user.email=t@t -c user.name=T commit -qm init >/dev/null 2>&1
BIG_SHA="$(git -C "$BIG" rev-parse HEAD)"
python3 - "$BIG_SHA" <<'PYEOF' | git -C "$BIG" update-ref --stdin
import sys
sha = sys.argv[1]
for i in range(3000):
    print(f"create refs/tags/v0.6.0-alpha.{i:04d} {sha}")
PYEOF
( set +e; cd "$BIG" && ./scripts/version-claim.sh check >"$BIG/check.log" 2>&1; echo "rc=$?" >>"$BIG/check.log" )
if grep -qE 'v0\.6\.0 标记 landed 但找不到同名 tag' "$BIG/check.log" 2>/dev/null; then
  bad "匹配 tag 有 3000 个时 v0.6.0 被误报找不到 tag（for-each-ref | head 触发 SIGPIPE，pipefail 判失败）"
else
  ok "匹配 tag 有 3000 个时（输出超管道缓冲）仍认得出 v0.6.0（无 SIGPIPE）"
fi

echo ""
if [ "$FAIL" -eq 0 ]; then
  echo "版本号抢占测试：全部通过"
  exit 0
else
  echo "版本号抢占测试：$FAIL 项失败" >&2
  exit 1
fi
