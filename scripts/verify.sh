#!/usr/bin/env bash
# 本仓库 skill 包自检：结构、frontmatter、版本一致性、模板内部链接、脚本语法。
# 用法：
#   ./scripts/verify.sh              # 有警告仍 exit 0（本地开发友好）
#   ./scripts/verify.sh --strict     # 警告也算失败（CI 用，防止警告无限累积）
set -euo pipefail

STRICT=0
for a in "$@"; do
  case "$a" in
    --strict) STRICT=1 ;;
    -h|--help) sed -n '2,5p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "error: 未知参数 $a" >&2; exit 2 ;;
  esac
done

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SKILLS_DIR="$REPO_ROOT/skills"

if [ ! -d "$SKILLS_DIR" ]; then
  echo "error: 找不到 skills/ 目录" >&2
  exit 2
fi

FAIL=0
WARN=0

fail() { echo "  ✗ $*"; FAIL=$((FAIL+1)); }
warn() { echo "  ! $*"; WARN=$((WARN+1)); }
ok()   { echo "  ✓ $*"; }

# 门禁自毁检测的基线快照（见文件末尾）。
# 为什么要做这件事：本仓库实测过一次最讽刺的失败——`verify.sh` 自己 rc=0、
# 0 错 0 警，但它跑完把**来源仓库**从 46 个提交变成了 1 个提交。
# 元凶是它调用的 skill_selfcheck.sh 对来源仓库跑了 `git fetch --depth 1`。
# 一种"通过"却留下更坏的状态的门禁，比红着更危险：人会拿着绿的结论继续干活。
# 所以门禁结束时必须核对：历史视图不能被自己弄坏。
_snap_shallow() { git -C "$REPO_ROOT" rev-parse --is-shallow-repository 2>/dev/null || echo unknown; }
_snap_count()   { git -C "$REPO_ROOT" rev-list --count HEAD 2>/dev/null || echo 0; }
BASE_SHALLOW="$(_snap_shallow)"
BASE_COUNT="$(_snap_count)"

for d in "$SKILLS_DIR"/*/; do
  [ -d "$d" ] || continue
  name="$(basename "$d")"
  echo ""
  echo "== $name =="

  # 1. 必需文件
  #    README.md 与 LICENSE 自 repo-v1.1.47 起是必需项，理由都来自「发布到市场」：
  #    README 是市场卡片正文的唯一来源，缺了用户点进去看到一片空白；
  #    LICENSE 是随包上传的授权凭证，缺了审核会打回、或者产生授权歧义
  #    （仓库根有 LICENSE 不等于分发包里有——zip 只打 skill 目录）。
  #    CHANGELOG.md 是**仓库侧**必需（发版真源：版本条目、Release 正文都靠它），
  #    但**不进分发包也不进安装副本**——pack-skill.sh / install.sh 均排除它，
  #    它一份可达 92KB（≈28k token），随 skill 装进宿主只会占上下文。见 §5b 的包内断言。
  for f in SKILL.md README.md VERSION CHANGELOG.md LICENSE; do
    [ -f "$d/$f" ] && ok "存在 $f" || fail "缺少 $f"
  done
  [ -d "$d/references" ] && [ -n "$(ls -A "$d/references" 2>/dev/null)" ] \
    && ok "references/ 非空" || fail "references/ 为空或不存在"

  # 2. frontmatter
  #    version 取法要兼容两种写法：Agent Skills 开放标准把它放在 metadata.version，
  #    而本仓库早期写在顶层。只认一种的后果是另一半静默失效——校验读不到版本就直接跳过，
    #    等于门禁恒真。所以两处都读，顶层优先（老写法），回落到 metadata 下的缩进写法。
  if [ -f "$d/SKILL.md" ]; then
    fm_name="$(awk '/^---$/{n++;next} n==1 && /^name:/{sub(/^name:[ ]*/,"");print;exit}' "$d/SKILL.md")"
    fm_desc="$(awk '/^---$/{n++;next} n==1 && /^description:/{print;exit}' "$d/SKILL.md")"
    fm_ver="$(awk '/^---$/{n++;next} n==1 && /^version:/{sub(/^version:[ ]*/,"");print;exit}' "$d/SKILL.md")"
    if [ -z "$fm_ver" ]; then
      # 块式 metadata：定位 `metadata:` 之后、下一个非缩进行之前的 `  version:`
      fm_ver="$(awk '
        /^---$/{n++;next}
        n==1 && /^metadata:[ ]*$/{inmeta=1;next}
        n==1 && inmeta && /^[^[:space:]]/{inmeta=0}
        n==1 && inmeta && /^[[:space:]]+version:/{sub(/^[[:space:]]*version:[ ]*/,"");print;exit}
      ' "$d/SKILL.md")"
    fi
    # 行内式 metadata：`metadata: {version: 1.2.0}` 这类写法也要认
    if [ -z "$fm_ver" ] && grep -qE '^metadata:.*version:' "$d/SKILL.md" 2>/dev/null; then
      fm_ver="$(grep -E '^metadata:.*version:' "$d/SKILL.md" | head -1 \
        | sed -E 's/.*version:[ ]*//; s/[,}].*//; s/[[:space:]]*$//')"
    fi

    [ -n "$fm_name" ] || fail "frontmatter 缺少 name"
    if [ -n "$fm_name" ] && [ "$fm_name" != "$name" ]; then
      fail "frontmatter name($fm_name) 与目录名($name) 不一致"
    fi
    [ -n "$fm_desc" ] && ok "frontmatter 有 description" || fail "frontmatter 缺少 description"
    [ -n "$fm_ver" ] || warn "frontmatter 缺少 version（建议写 metadata.version，与 VERSION 一致）"
    # name 必须符合 kebab-case（开放标准：小写字母/数字/连字符，≤64）
    if [ -n "$fm_name" ] && ! printf '%s' "$fm_name" | grep -qE '^[a-z0-9]+(-[a-z0-9]+)*$'; then
      fail "name 不符合 kebab-case（只允许小写字母/数字/连字符）：$fm_name"
    fi
    if [ -n "$fm_name" ] && [ ${#fm_name} -gt 64 ]; then
      fail "name 超过 64 字符（开放标准上限）：${#fm_name}"
    fi
    # description 上限 1024 字符（开放标准）。超了多数宿主会截断，触发精度下降。
    if [ -n "$fm_desc" ]; then
      desc_len="$(printf '%s' "$fm_desc" | sed 's/^description:[ ]*//' | wc -m | tr -d ' ')"
      if [ "$desc_len" -gt 1024 ]; then
        fail "description 超过 1024 字符（${desc_len}）"
      else
        ok "description 长度合规（${desc_len}/1024）"
      fi
    fi

    # 2b. skill 自身体量围栏（token 口径，与 portable.sh 的 est_tokens 同口径）
    #     常驻上下文只该装得下"触发所需的 name+description"；SKILL.md 正文与
    #     references 是"按需加载"的，但一个 skill 若把十几万字符全堆进正文，
    #     宿主一触发就会把它整份灌进上下文。这里只设两档围栏：
    #       SKILL.md 正文：>12k token 警告（总量失控） / >20k token 失败（宿主必然截断）
    #       references 合计：>50k token 警告（一次全读会吃掉半个上下文） / >80k 失败
    #     基调是"超建议值只告警、超硬上限才拦"：体量是渐进劣化，但失控到整份灌爆上下文必须可见。
    if [ -f "$d/SKILL.md" ]; then
      _budget_out="$(python3 - "$SKILLS_DIR/$name" <<'PY' 2>/dev/null || true
import os, re, sys

d = sys.argv[1]

def est_tokens(s):
    """粗估 token：CJK 按 1 字 ≈ 1 token，ASCII 按 4 字符 ≈ 1 token。
    与 portable.sh 同口径；精确值依赖各家 tokenizer，这里只用于量级预警。"""
    cjk = len(re.findall(r"[\u3400-\u9fff\u3000-\u303f\uff00-\uffef]", s))
    return int(cjk + (len(s) - cjk) / 4)

raw = open(os.path.join(d, "SKILL.md"), encoding="utf-8").read()
m = re.match(r"^---\n.*?\n---\n", raw, re.S)
body = raw[m.end():] if m else raw
skill_tok = est_tokens(body)

refs = sorted(os.path.join(d, "references", f)
              for f in os.listdir(os.path.join(d, "references"))
              if f.endswith(".md")) if os.path.isdir(os.path.join(d, "references")) else []
ref_tok = sum(est_tokens(open(f, encoding="utf-8").read()) for f in refs)

# 级别：ok / warn / fail
SK_WARN, SK_FAIL = 12000, 20000
RF_WARN, RF_FAIL = 50000, 80000
sk_lv = "fail" if skill_tok > SK_FAIL else ("warn" if skill_tok > SK_WARN else "ok")
rf_lv = "fail" if ref_tok > RF_FAIL else ("warn" if ref_tok > RF_WARN else "ok")
print(f"SKILL|{skill_tok}|{sk_lv}")
print(f"REFS|{ref_tok}|{rf_lv}|{len(refs)}")
PY
)"
      _sk_tok="$(printf '%s\n' "$_budget_out" | awk -F'|' '$1=="SKILL"{print $2}')"
      _sk_lv="$(printf '%s\n' "$_budget_out" | awk -F'|' '$1=="SKILL"{print $3}')"
      _rf_tok="$(printf '%s\n' "$_budget_out" | awk -F'|' '$1=="REFS"{print $2}')"
      _rf_lv="$(printf '%s\n' "$_budget_out" | awk -F'|' '$1=="REFS"{print $3}')"
      _rf_cnt="$(printf '%s\n' "$_budget_out" | awk -F'|' '$1=="REFS"{print $4}')"
      if [ -n "$_sk_tok" ]; then
        case "$_sk_lv" in
          fail) fail "SKILL.md 正文约 ${_sk_tok} token，超过 20000 硬上限（宿主触发即整份灌入，必被截断）" ;;
          warn) warn "SKILL.md 正文约 ${_sk_tok} token，超过 12000 建议上限（考虑拆到 references 按需查）" ;;
          *)    ok "SKILL.md 正文约 ${_sk_tok} token（上限 12000）" ;;
        esac
        case "$_rf_lv" in
          fail) fail "references 合计约 ${_rf_tok} token（${_rf_cnt} 份），超过 80000 硬上限（一次全读会爆上下文）" ;;
          warn) warn "references 合计约 ${_rf_tok} token（${_rf_cnt} 份），超过 50000 建议上限（确认按需查表、不通读）" ;;
          *)    ok "references 合计约 ${_rf_tok} token（${_rf_cnt} 份，上限 50000）" ;;
        esac
      else
        warn "SKILL.md 体量未能估算（python3 不可用？）"
      fi
    fi

    # 3. 版本三处一致
    file_ver="$(tr -d '[:space:]' < "$d/VERSION" 2>/dev/null || true)"
    if [ -n "$fm_ver" ] && [ -n "$file_ver" ] && [ "$fm_ver" != "$file_ver" ]; then
      fail "版本不一致：VERSION=$file_ver vs frontmatter=$fm_ver"
    fi
    if [ -n "$file_ver" ] && [ -f "$d/CHANGELOG.md" ]; then
      grep -q "\[$file_ver\]" "$d/CHANGELOG.md" \
        && ok "CHANGELOG 含 $file_ver" || fail "CHANGELOG 缺少 [$file_ver] 条目"
    fi
  fi

  # 4. 脚本语法
  if [ -d "$d/scripts" ]; then
    for py in "$d"/scripts/*.py; do
      [ -f "$py" ] || continue
      # 用 ast.parse 只做语法解析，不生成 __pycache__（避免污染 skill 目录）
      if python3 -c 'import ast,sys; ast.parse(open(sys.argv[1],encoding="utf-8").read())' "$py" 2>/dev/null; then
        ok "语法通过 $(basename "$py")"
      else
        fail "Python 语法错误 $(basename "$py")"
      fi
    done
    for sh in "$d"/scripts/*.sh; do
      [ -f "$sh" ] || continue
      if bash -n "$sh" 2>/dev/null; then
        ok "语法通过 $(basename "$sh")"
      else
        fail "Shell 语法错误 $(basename "$sh")"
      fi
      # 变量名后紧跟全角标点会被 bash 吞进变量名（`$TAG，` → 变量 `TAG，`），
      # set -u 下报 unbound variable，**真正的错误信息打不出来**，rc 也变。
      # 本仓库已踩五次（install.sh / test-install / eng-workflow / release 系列）。
      # 此前只有 test-version-claim.sh 检测**生成骨架**那一份，skills/*/scripts 下
      # 实际分发的脚本无人检查——于是 release.sh 的两处、version-claim.sh 的两处
      # 长期以"绿灯"状态存在。这里补上对全部分发脚本的检测。
      # 只认全角括号/冒号/逗号/句号等；半角 `$x( ...` 在 bash 里是合法语法（命令替换
      # 的另一写法），不在此列，误报会让人关掉这条断言。
      if grep -qE '\$[a-zA-Z_][a-zA-Z0-9_]*[（）：，。、；！？]' "$sh" 2>/dev/null; then
        fail "$(basename "$sh") 有变量名后紧跟全角标点（bash 会吞进变量名，set -u 下报 unbound variable；改 \${var}）"
      else
        ok "$(basename "$sh") 无全角标点吞变量名"
      fi
    done
  fi
