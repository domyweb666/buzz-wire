#!/usr/bin/env bash
# 把目前提交的版本發布到公開的 GitHub 倉庫。只放打包要用的檔案，.vibe 的內部紀錄和完整歷史只留在這台電腦。
# 公開的那份在本機分支 public，對應 GitHub 的 main。
# 這個專案故意不設 remote，免得有人順手 git push 把整份歷史推出去。
# 用法：bash tools/ios/publish.sh "這版改了什麼" [標籤，例如 tf-1；有標籤就會送 TestFlight]
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
MSG="${1:?要寫這版改了什麼}"
TAG="${2:-}"
REPO=https://github.com/domyweb666/buzz-wire.git
KEEP=(.github .gitattributes .gitignore export_presets.cfg project.godot features tools)

[ -z "$(git status --porcelain --untracked-files=no)" ] || { echo "還有沒提交的修改，先提交再發布"; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export GIT_INDEX_FILE="$TMP/index"
git ls-tree -r HEAD -- "${KEEP[@]}" | git update-index --index-info
git update-index --add --cacheinfo "100644,$(git rev-parse HEAD:tools/ios/public_README.md),README.md"

# 保險：內部紀錄和金鑰絕對不能在裡面
if git ls-files | grep -iE '^\.vibe/|^\.claude/|\.(p8|p12|mobileprovision|key|env)$'; then
  echo "上面這些檔不能公開，停止"; exit 1
fi

TREE="$(git write-tree)"
PARENT=()
if git rev-parse -q --verify refs/heads/public >/dev/null; then PARENT=(-p refs/heads/public); fi
export GIT_AUTHOR_NAME=domyweb666 GIT_AUTHOR_EMAIL=255560332+domyweb666@users.noreply.github.com
export GIT_COMMITTER_NAME="$GIT_AUTHOR_NAME" GIT_COMMITTER_EMAIL="$GIT_AUTHOR_EMAIL"
git update-ref refs/heads/public "$(git commit-tree "$TREE" ${PARENT[@]+"${PARENT[@]}"} -m "$MSG")"
unset GIT_INDEX_FILE
echo "公開版：$(git ls-tree -r refs/heads/public | wc -l) 個檔"
if [ "${DRY_RUN:-}" = 1 ]; then echo "只做到本機，沒有推"; exit 0; fi
git push "$REPO" refs/heads/public:refs/heads/main
if [ -n "$TAG" ]; then git tag "$TAG" refs/heads/public && git push "$REPO" "refs/tags/$TAG"; fi
