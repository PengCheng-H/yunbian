#!/usr/bin/env bash
# 本仓库 skill 包自检：结构、frontmatter、版本一致性、模板内部链接、脚本语法。
# 用法：./scripts/verify.sh
set -euo pipefail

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

for d in "$SKILLS_DIR"/*/; do
  [ -d "$d" ] || continue
  name="$(basename "$d")"
  echo ""
  echo "== $name =="

  # 1. 必需文件
  for f in SKILL.md VERSION CHANGELOG.md; do
    [ -f "$d/$f" ] && ok "存在 $f" || fail "缺少 $f"
  done
  [ -d "$d/references" ] && [ -n "$(ls -A "$d/references" 2>/dev/null)" ] \
    && ok "references/ 非空" || fail "references/ 为空或不存在"

  # 2. frontmatter
  if [ -f "$d/SKILL.md" ]; then
    fm_name="$(awk '/^---$/{n++;next} n==1 && /^name:/{sub(/^name:[ ]*/,"");print;exit}' "$d/SKILL.md")"
    fm_ver="$(awk '/^---$/{n++;next} n==1 && /^version:/{sub(/^version:[ ]*/,"");print;exit}' "$d/SKILL.md")"
    fm_desc="$(awk '/^---$/{n++;next} n==1 && /^description:/{print;exit}' "$d/SKILL.md")"

    [ -n "$fm_name" ] || fail "frontmatter 缺少 name"
    if [ -n "$fm_name" ] && [ "$fm_name" != "$name" ]; then
      fail "frontmatter name($fm_name) 与目录名($name) 不一致"
    fi
    [ -n "$fm_desc" ] && ok "frontmatter 有 description" || fail "frontmatter 缺少 description"
    [ -n "$fm_ver" ] || warn "frontmatter 缺少 version（建议与 VERSION 一致）"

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
    done
  fi
done

# 5. 模板内部链接（.tpl 之间）
echo ""
echo "== 模板内部链接 =="
python3 - "$SKILLS_DIR" <<'PY'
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
LINK_RC=$?
[ $LINK_RC -ne 0 ] && FAIL=$((FAIL+1))

# 6. 版本自检脚本的行为契约（无元数据要静默、落后要报 10 并给命令）
echo ""
echo "== 版本自检脚本 =="
SC_TMP="$(mktemp -d)"
cp -R "$SKILLS_DIR/eng-doc-system/." "$SC_TMP/" 2>/dev/null || true
rm -f "$SC_TMP/.install.json"
set +e
sc_out="$(bash "$SC_TMP/scripts/skill_selfcheck.sh" --quiet 2>&1)"; sc_rc=$?
set -e
if [ "$sc_rc" -eq 0 ] && [ -z "$sc_out" ]; then
  ok "缺 .install.json 时静默退出 0"
else
  fail "缺 .install.json 时未静默（rc=${sc_rc}）"
fi
printf '{"skill":"eng-doc-system","version":"0.0.1","commit":"0000000000000000000000000000000000000000","repo":"%s","installed_at":"x"}\n' "$REPO_ROOT" > "$SC_TMP/.install.json"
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
printf '{"skill":"eng-doc-system","version":"0.0.1","repo":"/nonexistent/xyz","installed_at":"x"}\n' > "$SC_TMP/.install.json"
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
printf '{"skill":"eng-doc-system","version":"9.9.9","repo":"%s","installed_at":"x"}\n' "$REPO_ROOT" > "$SC_TMP/.install.json"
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
INIT="$SKILLS_DIR/eng-doc-system/scripts/init_doc_system.py"
VERIFY="$SKILLS_DIR/eng-doc-system/scripts/verify_doc_system.py"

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

# 裁剪要彻底：--ui no 的产物里，工序表/Mermaid/门禁都不该再把 assets 与视觉方案写成"产物"。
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
rm -rf "$UI_TMP"

# 8. 版本号抢占：注册表 + version-claim.sh 的行为契约
#    这是多会话/多 Agent 并行时不抢同一个 tag 的唯一机制，最怕的是"看起来能用但仲裁失效"：
#    并发下两人都占到同一个号，问题会一直到打 tag 才暴露。
echo ""
echo "== 版本号抢占 =="
VC_TMP="$(mktemp -d)"
KIT_SCRIPTS="$SKILLS_DIR/eng-doc-system/assets/doc-kit/_root/scripts"
VC_SRC="$KIT_SCRIPTS/version-claim.sh.tpl"