done

# 4b. 仓库根导航文档的 skill 版本号必须与 VERSION 一致。
# 为什么单列一节：上面第 3 条只查 skill 包内部三处（VERSION/frontmatter/CHANGELOG），
# 而 AGENTS.md 与 README.md 是 agent 和人各自的第一入口，也写着 skill 版本。
# 这两处此前靠手工同步——实测注入漂移（改成 1.11.0）后 verify.sh 全绿无人察觉。
# 只认「明确标注该 skill 版本」的那一行，不全文 grep：CHANGELOG 历史版本、
# release 命令示例里的 repo-v1.1.4 都会命中，全文扫等于断言恒真或误报。
echo ""
echo "== 导航文档版本一致性 =="
for d in "$SKILLS_DIR"/*/; do
  [ -d "$d" ] || continue
  name="$(basename "$d")"
  file_ver="$(tr -d '[:space:]' < "$d/VERSION" 2>/dev/null || true)"
  [ -n "$file_ver" ] || continue

  # README.en.md 也写了 skill 版本，必须一并纳入——否则升版时英文摘要静默漂移，
  # 而这正是本仓库反复强调的「双真源」失效模式（无报错、看起来一切正常）。
  for nav in "$REPO_ROOT/AGENTS.md" "$REPO_ROOT/README.md" "$REPO_ROOT/README.en.md"; do
    [ -f "$nav" ] || continue
    # AGENTS.md：`当前：`eng-workflow` 1.11.2（...）`
    # README.md：`| [eng-workflow](...) | 1.11.2 | ...`
    # 先锁定含 skill 名的行，再从中取第一个 X.Y.Z 形式的版本号。
    nav_line="$(grep -F "$name" "$nav" 2>/dev/null | grep -E '当前：|^\|' | head -1 || true)"
    [ -n "$nav_line" ] || continue
    nav_ver="$(printf '%s' "$nav_line" | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1 || true)"
    [ -n "$nav_ver" ] || continue
    if [ "$nav_ver" = "$file_ver" ]; then
      ok "$(basename "$nav") 的 $name 版本与 VERSION 一致 (${file_ver})"
    else
      fail "$(basename "$nav") 标注 ${name}=${nav_ver}，但 VERSION=${file_ver}（升版后漏同步导航文档）"
    fi
  done
done

# 4c. 本仓库自己的分支线路必须写在 AGENTS.md 里，且包含关键要素。
# 为什么加这条：§3.5 是「代码沿哪条边走到发布」的唯一真源，但它只是文本，
# 被删掉或改写成「简化 GitFlow」时不会有任何报错——正是本仓库反复强调的
# 静默失效。这里只断言**要素存在**，不比对全文（全文比对会把每次措辞优化
# 都变成红灯，最终没人维护断言）。
echo ""
echo "== 分支线路定义 =="
BR_AGENTS="$REPO_ROOT/AGENTS.md"
if [ ! -f "$BR_AGENTS" ]; then
  fail "AGENTS.md 不存在"
else
  if grep -q "分支与发版线路" "$BR_AGENTS"; then
    ok "AGENTS.md 含「分支与发版线路」小节"
  else
    fail "AGENTS.md 缺「分支与发版线路」小节（§3.5 是线路的唯一真源，不可缺）"
  fi
  for kw in "trunk-based" "squash" "annotated"; do
    if grep -q -- "$kw" "$BR_AGENTS"; then
      ok "线路定义含要素：$kw"
    else
      fail "线路定义缺要素：${kw}（拓扑/合并方式/tag 类型三者缺一，规则就不完整）"
    fi
  done
  # 反向断言：明确禁止的长命分支不该被"加回来"却无人察觉。
  # 允许在表格或说明里提到这些名字（用于解释"为什么不建"），
  # 但不得出现在「分支职责」表的首列（那意味着它成了一条实际在用的分支）。
  if awk '/^### 分支职责/,/^### 合并线路/' "$BR_AGENTS" | grep -qE '^\| `(develop|release/|hotfix/)'; then
    fail "分支职责表里出现了 develop/release/hotfix（本仓库无环境承载，应为 trunk-based 单主线）"
  else
    ok "分支职责表未引入 develop/release/hotfix 长命分支"
  fi
fi

# 4d. 本地仓库视图必须完整。
# 为什么加这条：**损坏的浅克隆会让线路判断全部反过来**，而它不报任何错。
# 实测踩过：.git/shallow 里堆了 5 个 graft 边界点（含当时的 HEAD），于是
#   git rev-list --count HEAD      -> 1        （真实是 43）
#   git merge-base --is-ancestor   -> 早在主线内的老 tag 被判「不在 main 上」
# 结论看起来像"历史全断了/tag 全飘了"，实际只是本地视图残缺——人会被这个假象
# 带着去改分支模型。所以必须在门禁里先把它判掉，再谈线路。
# CI 的 checkout 默认也是浅克隆（fetch-depth: 1），故 CI 上判为提示而非错误。
echo ""
echo "== 本地仓库视图完整性 =="
if ! git -C "$REPO_ROOT" rev-parse --git-dir >/dev/null 2>&1; then
  warn "无法读取 git 元数据，跳过视图完整性检查"
elif [ "$BASE_SHALLOW" = "false" ]; then
  ok "非浅克隆（${BASE_COUNT} 个提交），历史命令可信"
else
  # 边界点数量是关键信号：1 个可能只是 CI 刚拉下来的正常形态；
  # 多个且持续存在，说明本地视图已被反复 --depth fetch 切碎。
  n_graft=0
  if [ -f "$REPO_ROOT/.git/shallow" ]; then
    n_graft=$(wc -l <"$REPO_ROOT/.git/shallow" | tr -d ' ')
  fi
  if [ "${CI:-}" = "true" ]; then
    ok "CI 浅克隆（边界点 ${n_graft} 个），符合 actions/checkout 默认行为"
  elif [ "${n_graft:-0}" -gt 1 ]; then
    fail "本地是浅克隆且边界点 ${n_graft} 个——历史命令会失真（rev-list 会算短、merge-base 会判错）。用 git fetch --unshallow 修复（见 AGENTS.md §3.5）"
  else
    warn "本地是浅克隆（边界点 ${n_graft:-0} 个，仅 ${BASE_COUNT} 个提交可数），线路类判断不可信；用 git fetch --unshallow 修复"
  fi
fi

# 4e. 实际 tag 必须都在 main 的祖先链上。
# 为什么加这条：4c「分支线路定义」只断言 **AGENTS.md 里写了 trunk-based/squash/annotated
# 这三个词**——规则存在 ≠ 事实成立。一个 tag 被挪到别的分支、或者打在没合回 main 的
# 提交上，4c 照样全绿，因为它读的是文档而不是仓库。本仓库用户反复看到「tag 和 main
# 不在一条线上」，正是这类无声漂移。
#
# 浅克隆下必须跳过：merge-base --is-ancestor 依赖完整历史，历史被截断时会把
# **早在主线内的老 tag** 判成「不在 main 上」（§3.5 记录过这个假象）。
# 在假象上报警比不报更糟——人会顺着错误结论去改分支模型。CI 的 checkout
# 默认 fetch-depth:1，故 CI 上只给一条 ok 说明，本地非浅克隆时才严格判。
#
# 无本地分支（detached HEAD）时必须跳过：这条判断的**前提**是「站在一个
# 跟踪主线的分支上、能看到主线的现在」。CI 检出满足不了这个前提：
# 实测过的真实事故（v1.1.44 发布时撞上）：
#   ① 由 tag 触发时，job 检出该 tag 的快照（detached），其中 origin/main 还停在
#      「推送 tag 那一刻」的状态——main 的 push 它还没看到。于是**刚打好的新 tag**
#      相对它成了"未来提交"，被判成漂移，双平台齐红。
#   ② 即便检出完整历史（actions/checkout 不总是浅克隆），单快照也无权判断
#      「tag 有没有合回 main」，因为那需要看 main 的现在。
# 判据用 **HEAD 是否附着在分支上**，而不是 `$CI` 环境变量。
# 为什么不用 `$CI`：测试脚本在 CI 里运行时会拉起一批**临时仓库**，那里
# `CI=true` 是继承来的，但那些仓库的拓扑是完整且可信的——用 `$CI` 跳过会让
# 「该报的必须报」那一半断言集体假红/假绿（实测：⑥c 等 7 条齐红）。
# 判据要跟着**判断的前提**走，不要跟着环境变量走。
#
# 基准取的是 **本地 main 或 origin/main 中较新的那个**，不是无脑取 origin/main。
# 为什么：release.sh 打完 tag 之后如果还没跑 push-main.sh，本地 main 已含该 tag
# 的提交、远端还停在上一版——此时拿 origin/main 当基准，会把刚打好的 tag 判成
# 「还没合回主线」。那是最危险的一种误报：它出现在**发版的中间态**，
# 而人正忙着发版，最可能顺手把它关掉。
echo ""
echo "== tag 与 main 的祖先关系 =="
if ! git -C "$REPO_ROOT" symbolic-ref -q HEAD >/dev/null 2>&1; then
  ok "无本地分支（detached HEAD），跳过祖先关系判断（单快照无权判断 tag 相对 main 的位置；回归由 test-tag-lineage.sh 负责）"
elif [ "$BASE_SHALLOW" != "false" ]; then
  ok "浅克隆，跳过祖先关系判断（历史不完整时该判断不可信，见 AGENTS.md §3.5）"
else
  _main_ref=""
  _cand=""
  for _r in main origin/main; do
    if git -C "$REPO_ROOT" rev-parse --verify -q "$_r" >/dev/null 2>&1; then
      _cand="${_cand}${_r} "
    fi
  done
  if [ -n "$(printf '%s' "${_cand}" | tr -d ' ')" ]; then
    # 两个都在时取更新的：tag 是本地打的，本地可能领先远端。
    if printf '%s' "$_cand" | grep -q 'main ' && printf '%s' "$_cand" | grep -q 'origin/main '; then
      if git -C "$REPO_ROOT" merge-base --is-ancestor origin/main main 2>/dev/null; then
        _main_ref="main"          # 本地 main 领先或持平于 origin/main
      else
        _main_ref="origin/main"   # 远端更新（或已分叉），以远端为准
      fi
    elif printf '%s' "$_cand" | grep -q 'origin/main '; then
      _main_ref="origin/main"
    else
      _main_ref="main"
    fi
  fi

  if [ -z "$_main_ref" ]; then
    warn "既没有 origin/main 也没有 main，跳过 tag 祖先关系判断"
  else
    _tag_total=0
    _tag_off=0
    _off_list=""
    # 只判本仓库自己的 repo-v* tag；别的号段（如 docs-v*）由各自规则管，
    # 一律套 main 祖先会误伤——先把范围收窄，再谈严格。
    while IFS= read -r _t; do
      [ -n "$_t" ] || continue
      _tag_total=$((_tag_total + 1))
      if ! git -C "$REPO_ROOT" merge-base --is-ancestor "$_t" "$_main_ref" 2>/dev/null; then
        _tag_off=$((_tag_off + 1))
        _off_list="${_off_list}${_t} "
      fi
    done <<EOF
$(git -C "$REPO_ROOT" tag -l 'repo-v*' 2>/dev/null || true)
EOF

    if [ "$_tag_total" -eq 0 ]; then
      warn "仓库里没有任何 repo-v* tag，祖先关系无从判断"
    elif [ "$_tag_off" -eq 0 ]; then
      ok "${_tag_total} 个 repo-v* tag 全部在 ${_main_ref} 的祖先链上"
    else
      fail "${_tag_off}/${_tag_total} 个 tag 不在 ${_main_ref} 祖先链上：${_off_list}——tag 落在未合回主线的提交上，或已被挪动。规则见 AGENTS.md §3.5（tag 必须与 main 同一条线）"
    fi
  fi
fi

# 4f. README 与 docs/ 之间的相对链接必须可达，且 docs/ 里每个 .md 都要被 README 导航到。
#
# 为什么需要：skill 级 README 有 §5 兜着，但**仓库级 README 与 docs/ 的链接没有
# 任何检查**。实测后果有两种，都不会报错：
#   ① README 链接指向一个已删/改名的文件 → 点进去 404，读者以为仓库坏了；
#   ② docs/ 里新增了一份文档但忘了加进 README 导航 → 文件存在但没人点得到，
#      等于白发。
# 第二种更隐蔽：写的人以为「已经放进 docs/ 了」，读的人从 README 一路点下去
# 永远碰不到它。本仓库的 docs/ 是「人读的入口」，不被导航等于不存在。
#
# 口径：只查 markdown 相对链接（`](./x.md)` / `](../x.md)`），不查 http 外链
# （外链可达性依赖网络，放进 CI 会偶发失败），也不查锚点（# 之后的部分）。
echo ""
echo "== 仓库级文档导航 =="
_NAV_RC=0
python3 - "$REPO_ROOT" <<'PY' || _NAV_RC=$?
import os, re, sys

root = sys.argv[1]
readme = os.path.join(root, "README.md")
docs_dir = os.path.join(root, "docs")
bad = 0

if not os.path.isfile(readme):
    print("  ✗ 缺少 README.md"); sys.exit(1)

text = open(readme, encoding="utf-8").read()
# 取所有 markdown 相对链接目标，丢掉 #锚点 和 http 外链
targets = re.findall(r"\]\((\.{1,2}/[^)\s#]+)", text)
missing = []
for t in targets:
    p = os.path.normpath(os.path.join(root, t))
    if not os.path.exists(p):
        missing.append(t)
if missing:
    for t in sorted(set(missing)):
        print(f"  ✗ README 链接指向不存在的文件：{t}"); bad += 1

# 反向：docs/ 下每个 .md 都要在 README 里被提到（按文件名匹配即可，
# 因为导航既可能写 ./docs/x.md 也可能在目录树里写 x 文件名）
if os.path.isdir(docs_dir):
    orphans = []
    for fn in sorted(os.listdir(docs_dir)):
        if not fn.endswith(".md"):
            continue
        if fn not in text:
            orphans.append(fn)
    if orphans:
        for fn in orphans:
            print(f"  ✗ docs/{fn} 没有被 README 导航到（文件存在但没人点得到）"); bad += 1

if bad == 0:
    print(f"  ✓ README 链接全部可达，docs/ 下 {len([f for f in os.listdir(docs_dir) if f.endswith('.md')]) if os.path.isdir(docs_dir) else 0} 份文档均已进入导航")
sys.exit(1 if bad else 0)
PY
if [ "$_NAV_RC" -ne 0 ]; then
  FAIL=$((FAIL+1))
fi

# 5. skill 级 README 里的内部引用必须存在。
# 为什么需要这条：README 是市场卡片的正文，它引用的 references/assets/scripts 是
# 用户「照着 README 去做」时唯一会点的链接。写错文件名不会报错——读者点进去 404，
# 或者按图索骥找不到文件，这恰恰是本仓库反复强调的「静默失效」。
# 实测过：我写 7 个 README 时凭印象编了 5 个不存在的 references 文件名
# （env-promotion 的 branch-topology.md、ui-baseline 的 capture.md 等），
# 而 SKILL.md 的链接是人工核对过的——**新写的文件最需要机器核**。
#
# 口径：只查用反引号包起来的确切路径（`references/x.md`、`assets/x.tpl`、
# `scripts/x.sh`），不查自由文本里提到的名字（那会把「与 xxx.md 的区别」误判）。
# 指向仓库根的 `./scripts/` 单独按仓库根解析，因为那是根脚本不是 skill 内脚本。
echo ""
echo "== skill README 内部引用 =="
# 用 rc 传递结果：python 侧发现问题就 exit 1，这里据此累加 FAIL。
# 若只让它打印 ✗ 而不改计数，门禁会显示红字却仍然 exit 0——那是最坏的假绿。
_readme_out="$(python3 - "$SKILLS_DIR" "$REPO_ROOT" <<'PY'
import os, re, sys
skills_dir, repo_root = sys.argv[1], sys.argv[2]
bad = 0
checked = 0
for name in sorted(os.listdir(skills_dir)):
    d = os.path.join(skills_dir, name)
    rd = os.path.join(d, "README.md")
    if not os.path.isfile(rd):
        continue
    t = open(rd, encoding="utf-8").read()
    miss = []
    pats = [
        (r'`references/([A-Za-z0-9._-]+\.md)`', os.path.join(d, "references")),
        (r'`assets/([A-Za-z0-9._-]+\.(?:tpl|sh|json|md))`', os.path.join(d, "assets")),
        (r'`scripts/([A-Za-z0-9._-]+\.sh)`', os.path.join(d, "scripts")),
    ]
    for pat, base in pats:
        for fn in set(re.findall(pat, t)):
            checked += 1
            if not os.path.isfile(os.path.join(base, fn)):
                miss.append(f"{os.path.relpath(base, repo_root)}/{fn}")
    # 指向仓库根的脚本
    for fn in set(re.findall(r'\./scripts/([A-Za-z0-9._-]+\.sh)', t)):
        checked += 1
        if not os.path.isfile(os.path.join(repo_root, "scripts", fn)):
            miss.append(f"scripts/{fn}（仓库根）")
    if miss:
        print(f"  ✗ {name}/README.md 引用了不存在的文件：{'、'.join(miss)}")
        bad += 1
if bad == 0:
    print(f"  ✓ README 的 {checked} 处内部引用全部存在")
else:
    print(f"  （{bad} 个 README 有断链）")
sys.exit(1 if bad else 0)
PY
)" || FAIL=$((FAIL+1))
printf '%s\n' "$_readme_out"
echo ""
echo "== 模板内部链接 =="
# 注意 set -e：python 非零退出会当场掐断整个脚本，后面的门禁一条都不跑，
# 所以必须用 `|| LINK_RC=$?` 接住退出码再喂给 FAIL，不能直接 `PY` 后取 $?。
LINK_RC=0
python3 - "$SKILLS_DIR" <<'PY' || LINK_RC=$?
import os, re, sys
skills_dir = sys.argv[1]
bad = 0
for name in sorted(os.listdir(skills_dir)):
    kit = os.path.join(skills_dir, name, "assets", "doc-kit")
    if not os.path.isdir(kit):
        continue

    def gen(rel):
        p = rel[len("_root/"):] if rel.startswith("_root/") else "docs/" + rel
        return p[:-4] if p.endswith(".tpl") else p

    existing = set()
    for dp, _, fs in os.walk(kit):
        for f in fs:
            if f.endswith(".tpl"):
                rel = os.path.relpath(os.path.join(dp, f), kit).replace("\\", "/")
                existing.add(os.path.normpath(gen(rel)))

    for dp, _, fs in os.walk(kit):
        for f in fs:
            if not f.endswith(".tpl"):
                continue
            rel = os.path.relpath(os.path.join(dp, f), kit).replace("\\", "/")
            gp = os.path.normpath(gen(rel))
            base = os.path.dirname(gp)
            text = open(os.path.join(dp, f), encoding="utf-8").read()
            for m in re.finditer(r"\[[^\]]*\]\(([^)]+)\)", text):
                link = m.group(1).strip()
                if link.startswith(("http", "#", "mailto:", "/", "file:")) or " " in link:
                    continue
                tgt = os.path.normpath(os.path.join(base, link.split("#")[0]))
                # 目录级链接在模板阶段不存在是正常的，只检查 .md 文件级链接
                if link.split("#")[0].endswith(".md") and tgt not in existing:
                    print(f"  ✗ {name}/{rel} -> {link}")
                    bad += 1
if bad == 0:
    print("  ✓ 模板文件级链接全部有效")
sys.exit(1 if bad else 0)
PY
if [ "$LINK_RC" -ne 0 ]; then
  FAIL=$((FAIL+1))
fi

# 5b. 市场分发资产：marketplace.json 与 pack-skill.sh。
# 为什么这两样要进门禁：它们决定「别人能不能装上」。
#   marketplace.json 一旦条目与 skills/ 目录不对应，用户 `/plugin install x@yunbian`
#   会失败，而仓库里看不出来任何异常（JSON 仍是合法 JSON）。
#   pack-skill.sh 一旦语法坏掉，所有单 skill 上架渠道一起断，且没有任何别的检查会跑它。
# 口径：marketplace 的 plugins 必须与 skills/ 子目录**一一对应**（两向都比），
# 且每个 source 指向的目录真的存在、不含 `..`（Claude 校验器明确拒绝 `..`）。
echo ""
echo "== 市场分发资产 =="
MK="$REPO_ROOT/.claude-plugin/marketplace.json"
if [ ! -f "$MK" ]; then
  fail "缺少 .claude-plugin/marketplace.json（Claude /plugin marketplace add 无法工作）"
else
  _mk_out="$(python3 - "$MK" "$SKILLS_DIR" <<'PY'
import json, os, sys
mk, skills_dir = sys.argv[1], sys.argv[2]
try:
    data = json.load(open(mk, encoding="utf-8"))
except Exception as e:
    print(f"  ✗ marketplace.json 不是合法 JSON：{e}"); sys.exit(1)

bad = 0
for k in ("name", "owner", "plugins"):
    if k not in data:
        print(f"  ✗ marketplace.json 缺必需字段 {k}"); bad += 1
if bad:
    sys.exit(1)

entries = {p.get("name"): p for p in data.get("plugins", [])}
dirs = {n for n in os.listdir(skills_dir) if os.path.isdir(os.path.join(skills_dir, n))}

only_entries = sorted(set(entries) - dirs)
only_dirs = sorted(dirs - set(entries))
if only_entries:
    print(f"  ✗ marketplace 里多出 skills/ 中不存在的条目：{'、'.join(only_entries)}"); bad += 1
if only_dirs:
    print(f"  ✗ skills/ 里有未在 marketplace 上架的 skill：{'、'.join(only_dirs)}"); bad += 1

for nm, e in entries.items():
    src = e.get("source")
    if not isinstance(src, str):
        print(f"  ✗ {nm}: source 必须是相对路径字符串"); bad += 1; continue
    if ".." in src:
        print(f"  ✗ {nm}: source 含 '..'（Claude 校验器会拒绝）"); bad += 1; continue
    path = os.path.normpath(os.path.join(os.path.dirname(os.path.dirname(mk)), src))
    if not os.path.isdir(path):
        print(f"  ✗ {nm}: source 指向的目录不存在：{src}"); bad += 1
    elif not os.path.isfile(os.path.join(path, "SKILL.md")):
        print(f"  ✗ {nm}: {src} 里没有 SKILL.md，装上也加载不到"); bad += 1

# --- 展示名一致性（displayName 与 SKILL.md metadata 必须同源）---
# 为什么进门禁：展示名是「市场卡面上的大标题」，它决定别人点不点进来。
# 而它天然会被写在三处（SKILL.md metadata / marketplace.json / 提交到平台时手填），
# 三处各自演化必然漂移——用户在 Claude 里看到「代码审查」、在 WorkBuddy 里
# 看到另一个名字，同一个 skill 变成两个人设。所以口径是：
#   SKILL.md metadata.display_name_zh 是**单一真源**，marketplace.json 的 displayName
#   必须与它逐字相同；缺任何一侧都算错（缺了就会回退显示英文 name）。
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import re as _re

def _frontmatter_value(skill_md, key):
    """从 SKILL.md 的 frontmatter 里读一个顶层或 metadata 下的标量键。
    手写极简 YAML 读取，不引入 PyYAML——本仓库的卖点是零第三方依赖，
    门禁自己更不能靠 pip install。只取 `key: value` 单行标量，够用。"""
    try:
        text = open(skill_md, encoding="utf-8").read()
    except OSError:
        return None
    m = _re.match(r"^---\n(.*?)\n---\n", text, _re.S)
    if not m:
        return None
    body = m.group(1)
    hit = _re.search(rf"^\s*{_re.escape(key)}\s*:\s*(.+?)\s*$", body, _re.M)
    if not hit:
        return None
    v = hit.group(1).strip()
    # 去掉可能的引号包裹
    if len(v) >= 2 and v[0] == v[-1] and v[0] in "\"'":
        v = v[1:-1]
    return v or None

_zh_missing, _en_missing, _mismatch = [], [], []
for nm, e in entries.items():
    skill_md = os.path.join(skills_dir, nm, "SKILL.md")
    if not os.path.isfile(skill_md):
        continue
    zh = _frontmatter_value(skill_md, "display_name_zh")
    en = _frontmatter_value(skill_md, "display_name_en")
    if not zh:
        _zh_missing.append(nm)
    if not en:
        _en_missing.append(nm)
    mk_dn = e.get("displayName")
    if not mk_dn:
        _mismatch.append(f"{nm}: marketplace.json 缺 displayName（会回退显示英文 name）")
    elif not zh:
        _mismatch.append(f"{nm}: marketplace 有 displayName={mk_dn!r} 但 SKILL.md 缺 display_name_zh，无从核对")
    elif mk_dn != zh:
        _mismatch.append(f"{nm}: displayName={mk_dn!r} ≠ SKILL.md display_name_zh={zh!r}（两处漂移，以 SKILL.md 为准）")

if _zh_missing:
    print(f"  ✗ 以下 skill 的 SKILL.md 缺 display_name_zh（市场卡片将没有中文标题）：{'、'.join(sorted(_zh_missing))}"); bad += 1
if _en_missing:
    print(f"  ✗ 以下 skill 的 SKILL.md 缺 display_name_en（英文市场无标题）：{'、'.join(sorted(_en_missing))}"); bad += 1
for msg in _mismatch:
    print(f"  ✗ {msg}"); bad += 1

if bad == 0:
    print(f"  ✓ marketplace.json 合法，{len(entries)} 个条目与 skills/ 一一对应，source 全部可达")
    print(f"  ✓ 展示名同源：{len(entries)} 个 displayName 与 SKILL.md metadata.display_name_zh 逐字一致")
sys.exit(1 if bad else 0)
PY
)" || FAIL=$((FAIL+1))
  printf '%s\n' "$_mk_out"
fi

# pack-skill.sh：语法 + 可执行位 + 真的能打出合法 zip
if [ ! -f "$REPO_ROOT/scripts/pack-skill.sh" ]; then
  fail "缺少 scripts/pack-skill.sh（单 skill 上架渠道全部不可用）"
elif [ ! -x "$REPO_ROOT/scripts/pack-skill.sh" ]; then
  fail "scripts/pack-skill.sh 没有可执行位（CI 里 ./ 调用会失败）"
elif ! bash -n "$REPO_ROOT/scripts/pack-skill.sh" 2>/dev/null; then
  fail "scripts/pack-skill.sh 语法错误"
else
  # 真打一个包出来看结构——只做 bash -n 抓不到"打包逻辑坏了但语法没问题"
  _pk_tmp="$(mktemp -d)"
  _one="$("$REPO_ROOT/scripts/pack-skill.sh" code-review --out "$_pk_tmp" 2>&1 || true)"
  # set -euo pipefail 下 `ls 无匹配` 的 rc=2 会穿透重定向把整个脚本杀掉
  # （实测：连下一行 echo 都不打印），所以这里必须 `|| true` 兜住。
  _zip="$(ls "$_pk_tmp"/*.zip 2>/dev/null | head -1 || true)"
  if [ -z "$_zip" ]; then
    fail "pack-skill.sh 未能生成 zip：$(printf '%s' "$_one" | tail -1)"
  else
    # 顶层必须是 <skill>/ 而不是散文件；且 SKILL.md 与 README.md 必须在包里。
    # 散文件形态会让市场解压出一堆垃圾，这是最常见的打包错误。
    _list="$(unzip -Z1 "$_zip" 2>/dev/null || true)"
    if ! printf '%s' "$_list" | grep -qx 'code-review/SKILL.md'; then
      fail "包内缺少 code-review/SKILL.md 或顶层结构不对（市场解压会散文件）"
    elif ! printf '%s' "$_list" | grep -qx 'code-review/README.md'; then
      fail "包内缺少 code-review/README.md（市场卡片会空白）"
    elif ! printf '%s' "$_list" | grep -qx 'code-review/LICENSE'; then
      fail "包内缺少 code-review/LICENSE（审核会打回或产生授权歧义）"
    elif printf '%s' "$_list" | grep -q 'CHANGELOG.md'; then
      fail "包内不该含 CHANGELOG.md（仓库真源不进分发包；pack-skill.sh 漏排了）"
    else
      ok "pack-skill.sh 可用：zip 顶层为 <skill>/，含 SKILL.md + README.md + LICENSE，且不含 CHANGELOG.md"
    fi
  fi
  rm -rf "$_pk_tmp"
fi

# 6. 版本自检脚本的行为契约（无元数据要静默、落后要报 10 并给命令）
echo ""
echo "== 版本自检脚本 =="
SC_TMP="$(mktemp -d)"
cp -R "$SKILLS_DIR/eng-workflow/." "$SC_TMP/" 2>/dev/null || true
rm -f "$SC_TMP/.install.json"
set +e
sc_out="$(bash "$SC_TMP/scripts/skill_selfcheck.sh" --quiet 2>&1)"; sc_rc=$?
set -e
if [ "$sc_rc" -eq 0 ] && [ -z "$sc_out" ]; then
  ok "缺 .install.json 时静默退出 0"
else
  fail "缺 .install.json 时未静默（rc=${sc_rc}）"
fi
printf '{"skill":"eng-workflow","version":"0.0.1","commit":"0000000000000000000000000000000000000000","repo":"%s","installed_at":"x"}\n' "$REPO_ROOT" > "$SC_TMP/.install.json"
printf '0.0.1\n' > "$SC_TMP/VERSION"   # 副本自身也必须是旧版，否则不算落后
set +e
sc_out="$(bash "$SC_TMP/scripts/skill_selfcheck.sh" --quiet --force 2>&1)"; sc_rc=$?
set -e
if [ "$sc_rc" -eq 10 ]; then
  ok "副本落后时退出 10"
else
  fail "落后未报出（rc=${sc_rc}）"
fi
printf '%s' "$sc_out" | grep -q 'install.sh' && ok "提示含更新命令" || fail "提示缺更新命令"
printf '%s' "$sc_out" | grep -Eq 'PATCH|MINOR|MAJOR' && ok "提示含变更级别" || fail "提示缺变更级别"

# 缓存必须吞不掉尚未处理的更新：写入「上次已查到新版」的缓存，再跑仍须报 10
set +e
sc_out="$(bash "$SC_TMP/scripts/skill_selfcheck.sh" --quiet 2>&1)"; sc_rc=$?
set -e
if [ "$sc_rc" -eq 10 ]; then
  ok "缓存不会吞掉未处理的更新"
else
  fail "更新被 24h 缓存吞掉（rc=${sc_rc}）"
fi

# 离线 + 本地仓库有新版：仍应报出（来源标为未联网），而不是假装通过
set +e
sc_out="$(bash "$SC_TMP/scripts/skill_selfcheck.sh" --offline 2>&1)"; sc_rc=$?
set -e
if [ "$sc_rc" -eq 10 ] && printf '%s' "$sc_out" | grep -q '未联网'; then
  ok "离线时用本地仓库仍能判定落后"
else
  fail "离线时的本地仓库判定不对（rc=${sc_rc}）"
fi

# 离线 + 无可用仓库：必须明说无法判断，退出 0
printf '{"skill":"eng-workflow","version":"0.0.1","repo":"/nonexistent/xyz","installed_at":"x"}\n' > "$SC_TMP/.install.json"
set +e
sc_out="$(bash "$SC_TMP/scripts/skill_selfcheck.sh" --offline 2>&1)"; sc_rc=$?
set -e
if [ "$sc_rc" -eq 0 ] && printf '%s' "$sc_out" | grep -q 'offline'; then
  ok "无来源仓库时明确说明无法判断"
else
  fail "无来源仓库时行为不对（rc=${sc_rc}）"
fi

# 副本高于上游（本地改版未推 / 装了开发版）：不报更新，但必须说清方向，
# 不能输出"已是最新（上游 X）"这种把上游说成旧版的措辞
printf '{"skill":"eng-workflow","version":"9.9.9","repo":"%s","installed_at":"x"}\n' "$REPO_ROOT" > "$SC_TMP/.install.json"
printf '9.9.9\n' > "$SC_TMP/VERSION"
set +e
# 不带 --quiet：本组断言检查的是措辞，quiet 模式按设计不输出任何内容
sc_out="$(bash "$SC_TMP/scripts/skill_selfcheck.sh" --force 2>&1)"; sc_rc=$?
set -e
if [ "$sc_rc" -eq 0 ] && printf '%s' "$sc_out" | grep -q '高于上游'; then
  ok "副本超前时不误报，且措辞点明方向"
else
  fail "副本超前时行为或措辞不对（rc=${sc_rc}）"
fi
rm -rf "$SC_TMP"

# 7. 视觉资源目录与 --ui 裁剪的行为契约
#    项目形态（涉不涉界面）是第二维裁剪，与 full/lite 独立。这三条最容易回归：
#    ① 默认必须给足资源目录 ② --ui no 必须真的不生成 ③ 非界面项目不得再被念叨视觉规范
echo ""
echo "== 视觉资源与 --ui 裁剪 =="
UI_TMP="$(mktemp -d)"
INIT="$SKILLS_DIR/eng-workflow/scripts/init_doc_system.py"
VERIFY="$SKILLS_DIR/eng-workflow/scripts/verify_doc_system.py"

mkdir -p "$UI_TMP/default" && python3 "$INIT" "$UI_TMP/default" --name 演示 >/dev/null 2>&1 || fail "默认 init 失败"
for f in docs/assets/README.md docs/assets/export/miniprogram/README.md \
         docs/assets/icons/README.md docs/versions/assets/README.md docs/design/05-视觉方案.md; do
  [ -f "$UI_TMP/default/$f" ] || fail "默认未生成 $f"
done
if [ -f "$UI_TMP/default/docs/assets/README.md" ]; then
  ok "默认按涉界面生成整套资源目录"
fi
m_ui="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["ui"])' \
  "$UI_TMP/default/docs/.doc-system.json" 2>/dev/null || echo MISSING)"
[ "$m_ui" = "True" ] && ok "默认台账 ui=true" || fail "默认台账 ui=${m_ui}（应为 true）"

mkdir -p "$UI_TMP/noui" && python3 "$INIT" "$UI_TMP/noui" --name 演示 --ui no >/dev/null 2>&1 || fail "--ui no init 失败"
for f in docs/assets docs/versions/assets docs/design/05-视觉方案.md; do
  [ -e "$UI_TMP/noui/$f" ] && fail "--ui no 不该生成 $f"
done
[ -f "$UI_TMP/noui/docs/design/01-系统架构设计.md" ] && ok "非界面裁剪未误伤其他 design 文档" \
  || fail "非界面裁剪误删了 design 下的其他文档"
m_ui="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["ui"])' \
  "$UI_TMP/noui/docs/.doc-system.json" 2>/dev/null || echo MISSING)"
[ "$m_ui" = "False" ] && ok "--ui no 台账 ui=false" || fail "--ui no 台账 ui=${m_ui}（应为 false）"

# 非界面项目跑 verify：不得出现任何视觉/资源目录相关的提醒
set +e
ui_out="$(python3 "$VERIFY" "$UI_TMP/noui" 2>&1)"; ui_rc=$?
set -e
[ "$ui_rc" -eq 0 ] || fail "非界面项目 verify 非 0（rc=${ui_rc}）"
if printf '%s' "$ui_out" | grep -qE 'assets|视觉方案'; then
  fail "非界面项目仍被提醒视觉规范/资源目录"
else
  ok "非界面项目不再被提醒视觉规范"
fi
printf '%s' "$ui_out" | grep -q '涉界面: 否' && ok "报告头标明按非界面验收" \
  || fail "报告头未标明项目形态"

# 涉界面但资源目录被删：必须提醒，且给出 --ui no 这条出路（否则只能一直红着）
rm -rf "$UI_TMP/default/docs/assets"
set +e
ui_out="$(python3 "$VERIFY" "$UI_TMP/default" 2>&1)"; ui_rc=$?
set -e
if [ "$ui_rc" -eq 0 ] && printf '%s' "$ui_out" | grep -q 'assets'; then
  ok "涉界面缺资源目录只警告不报错"
else
  fail "涉界面缺资源目录的处理不对（rc=${ui_rc}）"
fi
printf '%s' "$ui_out" | grep -q -- '--ui no' && ok "提醒里给出非界面项目的出路" \
  || fail "提醒未给出 --ui no 出路"

# lite + 涉界面：重资产跳过、编码必需品保留（图标切图缺了只能随手乱塞）
mkdir -p "$UI_TMP/lite" && python3 "$INIT" "$UI_TMP/lite" --name 演示 --mode lite >/dev/null 2>&1 || fail "lite init 失败"
for f in docs/assets/export/README.md docs/assets/icons/README.md docs/assets/fonts/README.md; do
  [ -f "$UI_TMP/lite/$f" ] || fail "lite 少了编码必需的 $f"
done
for f in docs/assets/design-src docs/assets/mockups docs/versions/assets; do
  [ -e "$UI_TMP/lite/$f" ] && fail "lite 不该生成重资产 $f"
done
ok "lite 资源目录取舍正确（保留 export/icons/fonts，跳过 design-src/mockups）"

# 裁剪不是"少生成"，还包括"把上一轮多生成的清掉"。
# 缺了这条，一个先按默认（涉界面）生成、后判明没有界面的项目，会永远带着
# 05-视觉方案.md 与整套 assets/ —— 文档说"本项目不涉界面"，目录里却躺着一份
# 视觉契约，两份信号互相矛盾；而且 verify 会继续按"涉界面"念叨，永远消不掉。
echo "== --ui no 重跑清理陈旧产物 =="
mkdir -p "$UI_TMP/prune" && python3 "$INIT" "$UI_TMP/prune" --name 演示 >/dev/null 2>&1 \
  || fail "清理场景 init 失败"
[ -f "$UI_TMP/prune/docs/design/05-视觉方案.md" ] || fail "清理场景前提不成立（yes 未生成视觉方案）"
python3 "$INIT" "$UI_TMP/prune" --name 演示 --ui no >/dev/null 2>&1 \
  || fail "--ui no 重跑失败"
[ -e "$UI_TMP/prune/docs/design/05-视觉方案.md" ] \
  && fail "--ui no 重跑后视觉方案仍在（陈旧产物未清理，项目永远无法收敛到非界面形态）"
[ -e "$UI_TMP/prune/docs/assets" ] \
  && fail "--ui no 重跑后 assets/ 仍在（陈旧产物未清理）"
[ -d "$UI_TMP/prune/docs/design" ] \
  || fail "清理视觉方案时误删了整个 design/ 目录"
[ -f "$UI_TMP/prune/docs/design/01-系统架构设计.md" ] \
  || fail "清理视觉产物时误删了 design 下其他文档"
m_prune="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["ui"])' \
  "$UI_TMP/prune/docs/.doc-system.json" 2>/dev/null || echo MISSING)"
[ "$m_prune" = "False" ] && ok "--ui no 重跑清理视觉产物且台账同步为 ui=false" \
  || fail "--ui no 重跑后台账 ui=${m_prune}（未同步，verify 会继续按涉界面校验）"

# 反向：**用户填过内容的文件必须保留**。生成器无权判断"你写的这份视觉方案没用了"。
# 这条与上一条互补——只有上一条的话，实现可以是"无脑删整个目录"，那会毁数据。
echo "== --ui no 重跑不毁用户内容 =="
mkdir -p "$UI_TMP/keep" && python3 "$INIT" "$UI_TMP/keep" --name 演示 >/dev/null 2>&1 \
  || fail "保留场景 init 失败"
MARK="${UI_MARK:-USER_VISUAL_CONTENT_MARK}"
printf '\n%s\n' "$MARK" >> "$UI_TMP/keep/docs/design/05-视觉方案.md"
printf '\n%s\n' "$MARK" >> "$UI_TMP/keep/docs/assets/icons/README.md"
python3 "$INIT" "$UI_TMP/keep" --name 演示 --ui no >/dev/null 2>&1 \
  || fail "保留场景 --ui no 重跑失败"
grep -q "$MARK" "$UI_TMP/keep/docs/design/05-视觉方案.md" 2>/dev/null \
  && ok "填过内容的视觉方案被保留（不因裁剪而毁用户数据）" \
  || fail "填过内容的视觉方案被删了——裁剪必须只删未改动的模板副本"
grep -q "$MARK" "$UI_TMP/keep/docs/assets/icons/README.md" 2>/dev/null \
  && ok "填过内容的 assets 子文件被保留，同目录其余模板副本已清理" \
  || fail "填过内容的 assets 子文件被删了（整目录 rmtree，未逐文件判定）"


# 「不适用就删掉」的载体目录（ios / android / miniprogram）必须被当作**合规表达**，
# 不能当成"缺文件"。模板明写要删，校验器却报"缺文件/断链"并建议重跑 init——
# 而重跑 init 恰好会把目录建回来，与文档正相反。照文档做被工具骂、照工具做违背文档，
# 人只能二选一。反向验证：删 web/（真必备）仍须报警，否则说明豁免范围过大。
echo "== 删掉不适用载体目录不被当成缺文件 =="
mkdir -p "$UI_TMP/carrier" && python3 "$INIT" "$UI_TMP/carrier" --name 演示 >/dev/null 2>&1 \
  || fail "载体裁剪场景 init 失败"
[ -d "$UI_TMP/carrier/docs/assets/export/ios" ] || fail "载体裁剪场景前提不成立（未生成 ios/）"
rm -rf "$UI_TMP/carrier/docs/assets/export/ios" \
       "$UI_TMP/carrier/docs/assets/export/android" \
       "$UI_TMP/carrier/docs/assets/export/miniprogram"
_carrier_out="$(python3 "$VERIFY" "$UI_TMP/carrier" 2>&1 || true)"
printf '%s' "$_carrier_out" | grep -qE '缺 [0-9]+ 个文件|可能上次 init 被中断' \
  && fail "删掉不适用载体目录后仍被当成缺文件（会诱导重跑 init 把目录建回来，与模板'不适用就删掉'相反）" \
  || ok "删掉 ios/android/miniprogram 不再报缺文件"
printf '%s' "$_carrier_out" | grep -q '断链' \
  && fail "删掉不适用载体目录后出现断链报警（应为豁免，否则逼人把目录建回来）" \
  || ok "指向已删载体目录的链接不作为断链"

# 反向：豁免不能过宽——web/ 是真必备，删了必须报警
rm -rf "$UI_TMP/carrier/docs/assets/export/web"
python3 "$VERIFY" "$UI_TMP/carrier" 2>&1 | grep -qE '缺 [0-9]+ 个文件' \
  && ok "删掉必备的 export/web/ 仍会报警（豁免范围没有过大）" \
  || fail "删掉必备的 export/web/ 不报警——豁免范围过宽，会放过真正的缺文件"


# 骨架版本落后但一个文件都不缺时，警告必须给出**可执行动作**。
# 原先这条分支只说「迁移由人决定」，而人手里没有任何动作可做：没有文件要补，
# 跑 init 只会往 history 追加（顶层 version 不动），上 --force 会把已填内容全重写。
# 于是这条警告的实际处理方式是「忽略它」或「手工改 JSON」——前者让警告失去意义，
# 后者没人知道该改什么。警告说得对但没有出路，等于没说。
echo "== 骨架版本落后但零缺文件时给出确切动作 =="
mkdir -p "$UI_TMP/behind" && python3 "$INIT" "$UI_TMP/behind" --name 演示 >/dev/null 2>&1 \
  || fail "版本落后场景 init 失败"
# 只把台账版本改低，文件一个不删——模拟「迁移做完了但版本号忘了跟」
python3 - "$UI_TMP/behind/docs/.doc-system.json" <<'PY'
import json, sys
p = sys.argv[1]
m = json.load(open(p, encoding="utf-8"))
m["version"] = "1.0.0"
json.dump(m, open(p, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
PY
_behind_out="$(python3 "$VERIFY" "$UI_TMP/behind" 2>&1 || true)"
printf '%s' "$_behind_out" | grep -q '缺 [0-9]* 个当前版本应有的文件' \
  && fail "零缺文件时仍报「缺文件」（会把人引去跑 --force，重写已填内容）" \
  || ok "零缺文件时不谎报缺文件"
printf '%s' "$_behind_out" | grep -q '把 docs/.doc-system.json 的 "version" 改成' \
  && ok "零缺文件时给出确切动作（改台账 version，别跑 --force）" \
  || fail "零缺文件时只说「迁移由人决定」，没给出任何可执行动作——警告等于噪音"
printf '%s' "$_behind_out" | grep -q '不必跑 --force' \
  && ok "明确劝阻 --force（它会重写已填内容）" \
  || fail "没提醒 --force 会重写已填内容——人很可能顺手用它"
# 反向：真有缺文件时，必须回到「列出缺哪些 + 重跑 init」，不能说「不缺文件」
mv "$UI_TMP/behind/docs/optimizations.md" "$UI_TMP/behind/_moved.md"
_behind2="$(python3 "$VERIFY" "$UI_TMP/behind" 2>&1 || true)"
printf '%s' "$_behind2" | grep -q '缺 1 个当前版本应有的文件' \
  && ok "真有缺文件时仍列清单（新分支没有盖掉原行为）" \
  || fail "真有缺文件时不再列清单——新分支盖掉了原行为"
printf '%s' "$_behind2" | grep -q '把 docs/.doc-system.json 的 "version" 改成' \
  && fail "有缺文件时却说「不缺文件」，会让人只改版本号而不补文件" \
  || ok "有缺文件时不谎称不缺"


# `adoption/00-接入盘点.md` 要求逐行写出「接入前有哪些旧文件」以及判废去向，
# 判为「废弃/合并」的那些**按定义就不存在了**。原来的悬空引用检查照查，
# 于是一份填得完全正确的接入盘点表必然报一堆悬空——为了不报警只能不写路径，
# 而"能追到具体文件"正是这张表唯一的价值。豁免只限 adoption/ 目录，
# 其他位置的悬空引用照旧要报。
echo "== 接入盘点表的旧文件路径不作悬空引用 =="
mkdir -p "$UI_TMP/hist" && python3 "$INIT" "$UI_TMP/hist" --name 演示 >/dev/null 2>&1 \
  || fail "历史台账场景 init 失败"
printf '\n参考 `docs/旧需求.md` 与 `docs/已废弃接口.md`\n' >> "$UI_TMP/hist/docs/adoption/00-接入盘点.md"
printf '\n参考 `docs/这个真的不存在.md`\n' >> "$UI_TMP/hist/docs/note.md"
_hist_out="$(python3 "$VERIFY" "$UI_TMP/hist" 2>&1 || true)"
printf '%s' "$_hist_out" | grep -q '悬空引用: docs/adoption/00-接入盘点.md' \
  && fail "接入盘点表里记录旧文件路径被当成悬空引用（会导致没人敢写路径，表就失去价值）" \
  || ok "接入盘点表记录已废弃的旧文件路径不算悬空"
printf '%s' "$_hist_out" | grep -q '悬空引用: docs/note.md' \
  && ok "adoption/ 之外的真实悬空引用仍会报警（豁免范围没有过大）" \
  || fail "adoption/ 之外的真实悬空引用不报了——豁免范围过宽"


# 模板 `versions/registry.md` §二 明写「两个号段各自独立计数，互不占用对方的号」，
# 但占号脚本原来只拿版本号当唯一键，于是：
#   - docs 行在表里看不出与功能行的区别（版本列都是 vX.Y.Z）；
#   - `claim v1.2.3 --docs` 想占 v1.2.3 会被判"已被占用"；
#   - land 之后 check 又去找 refs/tags/v1.2.3 而不是 docs-v1.2.3。
# 结果：文档承诺的机制**根本不存在**，而且没有任何报错——这比报错更糟，它让人以为用上了。
echo "== 两个号段各自独立计数 =="
_VCTMP="$UI_TMP/verclaim"
rm -rf "$_VCTMP" && mkdir -p "$_VCTMP"
git init -q --bare "$_VCTMP/remote.git" 2>/dev/null || fail "无法创建裸仓库"
git clone -q "$_VCTMP/remote.git" "$_VCTMP/work" 2>/dev/null || fail "无法 clone 裸仓库"
_vc_rc=0
(
  cd "$_VCTMP/work" || exit 1
  git config user.email gate@example.com
  git config user.name gate
  python3 "$INIT" "$_VCTMP/work" --name 演示 >/dev/null 2>&1 || exit 1
  # 用仓库当前版本的脚本，不是 init 生成的那份（要验的是待发的改动）
  cp "$SKILLS_DIR/eng-workflow/assets/doc-kit/_root/scripts/version-claim.sh.tpl" scripts/version-claim.sh
  chmod +x scripts/version-claim.sh
  # 这个仓库是门禁装好之后的"初始化"场景：main 上还没有任何提交，
  # 必须走 ALLOW_MAIN_COMMIT=1 这个逃生口——正是 AGENTS.md §8.3 写明的
  # 三类例外之一（初始化仓库）。不加就直接被 pre-commit 拒，场景静默失败。
  git add -A >/dev/null 2>&1 && ALLOW_MAIN_COMMIT=1 ALLOW_NO_VERSION=1 \
    git commit -qm init >/dev/null 2>&1
  git branch -m main >/dev/null 2>&1
  git push -q -u origin main >/dev/null 2>&1 || exit 1

  ./scripts/version-claim.sh claim v1.2.3 --topic 功能一 >/dev/null 2>&1 || exit 1
  git pull -q --rebase origin main >/dev/null 2>&1
  # 同一版本号、不同号段：必须能共存
  ./scripts/version-claim.sh claim v1.2.3 --docs --topic 文档一 >/dev/null 2>&1 || exit 2
  git pull -q --rebase origin main >/dev/null 2>&1

  ./scripts/version-claim.sh land v1.2.3 >/dev/null 2>&1 || exit 3
  git tag -a v1.2.3 -m "feat: 功能一" >/dev/null 2>&1 || exit 3
  ./scripts/version-claim.sh land docs-v1.2.3 >/dev/null 2>&1 || exit 4
  git tag -a docs-v1.2.3 -m "docs: 文档一" >/dev/null 2>&1 || exit 4
  ./scripts/version-claim.sh check >/dev/null 2>&1 || exit 5

  # 两池互不影响：功能号占掉 v1.2.4 后，文档池的 next 仍是 docs-v1.2.4
  ./scripts/version-claim.sh claim v1.2.4 --topic 功能二 >/dev/null 2>&1 || exit 6
  git pull -q --rebase origin main >/dev/null 2>&1
  _n="$(./scripts/version-claim.sh next 2>&1)"
  _d="$(./scripts/version-claim.sh next --docs 2>&1)"
  [ "$_n" = "v1.2.5" ] || { echo "功能号 next 应为 v1.2.5，实为 $_n" >&2; exit 7; }
  [ "$_d" = "docs-v1.2.4" ] || { echo "文档号 next 应为 docs-v1.2.4，实为 $_d" >&2; exit 8; }

  # 反向一：版本列写 docs- 前缀必须被点名（否则唯一键会拼成 docs-docs-vX.Y.Z）。
  # 注入位置要落在「占用表」内部——追加到文件末尾会落到后面的
  # 「多会话推荐姿势」那张表之后，校验器按表头锚定根本读不到，断言会假绿。
  _vc_reg="$PWD/docs/versions/registry.md"
  python3 - "$_vc_reg" <<'PYEOF' || exit 9
import sys, pathlib
reg = pathlib.Path(sys.argv[1])
lines = reg.read_text(encoding="utf-8").splitlines()
hdr = next(i for i, l in enumerate(lines) if "占号时间" in l)
end = hdr + 1
while end < len(lines) and lines[end].lstrip().startswith("|"):
    end += 1
lines.insert(end, "| docs-v9.9.9 | docs-v | claimed | 反例 | gate | 2026-01-01 | — |")
reg.write_text("\n".join(lines) + "\n", encoding="utf-8")
PYEOF
  _vc_o="$(python3 "$VERIFY" "$_VCTMP/work" 2>&1 || true)"
  case "$_vc_o" in *"版本列只写"*) : ;; *) exit 10 ;; esac

  # 反向二：非法号段值必须被点名（写错会让 claim 按 v 处理，两个池子又混在一起）。
  # 改上一步注入那一行的号段列，而不是再追加一行——追加会落到表外读不到。
  python3 - "$_vc_reg" <<'PYEOF' || exit 11
import sys, pathlib
reg = pathlib.Path(sys.argv[1])
t = reg.read_text(encoding="utf-8")
assert "| docs-v9.9.9 | docs-v | claimed" in t, "上一步的反例行不在占用表内，注入位置错了"
reg.write_text(t.replace("| docs-v9.9.9 | docs-v | claimed", "| v9.9.9 | docs | claimed"), encoding="utf-8")
PYEOF
  _vc_o="$(python3 "$VERIFY" "$_VCTMP/work" 2>&1 || true)"
  case "$_vc_o" in *"号段列无法识别"*) : ;; *) exit 12 ;; esac
  exit 0
) || _vc_rc=$?
case "$_vc_rc" in
  0)  ok "两号段可共存、各自 land/check、next 分池、非法写法被点名" ;;
  2)  fail "同版本号不同号段无法共存——'两个号段独立计数'在脚本里不存在" ;;
  4)  fail "land docs-v1.2.3 失败——docs 号段的唯一键没被当成 tag 名" ;;
  5)  fail "两个号段各自 land + tag 之后 check 仍不一致" ;;
  7|8) fail "next 没有按号段分池（命中 ${_vc_rc}）" ;;
  10) fail "版本列写 docs-v9.9.9 未被拒绝——允许它会拼出 docs-docs-v9.9.9" ;;
  12) fail "号段列传了非法值却没人管——claim 会按 v 处理，两个池子又混在一起" ;;
  *)  fail "占号号段门禁场景异常退出（rc=${_vc_rc}）" ;;
esac


# 这类漏网单看目录存不存在查不出来——文件都在，只是内容还在描述一套不存在的落点。
if printf '%s' "$(grep -hE '^\| S3 |^\| S9 |S3 技术设计|G3 设计门' \
     "$UI_TMP/noui/docs/README.md" "$UI_TMP/noui/docs/WORKFLOW.md" 2>/dev/null)" \
   | grep -qE 'assets|视觉方案|视觉约定'; then
  fail "非界面产物的工序表/门禁仍把视觉产物写成落点"
else
  ok "非界面产物的工序表与门禁已去掉视觉落点"
fi
# 反过来：涉界面产物必须保留这些落点，别把条件块写反
if grep -hE '^\| S3 |S3 技术设计' "$UI_TMP/default/docs/README.md" \
     "$UI_TMP/default/docs/WORKFLOW.md" 2>/dev/null | grep -q 'assets'; then
  ok "涉界面产物的工序表保留了 assets 落点"
else
  fail "涉界面产物的工序表丢了 assets 落点（条件块可能写反）"
fi

# 手工改台账（full 项目后判明是纯后端，把 ui 改成 false 并删掉资源目录）：
# 此时文档里指向 assets/ 的链接还在，verify 必须把它们算作"预期缺席"而不是断链。
# 少了这条，用户本来只想消掉一条提醒，结果换来满屏断链错误。
mkdir -p "$UI_TMP/stale" && python3 "$INIT" "$UI_TMP/stale" --name 演示 >/dev/null 2>&1
python3 - "$UI_TMP/stale/docs/.doc-system.json" <<'PY'
import json, sys
p = sys.argv[1]
d = json.load(open(p, encoding="utf-8"))
d["ui"] = False
json.dump(d, open(p, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
PY
rm -rf "$UI_TMP/stale/docs/assets"
set +e
ui_out="$(python3 "$VERIFY" "$UI_TMP/stale" 2>&1)"; ui_rc=$?
set -e
if [ "$ui_rc" -eq 0 ] && ! printf '%s' "$ui_out" | grep -q '断链'; then
  ok "手工改 ui=false 后不把 assets 链接算成断链"
else
  fail "手工改 ui=false 后报出断链（rc=${ui_rc}）"
fi
# 生成的 .sh 必须可直接执行。文档教的是 `./scripts/version-claim.sh claim ...`，
# 而生成器若用 write_text 落盘就是 0644 —— 陌生人照 README 走第二步直接 permission denied，
# 且报错完全指不到成因。这条断言盯的是「文档写的运行方式和产物权限是否一致」，
# 不是笼统的「文件存在」。
mkdir -p "$UI_TMP/exec" && python3 "$INIT" "$UI_TMP/exec" --name 演示 >/dev/null 2>&1 \
  || fail "权限检查用 init 失败"
VC="$UI_TMP/exec/scripts/version-claim.sh"
if [ -f "$VC" ] && [ -x "$VC" ]; then
  ok "生成的 scripts/version-claim.sh 带执行位（./ 可直接跑）"
else
  fail "生成的 scripts/version-claim.sh 不可执行——README 教的 ./ 调用会报 permission denied"
fi
# 真的跑一次，避免"权限位对了但脚本本身起不来"
set +e
vc_out="$(cd "$UI_TMP/exec" && ./scripts/version-claim.sh next 2>&1)"; vc_rc=$?
set -e
if [ "$vc_rc" -eq 0 ] && printf '%s' "$vc_out" | grep -qE '^v[0-9]+\.[0-9]+\.[0-9]+$'; then
  ok "用 ./ 调用 version-claim.sh next 能正常输出下一个版本号"
else
  fail "用 ./ 调用 version-claim.sh next 失败（rc=${vc_rc}，输出：${vc_out}）"
fi
# 存量项目自愈：旧生成器落的 0644，重跑一次必须补上执行位且不改内容
chmod 644 "$VC"
before_sum="$(cksum < "$VC")"
python3 "$INIT" "$UI_TMP/exec" --name 演示 >/dev/null 2>&1 || fail "存量修复重跑失败"
after_sum="$(cksum < "$VC")"
if [ -x "$VC" ] && [ "$before_sum" = "$after_sum" ]; then
  ok "存量项目重跑补上执行位，且脚本内容一字未改"
else
  fail "存量项目重跑未正确补执行位，或擅自改了内容"
fi

# README 里那张「四种裁剪组合各生成多少文件」的表必须与实测一致。
# 这不是洁癖：陌生人会拿它清点自己装出来的目录，数字对不上第一反应就是
# "是不是装坏了"，然后开始怀疑整套东西。让文档跟着模板走，别让人猜。
for pair in full:yes full:no lite:yes lite:no; do
  m="${pair%%:*}"; u="${pair##*:}"
  d="$UI_TMP/cnt-$m-$u"
  mkdir -p "$d"
  python3 "$INIT" "$d" --name 演示 --mode "$m" --ui "$u" >/dev/null 2>&1 || fail "计数用 init 失败（${m}/${u}）"
  actual="$(find "$d" -type f | wc -l | tr -d ' ')"
  # 从 README 表格里**实际读出**声明的数字。
  # 早先这里是把 70/56/49/39 写死在脚本里的：于是"改模板忘了改 README"这件事
  # 根本抓不到——脚本只是拿自己跟自己对账，比的是两处硬编码是否相同。
  # 门禁的自检对象必须是**被测文档**，不能是门禁自己抄的一份副本。
  if [ "$m" = "full" ] && [ "$u" = "yes" ]; then row_pat='`full`（默认）'
  elif [ "$m" = "full" ]; then row_pat='`full` | 否'
  elif [ "$u" = "yes" ]; then row_pat='`lite` | 是'
  else row_pat='`lite` | 否'
  fi
  # 注意：grep 无匹配时 rc=1，在 set -o pipefail 下会当场掐断整个脚本，
  # 后面 fail "表格格式变了" 这句提示永远打不出来。必须 `|| true` 兜住。
  claimed="$(grep -F "$row_pat" "$REPO_ROOT/README.md" 2>/dev/null \
    | head -1 | tr '|' '\n' | sed -n '4p' | tr -cd '0-9' || true)"
  if [ -z "$claimed" ]; then
    fail "README 的文件数表里找不到 $m/$u 这一行（表格格式变了？）"
    continue
  fi
  if [ "$actual" = "$claimed" ]; then
    ok "README 声称 $m/$u 生成 ${claimed} 个文件，实测一致"
  else
    fail "README 声称 $m/$u 生成 ${claimed} 个文件，实测 ${actual} 个——改模板必须同步改 README 那张表"
  fi
done
rm -rf "$UI_TMP"

# 8. 1.11.1 新增的三项能力：--force 备份 / 反引号引用检查 / 版本漂移列缺失文件
#    这三条的共同点是"以前静默失效"：--force 覆盖不备份（数据丢失）、
#    反引号引用漏检（文档指向空气却报 0 错）、版本落后只说"该迁移了"不说缺什么。
#    所以断言都做**正反两向**：注入缺陷必须红，还原必须绿。
echo ""
echo "== --force 备份 / 引用检查 / 版本漂移 =="
ENH_TMP="$(mktemp -d)"
trap 'rm -rf "$ENH_TMP"' EXIT
SKILL_PY="$SKILLS_DIR/eng-workflow/scripts"
MARK="USER_REAL_CONTENT_MARK"

# 8a. --force 覆盖前必须留备份，且备份里能找回原内容
#     init 要求目标目录已存在（不会替你造路径），所以每个用例先 mkdir -p。
mkdir -p "$ENH_TMP/a" "$ENH_TMP/b" "$ENH_TMP/c"
python3 "$SKILL_PY/init_doc_system.py" "$ENH_TMP/a" --name A --mode full >/dev/null 2>&1
printf '半年前的%s\n' "$MARK" > "$ENH_TMP/a/AGENTS.md"
python3 "$SKILL_PY/init_doc_system.py" "$ENH_TMP/a" --name A --mode full --force >/dev/null 2>&1
BK="$(find "$ENH_TMP/a" -maxdepth 1 -type d -name '.doc-system-backup-*' | head -1)"
if [ -z "$BK" ]; then
  fail "--force 覆盖了文件却没有备份目录"
elif ! grep -rq "$MARK" "$BK"; then
  fail "--force 有备份目录，但里面找不到被覆盖的原内容"
elif [ ! -f "$BK/RESTORE.md" ]; then
  fail "备份目录缺 RESTORE.md（用户不知道该怎么恢复）"
else
  ok "--force 覆盖前备份原内容，并给出恢复说明"
fi

# 8b. 不带 --force 时不该凭空造出备份目录
python3 "$SKILL_PY/init_doc_system.py" "$ENH_TMP/b" --name B --mode full >/dev/null 2>&1
python3 "$SKILL_PY/init_doc_system.py" "$ENH_TMP/b" --name B --mode full >/dev/null 2>&1
if [ -n "$(find "$ENH_TMP/b" -maxdepth 1 -type d -name '.doc-system-backup-*' | head -1)" ]; then
  fail "没加 --force 却生成了备份目录（不该覆盖却备份 = 噪音）"
else
  ok "非 --force 不产生备份目录"
fi

# 8c. 反引号里的悬空引用必须被查出来（Markdown 链接之外的那一半）
printf '\n参见 `design/99-根本不存在.md`。\n' >> "$ENH_TMP/b/docs/design/01-系统架构设计.md"
OUT_REF="$(cd "$ENH_TMP/b" && python3 "$SKILL_PY/verify_doc_system.py" 2>&1 || true)"
if printf '%s' "$OUT_REF" | grep -q 'design/99-根本不存在'; then
  ok "反引号悬空引用被抓到"
else
  fail "反引号引用指向不存在的文件，verify 却没报（回到 1.11.0 的假阴性）"
fi

# 8d. 但**真实存在的**源码树路径不能被误报（这条最怕过度收紧）
mkdir -p "$ENH_TMP/b/frontend/admin/src/help/docs"
printf '# ch\n' > "$ENH_TMP/b/frontend/admin/src/help/docs/ch08-x.md"
printf '\n后台见 `help/docs/ch08-x.md`。\n' >> "$ENH_TMP/b/docs/design/01-系统架构设计.md"
OUT_SRC="$(cd "$ENH_TMP/b" && python3 "$SKILL_PY/verify_doc_system.py" 2>&1 || true)"
if printf '%s' "$OUT_SRC" | grep -q 'ch08-x'; then
  fail "源码树里真实存在的文件被报成悬空（路径基准是各端源码根，文档不可能知道）"
else
  ok "源码树里存在的引用不误报"
fi

# 8e. 版本落后时必须列出**具体缺失文件**，而不是只说一句"该迁移了"
#     注意：只改 version 字段不够——文件都还在，自然没有"缺失"。
#     真实场景是旧版骨架本来就没生成那些文件，所以要真的删掉几个再比。
python3 "$SKILL_PY/init_doc_system.py" "$ENH_TMP/c" --name C --mode full >/dev/null 2>&1
python3 - "$ENH_TMP/c" <<'PY'
import json, sys, pathlib
p = pathlib.Path(sys.argv[1]) / "docs/.doc-system.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["version"] = "1.8.0"
p.write_text(json.dumps(d, ensure_ascii=False, indent=2), encoding="utf-8")
PY
rm -f "$ENH_TMP/c/docs/cicd/README.md" "$ENH_TMP/c/docs/config/README.md"
OUT_VER="$(cd "$ENH_TMP/c" && python3 "$SKILL_PY/verify_doc_system.py" 2>&1 || true)"
if printf '%s' "$OUT_VER" | grep -q '当前版本应有的文件'; then
  ok "版本漂移时列出缺失文件清单"
else
  fail "版本落后只说了要迁移，没列缺哪些文件（用户无法行动）"
fi

# 8. 版本号抢占：注册表 + version-claim.sh 的行为契约
#    这是多会话/多 Agent 并行时不抢同一个 tag 的唯一机制，最怕的是"看起来能用但仲裁失效"：
#    并发下两人都占到同一个号，问题会一直到打 tag 才暴露。
#
#    实现在 scripts/test-version-claim.sh，**CI 调的是同一份**。
#    之前 CI 里手工抄了一份副本，两边很快漂移，且 CI 那份从未真正跑过
#    （1.9.0 一直未提交），第一次进 CI 就炸了两个错。同一段逻辑只能有一份。
echo ""
echo "== 版本号抢占 =="
if bash "$REPO_ROOT/scripts/test-version-claim.sh"; then
  VC_OK=0
else
  VC_OK=1
  FAIL=$((FAIL+1))
fi

# 下面这几条要检查"生成出来的骨架"里有没有这些规则，所以需要一份真实产物。
# 单独建一份目录（不复用 test-version-claim.sh 里的临时目录——那个脚本自己会清）。
VC_TMP_AGENTS_DIR="$(mktemp -d)"
mkdir -p "$VC_TMP_AGENTS_DIR"
python3 "$INIT" "$VC_TMP_AGENTS_DIR" --name 演示 >/dev/null 2>&1
VC_TMP_AGENTS="$VC_TMP_AGENTS_DIR/AGENTS.md"

# 规则必须落到"对方仓库的 AGENTS.md"上——那才是 agent 的第一入口。
# 只写在 docs/versions/registry.md 里不够：agent 未必会去读那份，但一定会读 AGENTS.md。
# 这几条容易在改模板时被顺手删掉，且删了没有任何报错，所以钉成断言。
AG="$VC_TMP_AGENTS"
ag_missing=""
# 导航检查必须限定在 §6 那张表里。全文 grep 会误判：§8.2 正文也提到 registry.md，
# 导航行被删掉后照样能命中，等于这条断言恒真（反向验证时确实假通过了）。
NAV="$(awk '/^## 6\. 文档导航/,/^## 7\./' "$AG" 2>/dev/null)"
printf '%s' "$NAV" | grep -q 'docs/versions/registry.md' || ag_missing="${ag_missing} 导航未列注册表"
printf '%s' "$NAV" | grep -q '唯一仲裁点' || ag_missing="${ag_missing} 导航未标明唯一仲裁点"
grep -q '先占号再动工' "$AG" 2>/dev/null || ag_missing="${ag_missing} 缺『先占号再动工』"
grep -q '占号必须推到远端' "$AG" 2>/dev/null || ag_missing="${ag_missing} 缺『占号必须推远端』"
grep -q 'git add -A' "$AG" 2>/dev/null || ag_missing="${ag_missing} 缺『不要 git add -A』"
grep -q '不隔离' "$AG" 2>/dev/null || ag_missing="${ag_missing} 缺 worktree 不隔离 refs 的说明"
if [ -z "$ag_missing" ]; then
  ok "AGENTS.md 含完整抢占规则（导航 + 三条硬规则 + worktree 局限）"
else
  fail "AGENTS.md 缺抢占规则：${ag_missing}"
fi

# 检索补充的四条：都是"照直觉做会错"的地方，缺了 agent 会犯同样的错。
ag2=""
grep -q '端口' "$AG" 2>/dev/null && grep -q '测试数据库' "$AG" 2>/dev/null \
  || ag2="${ag2} 缺并行三样（端口/测试库/依赖）"
grep -q 'concurrency' "$AG" 2>/dev/null || ag2="${ag2} 缺 CI 并发说明"
grep -q '\-\-at' "$AG" 2>/dev/null || ag2="${ag2} 缺 land --at 纠正路径"
if [ -z "$ag2" ]; then
  ok "AGENTS.md 含并行实践补充（端口/测试库、CI 并发、land --at）"
else
  fail "AGENTS.md 缺并行实践：${ag2}"
fi

# 「开工必读」只能有两份。四处各说各的（两件/三件/四件/五件，实测最大差 8716 token）
# 比单处超标更糟：agent 不知道听谁的，且"必读范围"本身成了双真源。
# 注意 set -e：grep -q 命中返回 0、未命中返回 1，所以用 if 而不是裸调用。
GE="$VC_TMP_AGENTS_DIR/docs/README.md"
stale=""
for s in 必读三件套 必读四件 必读五件; do
  if grep -q -- "$s" "$GE" 2>/dev/null; then stale="${stale} ${s}"; fi
done
if [ -z "$stale" ]; then
  ok "开工必读口径统一（docs/README.md 只有两份）"
else
  fail "docs/README.md 残留过期必读口径：${stale}"
fi

# Claude Code 读 CLAUDE.md 不读 AGENTS.md——缺指针则整套规则在 Claude Code 里不生效。
CL="$VC_TMP_AGENTS_DIR/CLAUDE.md"
if [ -f "$CL" ] && grep -q 'AGENTS.md' "$CL" 2>/dev/null; then
  ok "CLAUDE.md 入口指针存在且指向 AGENTS.md"
else
  fail "缺 CLAUDE.md 指针（Claude Code 不读 AGENTS.md，规则会完全失效）"
fi

# 周期审查机制必须真的在骨架里，否则"该全面审一次了"永远没人提。
# 这几条同时是 S10-R 的落地检查：判据、锚点、触角、判据信号、变异抽验缺一不可。
AL="$VC_TMP_AGENTS_DIR/docs/audit/01-审查台账.md"
AB="$VC_TMP_AGENTS_DIR/docs/audit/00-审查基线.md"
au=""
[ -f "$AL" ] || au="${au} 缺 01-审查台账.md"
[ -f "$AB" ] || au="${au} 缺 00-审查基线.md"
if [ -f "$AL" ]; then
  grep -q '触发判据' "$AL" 2>/dev/null || au="${au} 台账缺「触发判据」节"
  grep -q '提交范围' "$AL" 2>/dev/null || au="${au} 台账缺锚点表的提交范围列"
  grep -q '只追加' "$AL" 2>/dev/null || au="${au} 台账缺「锚点只追加不篡改」规则"
fi
if [ -f "$AB" ]; then
  grep -q '触角' "$AB" 2>/dev/null || au="${au} 基线缺「触角」（只给维度名等于没审）"
  grep -q '不合格信号' "$AB" 2>/dev/null || au="${au} 基线缺「不合格信号」判据"
  grep -q '变异' "$AB" 2>/dev/null || au="${au} 基线缺「变异抽验」（测试有效性唯一证据）"
fi
if [ -z "$au" ]; then
  ok "周期审查机制在位（判据 + 锚点 + 触角 + 不合格信号 + 变异抽验）"
else
  fail "周期审查机制不完整：${au}"
fi

# S10-R 必须写进工序地图：只在 skill 里有方法论、项目里看不到，就不会有人执行。
WF="$VC_TMP_AGENTS_DIR/docs/WORKFLOW.md"
if [ -f "$WF" ] && grep -q 'S10-R' "$WF" 2>/dev/null \
   && grep -q '强制信号' "$WF" 2>/dev/null; then
  ok "WORKFLOW.md 含 S10-R 分支与强制信号判据"
else
  fail "WORKFLOW.md 缺 S10-R 周期审查分支（人或 agent 都不会想到要审）"
fi

# 注册表必须指到环境提升线路。这条单列成**硬失败**而不是警告：
# verify_doc_system.py 里同类缺项只记 warn、退出码仍是 0，等于模板被删掉也全绿；
# 而「分支模型」正是历史上最容易退回"填个名字就交差"的一格（pipeline.md §九 长期只有 TODO）。
if [ -f "$WF" ] && grep -q 'env-promotion' "$WF" 2>/dev/null \
   && grep -q '提升线路' "$WF" 2>/dev/null; then
  ok "WORKFLOW.md 注册表含 env-promotion 环境提升线路"
else
  fail "WORKFLOW.md 注册表缺 env-promotion 行（分支拓扑与多环境提升会退回口头约定）"
fi

rm -rf "$VC_TMP_AGENTS_DIR"

# 9. CI 工作流可解析：run: 块里的 heredoc 顶格写会让 YAML 当成顶层键，
#    这种错误 commit 阶段完全无感，推上去才发现"jobs 数为 0"。
echo ""
echo "== CI 工作流 =="
if [ -f "$REPO_ROOT/.github/workflows/verify.yml" ]; then
  if python3 -c 'import yaml' 2>/dev/null; then
    if python3 - "$REPO_ROOT/.github/workflows/verify.yml" <<'PY'
import sys, yaml
d = yaml.safe_load(open(sys.argv[1], encoding="utf-8"))
assert isinstance(d, dict) and d.get("jobs"), "缺少 jobs"
for name, job in d["jobs"].items():
    assert job.get("steps"), f"{name} 缺少 steps"
print(f"  ✓ 工作流可解析（jobs: {', '.join(d['jobs'])}）")
PY
    then :; else
      fail "工作流 YAML 解析失败（检查 run: 块内 heredoc 缩进）"
    fi
  else
    warn "未安装 pyyaml，跳过工作流解析检查（pip install pyyaml）"
  fi

  # CI 里不得再手工复制验证逻辑。1.9.0 时 CI 抄了一份「版本号抢占」的副本，
  # 两边很快漂移，且那份从未真正跑过（1.9.0 一直未提交），第一次进 CI 就炸。
  # 修法是抽成 scripts/test-version-claim.sh 共用——这条断言防止再抄回来。
  # 判定时先剔除 test-version-claim.sh 本身，否则连"调用共用脚本"也会被误判成副本。
  if sed 's/test-version-claim\.sh//g' "$REPO_ROOT/.github/workflows/verify.yml" \
     | grep -q 'version-claim\.sh'; then
    fail "CI 里又出现了 version-claim.sh 的手工副本——验证逻辑只应存在于 scripts/test-version-claim.sh"
  else
    ok "CI 未复制版本号抢占的验证逻辑（共用 scripts/test-version-claim.sh）"
  fi
  if grep -q 'test-version-claim\.sh' "$REPO_ROOT/.github/workflows/verify.yml"; then
    ok "CI 调用共用的版本号抢占测试脚本"
  else
    fail "CI 未调用 scripts/test-version-claim.sh"
  fi
  if [ -x "$REPO_ROOT/scripts/test-install.sh" ] \
     && grep -q 'test-install\.sh' "$REPO_ROOT/.github/workflows/verify.yml"; then
    ok "CI 调用安装脚本回归测试"
  else
    fail "CI 未调用 scripts/test-install.sh（install 参数防护会失去门禁）"
  fi
  # 远端安装脚本（curl | bash）是**首装场景唯一入口**，但它的失败模式与 install.sh
  # 正交：无 .git、中文文件名解压、网络挂起、管道 stdin 被吃。少跑一次等于首装裸奔。
  #
  # 注意 grep 的匹配串要与 test-install.sh 区分开：`test-install\.sh` 会匹配到
  # `test-install-remote.sh` 里，但反过来不会——所以这两条断言不会互相顶绿。
  # 这正是要分开写的原因：只写一条 `test-install` 时，remote 那个即使没进 CI 也绿。
  if [ -x "$REPO_ROOT/scripts/test-install-remote.sh" ] \
     && grep -q 'test-install-remote\.sh' "$REPO_ROOT/.github/workflows/verify.yml"; then
    ok "CI 调用远端安装脚本回归测试"
  else
    fail "CI 未调用 scripts/test-install-remote.sh（curl | bash 首装链路失去门禁）"
  fi
  if [ -x "$REPO_ROOT/scripts/test-portable.sh" ] \
     && grep -q 'test-portable\.sh' "$REPO_ROOT/.github/workflows/verify.yml"; then
    ok "CI 调用单文件导出回归测试"
  else
    fail "CI 未调用 scripts/test-portable.sh（导出结构的守信检查会失去门禁）"
  fi
  # 流程门禁的回归必须在 CI 里跑：hook 只在本地 git 上生效，而 CI 是唯一
  # 「换一台机器、换一个 git 版本」的地方——本地绿、别处装不上，只有 CI 发现得了。
  # 必须匹配 `run:` 行，不能只 grep 文件名——注释里提到它也算命中，
  # 这样"CI 里其实没跑"会被判成绿（实测过：把 run 改成 echo skip 仍通过）。
  if [ -x "$REPO_ROOT/scripts/test-hooks.sh" ] \
     && grep -Eq '^[[:space:]]*run:.*test-hooks\.sh' "$REPO_ROOT/.github/workflows/verify.yml"; then
    ok "CI 调用流程门禁回归测试"
  else
    fail "CI 未调用 scripts/test-hooks.sh（门禁装不上/拦不住时会无人察觉）"
  fi

  # §4e 的回归也必须在 CI 里跑，理由同上但更尖锐：§4e 判断依赖完整 git 历史，
  # 而 CI 的 checkout 是**浅克隆**——不在这里跑，就永远不会在「浅克隆 + 陌生 git」
  # 这个真实组合下验证过"跳过"分支是否真的成立。
  if [ -x "$REPO_ROOT/scripts/test-tag-lineage.sh" ] \
     && grep -Eq '^[[:space:]]*run:.*test-tag-lineage\.sh' "$REPO_ROOT/.github/workflows/verify.yml"; then
    ok "CI 调用 tag 祖先关系回归测试"
  else
    fail "CI 未调用 scripts/test-tag-lineage.sh（§4e 失效时表现为全绿，无人察觉）"
  fi

  # 打包脚本的回归同理，但失信的后果更隐蔽：本地一切正常，只是**别人装不上**。
  # 这类缺陷没有任何本地信号，只有真去装一次才会暴露，所以回归必须进 CI。
  if [ -x "$REPO_ROOT/scripts/test-pack-skill.sh" ] \
     && grep -Eq '^[[:space:]]*run:.*test-pack-skill\.sh' "$REPO_ROOT/.github/workflows/verify.yml"; then
    ok "CI 调用打包脚本回归测试"
  else
    fail "CI 未调用 scripts/test-pack-skill.sh（打包坏掉时本地全绿，只有用户装不上）"
  fi

  # 宿主落点三处一致：install.sh 的 dest_root() / 矩阵文档 / 测试断言。
  # 不一致等于自造双真源，而装错目录是**静默失效**——无报错、看起来一切正常。
  # 这里只做「矩阵里出现的每个宿主，install.sh 都知道」与「codex 不得指回 .codex」
  # 两项低成本核对；完整落点正确性由 test-install.sh 的 exists/absent 断言负责。
  matrix="$REPO_ROOT/docs/跨工具适配矩阵.md"
  if [ -f "$matrix" ]; then
    host_missing=""
    for h in $(sed -n 's/.*`--host \([a-z]*\)`.*/\1/p' "$matrix" | sort -u); do
      case "$h" in
        workbuddy|claude|codex|cursor|gemini|copilot|windsurf|trae|agents|all) ;;
        *) host_missing="$host_missing $h" ;;
      esac
    done
    if [ -z "$host_missing" ]; then
      ok "矩阵提到的 --host 值 install.sh 均支持"
    else
      fail "矩阵提到 install.sh 不认识的宿主:$host_missing"
    fi
    # 反向：codex 必须落 .agents/skills（Codex 官方只扫描该路径）
    if grep -q 'codex)     printf .%s/.agents/skills' "$REPO_ROOT/scripts/install.sh"; then
      ok "codex 落点指向 .agents/skills（Codex 官方发现路径）"
    else
      fail "codex 落点不是 .agents/skills——Codex 不读 .codex/skills，装进去会静默失效"
    fi
    # 矩阵必须自报验证状态，不许只有"支持"没有"验到什么程度"
    if grep -q '验证状态' "$matrix"; then
      ok "矩阵标注了验证状态（区分已实测/仅文档查证）"
    else
      fail "矩阵未标注验证状态（会把仅查证的结论说成已验证）"
    fi
  else
    warn "未找到 docs/跨工具适配矩阵.md（跨工具落点失去文档侧核对）"
  fi

  # ---- release-meta.yml：发版元数据（CHANGELOG 校验 + 自动建 Release）----
  # 它与 verify.yml 是两份工作流，必须各自可解析。heredoc 顶格的坑对两者同样成立。
  if [ -f "$REPO_ROOT/.github/workflows/release-meta.yml" ]; then
    if python3 - "$REPO_ROOT/.github/workflows/release-meta.yml" <<'PY'
