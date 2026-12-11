#!/usr/bin/env bash
# 文档体系只读扫描：出四组事实（规模 / 体积 / 单文件超限 / 段落长度 / 断链 / 号段）。
#
# 用法：
#   ./doc-scan.sh --docs docs                 # 扫描 docs/，结果打到 stdout
#   ./doc-scan.sh --docs docs --out scan.txt  # 同时写文件
#   ./doc-scan.sh --docs docs --no-git        # 跳过号段与 tag 检查（非 git 目录）
#
# 设计原则：
#   - **只读**：不改任何文件、不动 git 索引、不联网。
#   - **只出事实，不下结论**：命中阈值不等于缺陷，判断由人做。
#   - 阈值常量集中在下面，改口径只改一处（避免阈值散落成多份真源）。
#
# 退出码：0 扫完（有没有问题都是 0）；1 目录不存在；2 参数错误。
set -euo pipefail

# ---- 阈值（经验口径，非行业标准；报告里必须声明）----
MAX_DIR_FILES="${MAX_DIR_FILES:-150}"     # 单目录文件数
MAX_DIR_SIZE_MB="${MAX_DIR_SIZE_MB:-5}"   # 单目录体积
MAX_FILE_KB="${MAX_FILE_KB:-200}"         # 单文件体积
MAX_PARA_CHARS="${MAX_PARA_CHARS:-5000}"  # 单段落字符数

DOCS="docs"
OUT=""
CHECK_GIT=1

usage() { sed -n '2,16p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 2; }

while [ $# -gt 0 ]; do
  case "$1" in
    --docs)   [ $# -ge 2 ] || usage; DOCS="$2"; shift 2 ;;
    --out)    [ $# -ge 2 ] || usage; OUT="$2"; shift 2 ;;
    --no-git) CHECK_GIT=0; shift ;;
    -h|--help) usage ;;
    *) echo "error: 未知参数 $1" >&2; usage ;;
  esac
done

[ -d "$DOCS" ] || { echo "error: 目录不存在: $DOCS" >&2; exit 1; }

# 结果先攒到临时文件，最后一次性输出（便于 --out 同时拿全量）
TMP="$(mktemp -t docscan.XXXXXX)"
# 失败时也把已累积的内容打出来，而不是让 trap 删掉后"什么都不显示"。
# 只显示"没输出"是最难查的失效形态：看不出是脚本没跑、跑挂了、还是真的没问题。
cleanup() {
  rc=$?
  if [ "$rc" -ne 0 ] && [ -s "$TMP" ]; then
    echo "!! 扫描中途失败（rc=${rc}），以下是已累积的部分输出：" >&2
    cat "$TMP" >&2
  fi
  rm -f "$TMP"
}
trap cleanup EXIT

