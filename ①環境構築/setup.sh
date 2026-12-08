#!/bin/bash
# ============================================================
#  研修環境 一括セットアップ（Mac 用：Python と VS Code）
#   ターミナルで  bash setup.sh  として実行する
#   インストール済みのツールは自動でスキップする
#   ※ macOS 標準の bash 3.2 でも動くように書いている
# ============================================================

# ---------- 設定(資材の名前や場所が変わったらここを直す) ----------
TOOLS_DIR="$(cd "$(dirname "$0")" && pwd)"            # このファイルがあるフォルダ(①環境構築)
PYTHON_PKG_NAME='python-3.12.10-macos11.pkg'          # Python 公式の macOS 用インストーラー(Intel / Apple シリコン共通)
PYTHON_PKG_URL='https://www.python.org/ftp/python/3.12.10/python-3.12.10-macos11.pkg'
VSCODE_ZIP_NAME='VSCode-darwin-universal.zip'         # VS Code 公式の Mac 用(Intel / Apple シリコン共通)
VSCODE_ZIP_URL='https://update.code.visualstudio.com/latest/darwin-universal/stable'
VSCODE_APP='/Applications/Visual Studio Code.app'
WORK_DIR="$HOME/fellowsapp"                           # 講義で生成したアプリを置く作業フォルダ
DB_NAME='myappdb.sqlite3'

# ---------- ログ(デスクトップの setup_log.txt に画面の内容を記録する) ----------
DESKTOP="$HOME/Desktop"
[ -d "$DESKTOP" ] || DESKTOP="$HOME"
LOG_FILE="$DESKTOP/setup_log.txt"
exec > >(tee -a "$LOG_FILE") 2>&1

C_CYAN=$'\033[36m'; C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'; C_RED=$'\033[31m'; C_OFF=$'\033[0m'
step() { echo ""; echo "${C_CYAN}==== $1 ====${C_OFF}"; }
info() { echo "  $1"; }
warn() { echo "${C_YELLOW}  [注意] $1${C_OFF}"; }
fail() { echo "${C_RED}  [失敗] $1${C_OFF}"; }

RES_NAMES=(); RES_VALS=()
result() { RES_NAMES+=("$1"); RES_VALS+=("$2"); }

# ---------- 前提の確認 ----------
if [ "$(uname -s)" != "Darwin" ]; then
    echo "このスクリプトは Mac 用です。Windows では Windows 版の setup.bat を使ってください。"
    exit 1
fi

echo "${C_GREEN}研修環境のセットアップを開始します。完了までターミナルを閉じないでください。${C_OFF}"
info "資材フォルダ: $TOOLS_DIR"
info "ログ: $LOG_FILE"
info "対象ユーザー: $(id -un)"
echo ""
echo "インストールには管理者の権限が必要です。"
echo "「Password:」と表示されたら、Mac にログインするときのパスワードを入力して return キーを押してください。"
echo "(入力しても画面には何も表示されませんが、入力されています)"
if ! sudo -v; then
    fail "管理者の権限を取得できませんでした。管理者のアカウントでログインしてから、もう一度実行してください。"
    exit 1
fi
# 処理中に sudo の有効期限が切れないようにする(スクリプト終了時に止める)
( while true; do sudo -n true 2>/dev/null; sleep 50; kill -0 "$$" 2>/dev/null || exit; done ) &
KEEP_SUDO_PID=$!
trap 'kill "$KEEP_SUDO_PID" 2>/dev/null' EXIT

# ---------- ダウンロード先 ----------
MATERIAL_DIR="$TOOLS_DIR/資材"
DOWNLOAD_DIR="$MATERIAL_DIR"
if ! { mkdir -p "$MATERIAL_DIR" 2>/dev/null && touch "$MATERIAL_DIR/.write_test" 2>/dev/null; }; then
    DOWNLOAD_DIR="${TMPDIR:-/tmp}/setup_downloads"    # 書き込めない場所のときは一時フォルダに保存する
fi
rm -f "$MATERIAL_DIR/.write_test" 2>/dev/null
mkdir -p "$DOWNLOAD_DIR"

# 資材が無ければダウンロードし、保存先のパスを返す
get_download() {  # $1=ファイル名 $2=URL
    local dest="$DOWNLOAD_DIR/$1"
    if [ -s "$dest" ]; then echo "$dest"; return 0; fi
    if [ -s "$TOOLS_DIR/$1" ]; then echo "$TOOLS_DIR/$1"; return 0; fi
    info "ダウンロード中: $1(ファイルが大きいと数分〜十数分かかります)" >&2
    if curl -L -f --retry 3 -o "$dest.part" "$2" >&2; then
        mv -f "$dest.part" "$dest"; echo "$dest"; return 0
    fi
    rm -f "$dest.part"
    echo "ダウンロードに失敗しました: $2" >&2
    return 1
}

# 3.12 以上の python3 を探す(macOS 標準の /usr/bin/python3 は 3.9 のため対象外)
find_python() {
    local p
    for p in /Library/Frameworks/Python.framework/Versions/3.*/bin/python3 /usr/local/bin/python3 /opt/homebrew/bin/python3; do
        [ -x "$p" ] || continue
        if "$p" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 12) else 1)' 2>/dev/null; then
            echo "$p"; return 0
        fi
    done
    return 1
}