import sys, yaml
d = yaml.safe_load(open(sys.argv[1], encoding="utf-8"))
assert isinstance(d, dict) and d.get("jobs"), "缺少 jobs"
for name, job in d["jobs"].items():
    assert job.get("steps"), f"{name} 缺少 steps"
print(f"  ✓ release-meta.yml 可解析（jobs: {', '.join(d['jobs'])}）")
PY
    then :; else
      fail "release-meta.yml 解析失败（检查 run: 块内 heredoc 缩进）"
    fi

    # CHANGELOG 校验必须被 CI 真的调用——写好了脚本却没人跑，
    # 等于把门禁挂在墙上当装饰。
    if grep -q 'verify-changelog\.py' "$REPO_ROOT/.github/workflows/release-meta.yml"; then
      ok "CI 调用 CHANGELOG 结构校验"
    else
      fail "CI 未调用 scripts/verify-changelog.py（CHANGELOG 校验形同虚设）"
    fi
    if grep -q 'test-changelog\.sh' "$REPO_ROOT/.github/workflows/release-meta.yml"; then
      ok "CI 调用 CHANGELOG 校验器自测"
    else
      fail "CI 未跑 scripts/test-changelog.sh（无法证明校验器不是恒真）"
    fi

    # Release 的创建方是 CI，但它不能拿到可写权限去改代码。
    # 这条是「最小权限」的反向断言：contents:write 只能出现在这份 workflow 里。
    if grep -q 'contents: write' "$REPO_ROOT/.github/workflows/release-meta.yml"; then
      ok "release-meta.yml 具备建 Release 的写权限"
    else
      fail "release-meta.yml 缺 contents:write，建 Release 会 403"
    fi
    if grep -q 'contents: write' "$REPO_ROOT/.github/workflows/verify.yml" 2>/dev/null; then
      fail "verify.yml 不该有写权限——它是纯读门禁，给了等于让校验 job 能改仓库"
    else
      ok "verify.yml 保持只读（最小权限）"
    fi
  else
    fail "未找到 .github/workflows/release-meta.yml（CHANGELOG 校验与自动 Release 都失去门禁）"
  fi