{
  echo "== 扫描概览 =="
  echo "目录:      $DOCS"
  echo "时间:      $(date '+%Y-%m-%d %H:%M:%S')"
  echo "阈值:      单目录 >${MAX_DIR_FILES} 文件 / >${MAX_DIR_SIZE_MB}MB；单文件 >${MAX_FILE_KB}KB；单段落 >${MAX_PARA_CHARS} 字符"
  echo "说明:      阈值是经验口径，命中不等于缺陷。"
  echo ""

  # ---------- 1. 总体规模 ----------
  echo "== 1. 总体规模 =="
  total_md=$(find "$DOCS" -name '*.md' -type f | wc -l | tr -d ' ')
  total_size=$(du -sh "$DOCS" 2>/dev/null | awk '{print $1}')
  echo "md 文件数: $total_md"
  echo "总体积:    $total_size"
  echo ""

  # ---------- 2. 各子目录规模 ----------
  echo "== 2. 各子目录规模（命中阈值才标 ⚠）=="
  printf '%-40s %6s %8s\n' "目录" "md数" "体积"
  for d in "$DOCS"/*/; do
    [ -d "$d" ] || continue
    n=$(find "$d" -type f 2>/dev/null | wc -l | tr -d ' ')
    md=$(find "$d" -name '*.md' -type f 2>/dev/null | wc -l | tr -d ' ')
    sz=$(du -sh "$d" 2>/dev/null | awk '{print $1}')
    sz_mb=$(du -sm "$d" 2>/dev/null | awk '{print $1}')
    flag=""
    if [ "$n" -gt "$MAX_DIR_FILES" ]; then flag="⚠ 文件数超阈值"; fi
    if [ "${sz_mb:-0}" -gt "$MAX_DIR_SIZE_MB" ]; then flag="$flag ⚠ 体积超阈值"; fi
    printf '%-40s %6s %8s  %s\n' "$(basename "$d")" "$md" "$sz" "$flag"
  done
  echo ""

  # ---------- 3. 单文件超限 ----------
  echo "== 3. 单文件超 ${MAX_FILE_KB}KB（人读不动，通常混入流水账）=="
  find "$DOCS" -name '*.md' -type f -size "+${MAX_FILE_KB}k" -exec ls -lh {} \; 2>/dev/null \
    | awk '{print $5, $NF}' | sort -hr || true
  echo "（无输出 = 没有超限文件）"
  echo ""

  # ---------- 4. 巨型段落 ----------
  echo "== 4. 单段落超 ${MAX_PARA_CHARS} 字符（一节写成一行，无法被引用）=="
  # 按空行分段（RS=""），取每段长度；awk 无法跨文件保留最大，逐文件报告 top1
  find "$DOCS" -name '*.md' -type f | while read -r f; do
    awk -v max="$MAX_PARA_CHARS" -v file="$f" '
      BEGIN { RS=""; }
      { n = length($0); if (n > max) printf "%d\t%s\n", n, file }
    ' "$f" 2>/dev/null || true
  done | sort -rn | head -20
  echo "（无输出 = 没有超限段落）"
  echo ""

  # ---------- 5. 空壳目录 ----------
  echo "== 5. 空壳目录（只有 README / 完全为空）=="
  find "$DOCS" -type d | while read -r d; do
    n=$(find "$d" -maxdepth 1 -type f ! -name 'README.md' ! -name '.DS_Store' | wc -l | tr -d ' ')
    if [ "$n" = "0" ]; then
      if [ -f "$d/README.md" ]; then
        echo "  只有 README: $d"
      else
        echo "  完全为空:   $d"
      fi
    fi
  done
  echo "（无输出 = 没有空壳目录）"
  echo ""

  # ---------- 6. 断链（静态 md 相对链接）----------
  # 只做最基础的一层：提取 ./ 或 ../ 开头的 .md 链接并检查目标是否存在。
  # 更复杂的归因（本机绿异地红、三类区分）见 references/broken-links.md，
  # 那需要跨工作区对比，不属于本脚本职责。
  echo "== 6. 静态 md 相对链接断链（仅基础层，归因见 references/broken-links.md）=="
  find "$DOCS" -name '*.md' -type f | while read -r f; do
    dir=$(dirname "$f")
    # 抓取 ](./xxx.md) 与 ](../xxx.md) 形式。
    # 必须 `|| true`：set -e + pipefail 下，grep 无匹配会返回 1，
    # 直接让整个脚本在"第一个没有相对链接的文件"处静默退出——
    # 而输出已重定向到临时文件、临时文件又被 trap 删掉，于是**既无输出也无报错**。
    # 这正是本类脚本最容易踩的静默失效，见 CHANGELOG 的已知教训。
    #
    # 先剔除行内代码（`...`）里的伪链接：文档里举例讲"链接怎么写"时必然出现
    # `[文字](./path.md)` 这类占位符，它不是真链接。不剔除会稳定产生误报，
    # 而误报会让人直接忽略这一节的输出——那比不报更糟。
    body=$(sed -E 's/`[^`]*`//g' "$f" 2>/dev/null || true)
    links=$(printf '%s' "$body" | grep -oE '\]\((\.\.?/[^)#]+\.md)' 2>/dev/null || true)
    [ -n "$links" ] || continue
    printf '%s\n' "$links" | sed -E 's/^\]\(//' | while read -r link; do
      [ -n "$link" ] || continue
      target="$dir/$link"
      if [ ! -e "$target" ]; then
        # 归一化后再判一次（处理 ../ 折叠）
        normalized=$(cd "$dir" 2>/dev/null && cd "$(dirname "$link")" 2>/dev/null && pwd || echo "")
        if [ -z "$normalized" ] || [ ! -e "$normalized/$(basename "$link")" ]; then
          echo "  断链: $f -> $link"
        fi
      fi
    done
  done
  echo "（上面没有「断链:」行 = 无基础层断链；这不代表没有 C 类「未纳管文件」问题）"
  echo ""

  # ---------- 7. 号段与 tag ----------
  if [ "$CHECK_GIT" -eq 1 ] && git rev-parse --git-dir >/dev/null 2>&1; then
    echo "== 7. 号段与 tag =="

    # 浅克隆会让下面的 rev-list / merge-base 全部失真，先断言
    shallow=$(git rev-parse --is-shallow-repository 2>/dev/null || echo unknown)
    echo "浅克隆: $shallow"
    if [ "$shallow" != "false" ]; then
      echo "  ⚠ 本地视图不完整：号段/tag 判断不可信，先跑 git fetch --unshallow"
    fi

    echo ""
    echo "-- 号段前缀分布（前两位相同视为同号段）--"
    git tag -l 2>/dev/null | sed -E 's/[0-9]+.*$//' | sort | uniq -c | sort -rn | head -20

    echo ""
    echo "-- tag 总数 --"
    echo "total: $(git tag -l 2>/dev/null | wc -l | tr -d ' ')"
    echo ""
  else
    echo "== 7. 号段与 tag =="
    echo "（已跳过：--no-git 或当前目录不是 git 仓库）"
    echo ""
  fi
} > "$TMP" 2>&1

if [ -n "$OUT" ]; then
  cp "$TMP" "$OUT"
  echo "已写入: $OUT"
fi
cat "$TMP"

exit 0