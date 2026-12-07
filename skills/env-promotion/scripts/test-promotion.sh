#!/usr/bin/env bash
# promotion.sh 端到端自测：临时仓库里验证方向/合并/脏工作区判据。
# 用法：./test-promotion.sh
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$HERE/promotion.sh"
PASS=0
FAIL=0

ok()   { PASS=$((PASS+1)); printf '  ✓ %s\n' "$*"; }
bad()  { FAIL=$((FAIL+1)); printf '  ✗ %s\n' "$*"; }
chk()  { local want="$1" got="$2" what="$3"; if [ "$want" = "$got" ]; then ok "${what}"; else bad "${what}（期望 ${want}，实际 ${got}）"; fi; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=t@e
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=t@e
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null

REPO="$TMP/repo"
mkdir -p "$REPO"
git -C "$REPO" init -q -b main
printf 'a\n' > "$REPO/a.txt"
git -C "$REPO" add a.txt
git -C "$REPO" commit -qm "init"
git -C "$REPO" branch develop
git -C "$REPO" branch release/1.0

RC=0
run() {
  set +e
  ( cd "$REPO" && bash "$SCRIPT" "$@" ) >"$TMP/out.log" 2>&1
  RC=$?
  set -e
}

# 1. 无子命令 → 2
run
chk 2 "$RC" "无子命令退出 2"

# 2. 未知子命令 → 2
run frobnicate x y
chk 2 "$RC" "未知子命令退出 2"

# 3. check 缺 ref → 2
run check main
chk 2 "$RC" "check 缺 to-ref 退出 2"

# 4. check 不存在的 ref → 1
run check main nosuchbranch
chk 1 "$RC" "不存在的 ref 退出 1"

# 5. 同一分支 → 无需提升，通过
run check main main
chk 0 "$RC" "同分支 check 通过"
grep -q '无需提升' "$TMP/out.log" && ok "同分支提示无需提升" || bad "同分支未提示无需提升"

# 6. develop 领先 main 一个提交 → 可快进
git -C "$REPO" checkout -q develop
printf 'b\n' > "$REPO/b.txt"
git -C "$REPO" add b.txt
git -C "$REPO" commit -qm "feat on develop"
run check develop main
chk 0 "$RC" "可快进 check 通过"
grep -q '可快进' "$TMP/out.log" && ok "识别为可快进" || bad "未识别快进"

# 7. 已合并判据：develop 尚未并入 main → 1
run check develop main --expect-merged
chk 1 "$RC" "--expect-merged 未合并时拦截"
grep -q '尚未合并' "$TMP/out.log" && ok "提示尚未合并" || bad "未提示尚未合并"

# 8. 合并后 --expect-merged 通过
git -C "$REPO" checkout -q main
git -C "$REPO" merge -q --ff-only develop
run check develop main --expect-merged
chk 0 "$RC" "--expect-merged 合并后通过"

# 9. 分叉：main 与 release 各有独立提交 → 报分叉
git -C "$REPO" checkout -q release/1.0
printf 'r\n' > "$REPO/r.txt"
git -C "$REPO" add r.txt
git -C "$REPO" commit -qm "hotfix on release"
git -C "$REPO" checkout -q main
printf 'm\n' > "$REPO/m.txt"
git -C "$REPO" add m.txt
git -C "$REPO" commit -qm "change on main"
run check release/1.0 main
chk 0 "$RC" "分叉默认仍通过（仅提示）"
grep -q '已分叉' "$TMP/out.log" && ok "识别分叉" || bad "未识别分叉"

# 10. --strict 下分叉必须拦
run check release/1.0 main --strict
chk 1 "$RC" "--strict 分叉拦截"

# 11. 脏工作区 → 拦截
printf 'dirty\n' > "$REPO/dirty.txt"
run check develop main
chk 1 "$RC" "脏工作区拦截"
grep -q '未提交路径' "$TMP/out.log" && ok "提示未提交路径" || bad "未提示脏工作区"

# 12. --allow-dirty 放行
run check develop main --allow-dirty
chk 0 "$RC" "--allow-dirty 放行"
rm -f "$REPO/dirty.txt"

# 12b. "无需提升"的早退不得吞掉脏工作区判据（曾经真被吞掉）
printf 'dirty2\n' > "$REPO/dirty2.txt"
run check main main
chk 1 "$RC" "同分支但脏工作区仍拦截"
grep -q '前置判据未通过' "$TMP/out.log" && ok "早退时点明判据未过" || bad "早退静默放行"
rm -f "$REPO/dirty2.txt"

# 13. map 无定义文件时不报错并给模板
run map
chk 0 "$RC" "map 无文件时退出 0"
grep -q 'develop  -> release' "$TMP/out.log" && ok "map 给出边模板" || bad "map 未给模板"

# 14. map 读自定义文件
printf 'develop -> main\nmain -> prod\n' > "$TMP/edges.conf"
run map --edges "$TMP/edges.conf"
chk 0 "$RC" "map 读自定义文件退出 0"
grep -q 'main -> prod' "$TMP/out.log" && ok "map 输出自定义边" || bad "map 未输出自定义边"

# 15. record 输出含两个 SHA 与改动清单
run record develop main --reason "测试提升"
chk 0 "$RC" "record 退出 0"
grep -q '提升边' "$TMP/out.log" && ok "record 含提升边" || bad "record 缺提升边"
grep -q 'change on main' "$TMP/out.log" && ok "record 列出改动提交" || bad "record 未列改动"

# 16. record --out 写入文件，且拒绝覆盖
run record develop main --out "$TMP/rec.md"
chk 0 "$RC" "record --out 退出 0"
[ -f "$TMP/rec.md" ] && ok "record 生成文件" || bad "record 未生成文件"
run record develop main --out "$TMP/rec.md"
chk 1 "$RC" "record 拒绝覆盖已有文件"

# 17. 不存在的子命令参数组合不误判
run check --strict
chk 2 "$RC" "check 只有开关无 ref 退出 2"

echo ""
printf '通过 %d，失败 %d\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]