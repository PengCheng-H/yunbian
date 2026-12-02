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

echo ""
echo "================================"
if [ $FAIL -eq 0 ]; then
  echo "通过：0 错误，$WARN 警告"
  exit 0
else
  echo "失败：$FAIL 错误，$WARN 警告"
  exit 1
fi