# 生成骨架时必须带出注册表与抢占脚本（少了任何一个，机制都不成立）
mkdir -p "$VC_TMP/have"
python3 "$INIT" "$VC_TMP/have" --name 演示 >/dev/null 2>&1
[ -f "$VC_TMP/have/docs/versions/registry.md" ] && ok "生成骨架带出版本注册表" \
  || fail "生成骨架缺 docs/versions/registry.md（并行时会抢号）"
[ -f "$VC_TMP/have/scripts/version-claim.sh" ] && ok "生成骨架带出抢占脚本" \
  || fail "生成骨架缺 scripts/version-claim.sh"

# 脚本语法（bash 3.2 兼容；仓库里反复踩过全角括号吞变量名的坑）
if bash -n "$VC_SRC" 2>/dev/null; then ok "抢占脚本语法通过"; else fail "抢占脚本语法错误"; fi
if grep -qE '\$[a-zA-Z_][a-zA-Z0-9_]*[（(]' "$VC_SRC"; then
  fail "抢占脚本有变量名后紧跟全角括号（bash 3.2 会吞掉变量名）"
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
cp "$SKILLS_DIR/eng-doc-system/assets/doc-kit/versions/registry.md.tpl" "$CC/a/docs/versions/registry.md"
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
# 子 shell 里必须 set +e：外层是 set -e，失败的那一路会被直接终止，
# 连 "rc=$?" 这行都写不进去，断言只能拿到空值（实测踩过）
( set +e; cd "$CC/a" && ./scripts/version-claim.sh claim v1.0.0 --topic "A 的任务" >"$CC/a.log" 2>&1; echo "rc=$?" >>"$CC/a.log" ) &
( set +e; cd "$CC/b" && ./scripts/version-claim.sh claim v1.0.0 --topic "B 的任务" >"$CC/b.log" 2>&1; echo "rc=$?" >>"$CC/b.log" ) &
wait
a_rc="$(sed -n 's/^rc=//p' "$CC/a.log" 2>/dev/null | tail -1)"
b_rc="$(sed -n 's/^rc=//p' "$CC/b.log" 2>/dev/null | tail -1)"
if { [ "$a_rc" = "0" ] && [ "$b_rc" = "1" ]; } || { [ "$a_rc" = "1" ] && [ "$b_rc" = "0" ]; }; then
  ok "并发抢同一号：恰好一个成功、一个被拒（CAS 生效）"
else
  fail "并发抢同一号的结果不对（A rc=${a_rc:-?} / B rc=${b_rc:-?}，应一成一败）"
fi
# 光"恰好一成一败"还不够：两边各读各的旧快照，也可能凑出一成一败（后到者强推覆盖），
# 但那不是仲裁、是静默覆盖——先占的人以为占了号，实际登记被抹成别人的。
# 所以必须只认**失败方日志里的终态拒绝**，且成功方必须是那个留在注册表里的人。
if [ "$a_rc" = "0" ]; then win_topic="A 的任务"; lose_log="$CC/b.log"; else win_topic="B 的任务"; lose_log="$CC/a.log"; fi
if grep -q '已被占用' "$lose_log" 2>/dev/null && ! grep -q '抢占成功' "$lose_log" 2>/dev/null; then
  ok "失败一方收到的是终态拒绝（已被占用），不是重试后静默成功"
else
  fail "失败一方没有收到终态拒绝信号：可能是各读旧快照后静默覆盖（先占者的登记被抹掉了）"
fi

# 注册表里该号只能出现一次——两人都占到同一号是最坏情况
REG_AT_HEAD="$(git -C "$CC/a" show "$(git -C "$CC/a" ls-remote origin refs/heads/main | awk '{print $1}'):docs/versions/registry.md" 2>/dev/null)"
dup="$(printf '%s\n' "$REG_AT_HEAD" | grep -cE '^\| v1\.0\.0 \|' || true)"
[ "$dup" = "1" ] && ok "并发后注册表里该号只有一行" \
  || fail "并发后注册表里该号出现 ${dup:-0} 行（应为 1）"