# ---------- 1. Python ----------
step 'Python'
if PY=$(find_python); then
    info "インストール済みのためスキップ($PY: $("$PY" --version 2>&1))"
    result 'Python' 'スキップ(インストール済み)'
else
    if PKG=$(get_download "$PYTHON_PKG_NAME" "$PYTHON_PKG_URL"); then
        info "実行中: $(basename "$PKG")(数分かかることがあります)"
        if sudo installer -pkg "$PKG" -target / ; then
            if PY=$(find_python); then
                result 'Python' 'インストール完了'
            else
                fail "インストール後に python3 が見つかりません"
                result 'Python' '失敗: インストール後に python3 が見つかりません'
            fi
        else
            fail "Python のインストーラーがエラーで終了しました"
            result 'Python' '失敗: インストーラーがエラーで終了しました'
        fi
    else
        fail "Python のインストーラーをダウンロードできませんでした"
        result 'Python' '失敗: ダウンロードできませんでした'
    fi
fi

# ---------- 2. VS Code ----------
step 'VS Code'
if [ -d "$VSCODE_APP" ]; then
    info "インストール済みのためスキップ($VSCODE_APP)"
    result 'VS Code' 'スキップ(インストール済み)'
elif [ -d "$HOME/Applications/Visual Studio Code.app" ]; then
    VSCODE_APP="$HOME/Applications/Visual Studio Code.app"
    info "インストール済みのためスキップ($VSCODE_APP)"
    result 'VS Code' 'スキップ(インストール済み)'
else
    if ZIP=$(get_download "$VSCODE_ZIP_NAME" "$VSCODE_ZIP_URL"); then
        info "実行中: アプリケーション フォルダへ展開しています"
        # /Applications は管理者なら書き込める。書き込めない場合だけ sudo を使う
        if ditto -x -k "$ZIP" /Applications 2>/dev/null || sudo ditto -x -k "$ZIP" /Applications; then
            if [ -d "$VSCODE_APP" ]; then
                result 'VS Code' 'インストール完了'
            else
                fail "展開後に Visual Studio Code.app が見つかりません"
                result 'VS Code' '失敗: 展開後に Visual Studio Code.app が見つかりません'
            fi
        else
            fail "VS Code を展開できませんでした"
            result 'VS Code' '失敗: 展開できませんでした'
        fi
    else
        fail "VS Code をダウンロードできませんでした"
        result 'VS Code' '失敗: ダウンロードできませんでした'
    fi
fi