else
  warn "未找到 .github/workflows/verify.yml"
fi

echo ""
echo "== 门禁没有弄坏仓库视图 =="
# 开头记的基线在这里结账。抓的是「跑之前好好的、跑完坏了」——这种情况 §4d
# 单独看只会说"现在是浅克隆"，看不出是谁干的，于是人被引去怀疑 clone 方式。
AFTER_SHALLOW="$(_snap_shallow)"
AFTER_COUNT="$(_snap_count)"
if [ "$BASE_SHALLOW" = "false" ] && [ "$AFTER_SHALLOW" != "false" ]; then
  fail "门禁跑完把仓库变成了浅克隆（${BASE_COUNT} 个提交 → ${AFTER_COUNT} 个）。有脚本对来源仓库执行了带 --depth 的 fetch，查 skills/*/scripts/*.sh"
elif [ "$BASE_SHALLOW" = "false" ] && [ "$AFTER_COUNT" -lt "$BASE_COUNT" ]; then
  fail "门禁跑完历史变短了（${BASE_COUNT} → ${AFTER_COUNT} 个提交）——有脚本改写了 ref"
elif [ "$BASE_SHALLOW" = "false" ]; then
  ok "门禁前后一致：非浅克隆，${AFTER_COUNT} 个提交"
else
  ok "基线本就是浅克隆（CI 常态），不作前后比对"
fi

echo ""
echo "================================"
# --strict：警告也算失败。默认不这样——本地开发时警告多半是「还没填完的占位」，
# 一有警告就 exit 1 会逼人养成「加 || true」的坏习惯。但 CI 必须用 --strict，
# 否则警告只增不减，最终没人再看（本仓库实测：只 warn 的检查项确实被忽略过）。
if [ "$STRICT" = "1" ] && [ "$WARN" -gt 0 ]; then
  echo "失败(--strict)：$FAIL 错误，$WARN 警告（警告在严格模式下算失败）"
  exit 1
fi
if [ $FAIL -eq 0 ]; then
  echo "通过：0 错误，$WARN 警告"
  exit 0
else
  echo "失败：$FAIL 错误，$WARN 警告"
  exit 1
fi