# 最关键的一条：注册表里这一行必须就是"报成功的那一方"登记的。
# 少了它，强推覆盖与真仲裁无法区分（两者都是"一成一败 + 只剩一行"）。
# 必须精确比对主题字段，不能用子串匹配——"B 的任务"是"B 的任务-被覆盖"的子串。
reg_topic="$(printf '%s\n' "$REG_AT_HEAD" | awk -F'|' '$2 ~ /v1\.0\.0/ { gsub(/^[ \t]+|[ \t]+$/, "", $5); print $5; exit }')"
if [ "$reg_topic" = "$win_topic" ]; then
  ok "注册表里留下的是成功一方的登记（没有把先占者抹成别人）"
else
  fail "注册表里 v1.0.0 的主题是「${reg_topic}」，成功方是「${win_topic}」——说明发生了覆盖"
fi

# --if-free：号被占时自动顺延，而不是失败
git -C "$CC/b" pull -q --ff-only origin main 2>/dev/null || true
set +e
( set +e; cd "$CC/b" && ./scripts/version-claim.sh claim v1.0.0 --if-free --topic "B 顺延" >"$CC/if.log" 2>&1 ); if_rc=$?
set -e
if [ "$if_rc" -eq 0 ] && grep -qE '改用 v1\.0\.[1-9]' "$CC/if.log"; then
  ok "--if-free 遇到占用会自动顺延"
else
  fail "--if-free 未正确顺延（rc=${if_rc}）"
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
  fail "land 记的提交是 ${reg_sha:-?}，tag 指向 ${tag_sha:-?}——顺序错了会记到改动之前的提交"
fi
# 顺序反了必须能被识别：对已 land 的号用 --at 指向别的提交，必须报"不一致"。
# 注意判定条件要收紧到只看"不一致"——把"状态已 land 被拒"也算通过是错的：
# 那样 land 完全不支持 --at 时，会因为"先被状态拦下"而误判成"识别成功"。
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
  fail "land 未识别登记提交与 tag 不一致（--at 可能被入口丢掉，或警告没触发）"
fi

# 规则必须落到"对方仓库的 AGENTS.md"上——那才是 agent 的第一入口。
# 只写在 docs/versions/registry.md 里不够：agent 未必会去读那份，但一定会读 AGENTS.md。
# 这几条容易在改模板时被顺手删掉，且删了没有任何报错，所以钉成断言。
AG="$VC_TMP/have/AGENTS.md"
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
GE="$VC_TMP/have/docs/README.md"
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
CL="$VC_TMP/have/CLAUDE.md"
if [ -f "$CL" ] && grep -q 'AGENTS.md' "$CL" 2>/dev/null; then
  ok "CLAUDE.md 入口指针存在且指向 AGENTS.md"
else
  fail "缺 CLAUDE.md 指针（Claude Code 不读 AGENTS.md，规则会完全失效）"
fi

# 周期审查机制：这是唯一能发现累积型腐化的一层（单版本门禁看不出
# "同类 bug 反复/测试全绿但断言不住/依赖老化/性能漂移"）。
# 断言重点不是"文件存在"，而是那几处**缺了会静默失效**的结构：
# 没有锚点表 → 累积量算不出 → 判据永远不触发，且不报任何错。
AL="$VC_TMP/have/docs/audit/01-审查台账.md"
AB="$VC_TMP/have/docs/audit/00-审查基线.md"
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
WF="$VC_TMP/have/docs/WORKFLOW.md"
if [ -f "$WF" ] && grep -q 'S10-R' "$WF" 2>/dev/null \
   && grep -q '强制信号' "$WF" 2>/dev/null; then
  ok "WORKFLOW.md 含 S10-R 分支与强制信号判据"
else
  fail "WORKFLOW.md 缺 S10-R 周期审查分支（人或 agent 都不会想到要审）"
fi

rm -rf "$VC_TMP"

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
else
  warn "未找到 .github/workflows/verify.yml"
fi

echo ""
echo "================================"
if [ $FAIL -eq 0 ]; then
  echo "通过：0 错误，$WARN 警告"
  exit 0
else
  echo "失败：$FAIL 错误，$WARN 警告"
  exit 1
fi