# ---------- 3. VS Code の code コマンド・拡張機能(Python・日本語化) ----------
CODE_BIN="$VSCODE_APP/Contents/Resources/app/bin/code"
if [ -x "$CODE_BIN" ]; then
    step 'VS Code 拡張機能(Python・日本語化)'
    # ターミナルで「code .」と入力して VS Code を開けるようにする
    # (VS Code の「Shell Command: Install 'code' command in PATH」と同じ内容)
    if sudo mkdir -p /usr/local/bin && sudo ln -sf "$CODE_BIN" /usr/local/bin/code; then
        info "code コマンドを登録しました(/usr/local/bin/code)"
    else
        warn "code コマンドを登録できませんでした。VS Code で ⌘+Shift+P →「Shell Command: Install 'code' command in PATH」を実行してください"
    fi
    EXT_OK=1
    INSTALLED_EXT=$("$CODE_BIN" --list-extensions 2>/dev/null)
    for ext in ms-python.python MS-CEINTL.vscode-language-pack-ja; do
        if echo "$INSTALLED_EXT" | grep -qix "$ext"; then
            info "$ext はインストール済み"
        else
            info "$ext を追加中"
            "$CODE_BIN" --install-extension "$ext" --force >/dev/null 2>&1 || EXT_OK=0
        fi
    done
    # 表示言語を日本語にする(既に argv.json がある場合は変更しない)
    ARGV="$HOME/.vscode/argv.json"
    if [ ! -f "$ARGV" ]; then
        mkdir -p "$HOME/.vscode"
        printf '{ "locale": "ja" }\n' > "$ARGV"
    elif ! grep -q '"locale"' "$ARGV"; then
        warn '表示言語は VS Code 起動後の「Change Language and Restart」で日本語にしてください'
    fi
    if [ "$EXT_OK" = 1 ]; then
        result 'VS Code 拡張機能' '確認済み'
    else
        fail "拡張機能を追加できませんでした(拡張機能はネット接続が必要です)"
        result 'VS Code 拡張機能' '失敗: 拡張機能を追加できませんでした'
    fi
fi

# ---------- 4. 作業フォルダ(~/fellowsapp)とデータベース(SQLite) ----------
# 講義で生成した Python アプリは ~/fellowsapp に展開する(iCloud Drive の同期対象外の場所)。
# データベースのファイル myappdb.sqlite3 は、完成済みのもの(商品関連テーブル フォルダ内)をここにコピーする(アプリを上書きしても消えない)。
step '作業フォルダ(~/fellowsapp)'
mkdir -p "$WORK_DIR"
if [ -f "$WORK_DIR/$DB_NAME" ]; then
    info "$DB_NAME は既にあります(上書きしません): $WORK_DIR/$DB_NAME"
    result '作業フォルダ(~/fellowsapp)' 'スキップ(DB は既にあり)'
else
    SRC=''
    for s in "$TOOLS_DIR/商品関連テーブル/$DB_NAME" "$TOOLS_DIR/$DB_NAME"; do
        if [ -f "$s" ]; then SRC="$s"; break; fi
    done
    if [ -z "$SRC" ]; then
        fail "$DB_NAME が見つかりません(①環境構築 フォルダの「商品関連テーブル」フォルダごと、ZIP から展開してください)"
        result '作業フォルダ(~/fellowsapp)' "失敗: $DB_NAME が見つかりません"
    elif cp "$SRC" "$WORK_DIR/$DB_NAME"; then
        info "コピーしました: $WORK_DIR/$DB_NAME"
        result '作業フォルダ(~/fellowsapp)' '作成完了(~/fellowsapp に myappdb.sqlite3 を配置)'
    else
        fail "$DB_NAME をコピーできませんでした"
        result '作業フォルダ(~/fellowsapp)' "失敗: $DB_NAME をコピーできませんでした"
    fi
fi
# デスクトップに作業フォルダへのリンクを作る
if [ -d "$HOME/Desktop" ] && [ ! -e "$HOME/Desktop/fellowsapp" ]; then
    ln -s "$WORK_DIR" "$HOME/Desktop/fellowsapp" 2>/dev/null || warn "デスクトップのリンクを作れませんでした"
fi

# ---------- 結果 ----------
step '結果'
i=0
while [ $i -lt ${#RES_NAMES[@]} ]; do
    v="${RES_VALS[$i]}"
    case "$v" in
        失敗*)     color="$C_RED" ;;
        スキップ*) color="$C_YELLOW" ;;
        *)         color="$C_GREEN" ;;
    esac
    printf '  %s%-28s %s%s\n' "$color" "${RES_NAMES[$i]}" "$v" "$C_OFF"
    i=$((i + 1))
done
echo ""
echo "${C_GREEN}設定を反映するため、開いているターミナルや VS Code は一度終了(⌘+Q)してから使ってください。${C_OFF}"
