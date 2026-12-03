#!/usr/bin/env bash
# 周薪 → GitHub Pages 一键发布
# 用法：  cd deploy && bash github-pages.sh            # 默认仓库名 zhouxin
#         cd deploy && bash github-pages.sh 我的仓库名
set -euo pipefail

REPO="${1:-zhouxin}"
cd "$(dirname "$0")"

say() { printf '\n\033[1m%s\033[0m\n' "$*"; }

# ── 0. 前置检查 ────────────────────────────────
if ! command -v gh >/dev/null 2>&1; then
  echo "还没装 gh。先跑：  brew install gh"
  echo "装完再执行：       gh auth login   （选 GitHub.com → HTTPS → 浏览器授权）"
  exit 1
fi
if ! gh auth status >/dev/null 2>&1; then
  echo "gh 还没登录。先跑： gh auth login"
  exit 1
fi
if [ ! -f index.html ]; then
  echo "当前目录没有 index.html，请确认在 deploy/ 里执行"
  exit 1
fi

OWNER="$(gh api user --jq .login)"

# ── 1. git 身份（没配过就用 GitHub 账号 + noreply 邮箱） ──
if ! git config user.name >/dev/null 2>&1; then
  git config --global user.name "$OWNER"
  echo "已设置 git user.name = $OWNER"
fi
if ! git config user.email >/dev/null 2>&1; then
  git config --global user.email "$OWNER@users.noreply.github.com"
  echo "已设置 git user.email = $OWNER@users.noreply.github.com"
fi

# ── 2. 提交 ────────────────────────────────────
say "1/4 提交文件"
[ -d .git ] || git init -b main >/dev/null
git add -A
if git diff --cached --quiet; then
  echo "没有新改动，跳过提交"
else
  git commit -m "周薪：工资 + 经期卡片" >/dev/null
  echo "已提交"
fi

# ── 3. 建仓库并推送 ────────────────────────────
say "2/4 推送到 GitHub"
if gh repo view "$OWNER/$REPO" >/dev/null 2>&1; then
  echo "仓库已存在：$OWNER/$REPO"
  git remote get-url origin >/dev/null 2>&1 || git remote add origin "https://github.com/$OWNER/$REPO.git"
  git push -u origin main
else
  gh repo create "$REPO" --public --source=. --remote=origin --push
fi

# ── 4. 打开 Pages ──────────────────────────────
say "3/4 开启 Pages"
if gh api -X POST "repos/$OWNER/$REPO/pages" --input - >/dev/null 2>&1 <<'JSON'
{"source":{"branch":"main","path":"/"}}
JSON
then
  echo "已开启 Pages"
else
  echo "Pages 可能已经开过了（或权限不足），继续"
fi

# ── 5. 等它真的能打开 ──────────────────────────
URL="https://$OWNER.github.io/$REPO/"
say "4/4 等页面生效"
for i in $(seq 1 30); do
  code="$(curl -s -o /dev/null -w '%{http_code}' "$URL" || true)"
  if [ "$code" = "200" ]; then
    echo "✅ 上线了：$URL"
    break
  fi
  printf '  第 %s 次：HTTP %s，等 5 秒…\n' "$i" "$code"
  sleep 5
done

say "完成"
echo "页面地址：$URL"
echo "仓库地址：https://github.com/$OWNER/$REPO"
echo
echo "下一步（她手机上）："
echo "  1. Chrome 打开上面的页面地址"
echo "  2. 右上角三个点 → 安装应用（或「添加到主屏幕」）"
echo "  3. 桌面出现图标，点开即用"
echo
echo "以后改内容：编辑 index.html 后重跑本脚本，或 git add -A && git commit -m 改 && git push"