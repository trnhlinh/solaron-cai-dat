#!/usr/bin/env bash
# Cài đặt máy để sản xuất video đào tạo SolarOn. Chạy lại bao nhiêu lần cũng được: thứ gì có rồi thì bỏ qua.
#   bash cai-dat.sh            cài đủ + chạy thử
#   bash cai-dat.sh --kiem     chỉ chạy thử (máy đã cài)
#   bash cai-dat.sh --khong-3d bỏ phần video 3D social (Blender, dựng thử 3D): máy chỉ làm video đào tạo 2D
#   bash cai-dat.sh --cong-cu  chỉ cài công cụ dùng chung (ffmpeg, Node, Python, giọng VieNeu, mô hình), KHÔNG cần repo chính:
#                              dùng khi máy mới đang chờ được duyệt vào repo (repo công khai solaron-cai-dat chạy lệnh này)
# Chạy được trên:
#   - Mac chip Apple (M1 trở lên), macOS 14+  → mở Terminal: bash cai-dat.sh
#   - Windows 10/11 64-bit, trong Git Bash      → Claude Code trên Windows chạy lệnh bằng Git Bash
# Cần ~15 GB trống (thêm ~2 GB cho Blender), mạng ổn định. Lần đầu 30–60 phút.
set -euo pipefail

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
AM=$HOME/.ai-master
VIENEU_URL=https://github.com/pnnbao97/VieNeu-TTS.git
VIENEU_COMMIT=2e3532fd65c00fc1862cf8ba89f309899453b4f7
NODE_MAJOR=22
LOG=$REPO/cai-dat.log
CHI_KIEM=0; [ "${1:-}" = "--kiem" ] && CHI_KIEM=1
CONG_CU=0; [ "${1:-}" = "--cong-cu" ] && CONG_CU=1
CO_3D=1; for a in "$@"; do [ "$a" = "--khong-3d" ] && CO_3D=0; done
BLENDER_VER=5.3.0   # khoá đúng bản đang dựng series (đổi bản là đổi hình: chỉ máy chính đổi, sau khi người dùng duyệt)

case "$(uname -s)" in
  Darwin) OS=mac ;;
  MINGW*|MSYS*|CYGWIN*) OS=win ;;
  *) echo "Hệ điều hành chưa hỗ trợ: $(uname -s)"; exit 1 ;;
esac

buoc() { printf '\n\033[36m==> %s\033[0m\n' "$*"; printf '\n==> %s\n' "$*" >> "$LOG"; }
ok()   { printf '    \033[32mok\033[0m  %s\n' "$*"; }
loi()  { printf '\n\033[31mLỖI: %s\033[0m\n' "$*"; echo "LỖI: $*" >> "$LOG"; exit 1; }
# đường dẫn kiểu Windows (C:\...) cho lệnh PowerShell
wpath() { if [ $OS = win ]; then cygpath -w "$1"; else echo "$1"; fi; }
giai_nen_zip() {  # giai_nen_zip <tệp.zip> <thư mục đích>
  if [ $OS = win ]; then
    powershell -NoProfile -Command "Expand-Archive -Force -LiteralPath '$(wpath "$1")' -DestinationPath '$(wpath "$2")'" >> "$LOG" 2>&1
  else
    unzip -q -o "$1" -d "$2"
  fi
}

if [ $OS = win ]; then
  NODE_BIN=$AM/node; VPY=$AM/venv/Scripts/python.exe; EXE=.exe
else
  NODE_BIN=$AM/node/bin; VPY=$AM/venv/bin/python; EXE=
fi
export PATH=$NODE_BIN:$AM/bin:$HOME/.local/bin:$PATH
export PYTHONUTF8=1 PYTHONIOENCODING=utf-8
echo "cai-dat.sh $(date '+%d/%m/%Y %H:%M') ($OS)" >> "$LOG"

# python cho công cụ soát hình, soát âm, tách nền: Mac dùng python3 hệ thống, Windows dùng venv (qua lệnh python3 giả ở ~/.ai-master/bin)
if [ $OS = mac ]; then SPY=/usr/bin/python3; else SPY=$VPY; fi

if [ $CHI_KIEM = 0 ]; then
# ---------------------------------------------------------------------------
buoc "1/10 Kiểm máy"
free_gb=$(( $(df -k "$HOME" | awk 'NR==2{print $4}') / 1048576 ))
[ $free_gb -ge 12 ] || loi "Ổ đĩa còn ${free_gb} GB, cần ít nhất 12 GB."
if [ $OS = mac ]; then
  [ "$(uname -m)" = arm64 ] || loi "Cần Mac chip Apple (arm64). Máy này: $(uname -m)."
  ok "Mac $(sysctl -n machdep.cpu.brand_string), RAM $(( $(sysctl -n hw.memsize) / 1073741824 )) GB, trống ${free_gb} GB"
else
  [ "${PROCESSOR_ARCHITECTURE:-}" = AMD64 ] || [ "${PROCESSOR_ARCHITEW6432:-}" = AMD64 ] || loi "Cần Windows 64-bit (x64)."
  gpu=$(powershell -NoProfile -Command "(Get-CimInstance Win32_VideoController).Name -join ', '" 2>/dev/null | tr -d '\r')
  ram=$(powershell -NoProfile -Command "[math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory/1GB)" 2>/dev/null | tr -d '\r')
  ok "Windows, ${NUMBER_OF_PROCESSORS:-?} luồng CPU, RAM ${ram:-?} GB, card: ${gpu:-?}, trống ${free_gb} GB"
fi

# ---------------------------------------------------------------------------
buoc "2/10 git (và python3 hệ thống trên Mac)"
if [ $OS = mac ]; then
  if ! xcode-select -p >/dev/null 2>&1 || ! /usr/bin/python3 -c 'pass' >/dev/null 2>&1; then
    xcode-select --install >/dev/null 2>&1 || true
    loi "macOS đang mở hộp cài Command Line Tools. Người dùng bấm Cài đặt, chờ xong (5–15 phút) rồi chạy lại: bash cai-dat.sh"
  fi
  ok "$(git --version), $(/usr/bin/python3 --version)"
else
  ok "$(git --version)"
fi

# ---------------------------------------------------------------------------
buoc "3/10 ffmpeg, ffprobe → $AM/bin"
mkdir -p "$AM/bin"
if [ ! -x "$AM/bin/ffmpeg$EXE" ] || [ ! -x "$AM/bin/ffprobe$EXE" ]; then
  tmp=$(mktemp -d)
  if [ $OS = mac ]; then
    for t in ffmpeg ffprobe; do
      curl -fsSL -o "$tmp/$t.zip" "https://ffmpeg.martin-riedl.de/redirect/latest/macos/arm64/release/$t.zip" || loi "không tải được $t"
      unzip -q -o "$tmp/$t.zip" -d "$tmp" && mv "$tmp/$t" "$AM/bin/$t" && chmod +x "$AM/bin/$t"
      xattr -d com.apple.quarantine "$AM/bin/$t" 2>/dev/null || true
    done
  else
    curl -fsSL -o "$tmp/ff.zip" https://www.gyan.dev/ffmpeg/builds/ffmpeg-release-essentials.zip || loi "không tải được ffmpeg"
    giai_nen_zip "$tmp/ff.zip" "$tmp/ff" || loi "không giải nén được ffmpeg"
    cp "$tmp"/ff/*/bin/ffmpeg.exe "$tmp"/ff/*/bin/ffprobe.exe "$AM/bin/"
  fi
  rm -rf "$tmp"
fi
ok "$("$AM/bin/ffmpeg$EXE" -version | head -1 | cut -c1-40)"

# ---------------------------------------------------------------------------
buoc "4/10 uv (quản lý Python) và Node $NODE_MAJOR"
if ! command -v uv >/dev/null; then
  if [ $OS = mac ]; then
    curl -LsSf https://astral.sh/uv/install.sh | env UV_NO_MODIFY_PATH=1 sh >> "$LOG" 2>&1 || loi "không cài được uv"
  else
    powershell -NoProfile -ExecutionPolicy ByPass -Command "\$env:UV_NO_MODIFY_PATH=1; irm https://astral.sh/uv/install.ps1 | iex" >> "$LOG" 2>&1 || loi "không cài được uv"
  fi
fi
ok "$(uv --version)"
if [ ! -x "$NODE_BIN/node$EXE" ] || [[ "$("$NODE_BIN/node$EXE" -v)" != v$NODE_MAJOR.* ]]; then
  if [ $OS = mac ]; then pat='darwin-arm64.tar.gz'; else pat='win-x64.zip'; fi
  f=$(curl -fsSL "https://nodejs.org/dist/latest-v$NODE_MAJOR.x/SHASUMS256.txt" | awk -v p="$pat" '$2 ~ p"$" {print $2}')
  [ -n "$f" ] || loi "không tìm được bản Node $NODE_MAJOR"
  tmp=$(mktemp -d)
  curl -fsSL -o "$tmp/$f" "https://nodejs.org/dist/latest-v$NODE_MAJOR.x/$f" || loi "không tải được Node"
  rm -rf "$AM/node" && mkdir -p "$AM/node"
  if [ $OS = mac ]; then
    tar -xzf "$tmp/$f" -C "$AM/node" --strip-components 1
  else
    giai_nen_zip "$tmp/$f" "$tmp/n" && cp -r "$tmp"/n/node-*/. "$AM/node/"
  fi
  rm -rf "$tmp"
fi
ok "node $(node -v), npm $(npm -v)"

# PATH và mã hóa chữ cho các phiên sau (Mac: ~/.zshrc; Windows/Git Bash: ~/.bashrc)
if [ $OS = mac ]; then RC=$HOME/.zshrc; else RC=$HOME/.bashrc; fi
if ! grep -q 'solaron-cai-dat' "$RC" 2>/dev/null; then
  {
    echo ''
    echo '# solaron-cai-dat: công cụ sản xuất video đào tạo'
    if [ $OS = mac ]; then
      echo 'export PATH="$HOME/.ai-master/node/bin:$HOME/.ai-master/bin:$HOME/.local/bin:$PATH"'
    else
      echo 'export PATH="$HOME/.ai-master/node:$HOME/.ai-master/bin:$HOME/.local/bin:$PATH"'
    fi
    echo 'export PYTHONUTF8=1 PYTHONIOENCODING=utf-8'
  } >> "$RC"
fi
ok "PATH đã ghi vào $RC"

# ---------------------------------------------------------------------------
buoc "5/10 Python cho công cụ âm thanh, soát âm, soát hình"
[ -x "$VPY" ] || uv venv -q --python 3.12 "$AM/venv" >> "$LOG" 2>&1 || loi "không tạo được venv"
uv pip install -q --python "$VPY" numpy faster-whisper pillow fonttools >> "$LOG" 2>&1 || loi "không cài được gói Python cho venv"
ok "venv: $("$VPY" --version), faster-whisper"
if [ $OS = mac ]; then
  /usr/bin/python3 -m pip install -q --user --disable-pip-version-check numpy scipy pillow playwright >> "$LOG" 2>&1 || loi "không cài được gói Python hệ thống"
  ok "python3 hệ thống: numpy, scipy, pillow, playwright"
else
  uv pip install -q --python "$VPY" scipy playwright >> "$LOG" 2>&1 || loi "không cài được scipy/playwright"
  # tài liệu gọi `python3 tools/training/…`: trên Windows trỏ lệnh python3 về venv (đặt trước bí danh Microsoft Store trong PATH)
  printf '#!/usr/bin/env bash\nexec "$HOME/.ai-master/venv/Scripts/python.exe" "$@"\n' > "$AM/bin/python3"
  chmod +x "$AM/bin/python3"
  ok "venv thêm scipy, playwright; lệnh python3 → venv"
fi

# ---------------------------------------------------------------------------
# máy cũ: tools/VieNeu-TTS trong repo; máy mới: ~/.ai-master/VieNeu-TTS (cài được trước khi có repo chính)
if [ -d "$REPO/tools/VieNeu-TTS/.git" ] && [ $CONG_CU = 0 ]; then VN=$REPO/tools/VieNeu-TTS; else VN=$AM/VieNeu-TTS; fi
buoc "6/10 Giọng đọc VieNeu-TTS ($VN)"
if [ ! -d "$VN/.git" ]; then
  git clone -q "$VIENEU_URL" "$VN" || loi "không tải được VieNeu-TTS"
fi
git -C "$VN" -c advice.detachedHead=false checkout -q $VIENEU_COMMIT || loi "không chuyển được VieNeu-TTS về bản đã thử"
(cd "$VN" && uv sync -q >> "$LOG" 2>&1) || loi "không cài được thư viện VieNeu-TTS (xem cai-dat.log)"
ok "VieNeu-TTS @ ${VIENEU_COMMIT:0:7}"

# ---------------------------------------------------------------------------
buoc "7/10 Blender $BLENDER_VER cho video 3D social → $AM/blender"
if [ $CO_3D = 0 ]; then
  ok "bỏ qua (--khong-3d)"
else
  if [ $OS = mac ]; then BBIN=$AM/blender/Blender.app/Contents/MacOS/Blender; else BBIN=$AM/blender/blender.exe; fi
  # Mac đã cài tay đúng bản ở /Applications thì dùng luôn
  if [ $OS = mac ] && [ ! -x "$BBIN" ] && [ -x /Applications/Blender.app/Contents/MacOS/Blender ] && \
     /Applications/Blender.app/Contents/MacOS/Blender --version 2>/dev/null | head -1 | grep -q "Blender $BLENDER_VER"; then
    BBIN=/Applications/Blender.app/Contents/MacOS/Blender
  fi
  if [ ! -x "$BBIN" ] || ! "$BBIN" --version 2>/dev/null | head -1 | grep -q "Blender $BLENDER_VER"; then
    BV=${BLENDER_VER%.*}; tmp=$(mktemp -d); rm -rf "$AM/blender"; mkdir -p "$AM/blender"
    if [ $OS = mac ]; then
      f=blender-$BLENDER_VER-macos-arm64.dmg
      curl -fL --retry 3 -o "$tmp/$f" "https://download.blender.org/release/Blender$BV/$f" >> "$LOG" 2>&1 || loi "không tải được Blender"
      mnt=$(hdiutil attach -nobrowse -readonly "$tmp/$f" | awk -F'\t' '/\/Volumes\//{print $NF}' | tail -1)
      [ -d "$mnt/Blender.app" ] || loi "không mở được tệp cài Blender"
      cp -R "$mnt/Blender.app" "$AM/blender/" && hdiutil detach -quiet "$mnt"
      xattr -dr com.apple.quarantine "$AM/blender/Blender.app" 2>/dev/null || true
      BBIN=$AM/blender/Blender.app/Contents/MacOS/Blender
    else
      f=blender-$BLENDER_VER-windows-x64.zip
      curl -fL --retry 3 -o "$tmp/$f" "https://download.blender.org/release/Blender$BV/$f" >> "$LOG" 2>&1 || loi "không tải được Blender"
      giai_nen_zip "$tmp/$f" "$tmp/b" || loi "không giải nén được Blender"
      cp -r "$tmp"/b/blender-*/. "$AM/blender/"
      BBIN=$AM/blender/blender.exe
    fi
    rm -rf "$tmp"
  fi
  "$BBIN" --version 2>/dev/null | head -1 | grep -q "Blender $BLENDER_VER" || loi "Blender không chạy được ($BBIN)"
  ok "$("$BBIN" --version 2>/dev/null | head -1 | tr -d '\r') ($BBIN)"
fi

# ---------------------------------------------------------------------------
if [ $CONG_CU = 0 ]; then
buoc "8/10 Gói dựng video (npm) và trình duyệt dựng của Remotion"
(cd "$REPO/video" && npm ci --no-audit --no-fund --loglevel=error >> "$LOG" 2>&1) || loi "npm ci lỗi (xem cai-dat.log)"
(cd "$REPO/video" && npx remotion browser ensure >> "$LOG" 2>&1) || loi "không tải được trình duyệt dựng của Remotion"
ok "node_modules + chrome-headless-shell"
fi

# ---------------------------------------------------------------------------
buoc "9/10 Tải mô hình (giọng VieNeu, chấm take Whisper medium) ~2 GB"
tmp=$(mktemp -d)
out=$(wpath "$tmp/thu.wav")
(cd "$VN" && uv run python -c "
from vieneu import Vieneu
t = Vieneu(); t.save(t.infer('Xin chào, đây là bài thử giọng.', voice='Hải Đăng'), r'''$out''')" >> "$LOG" 2>&1) || loi "không chạy được giọng VieNeu (xem cai-dat.log)"
[ -s "$tmp/thu.wav" ] || loi "VieNeu không tạo ra tệp âm thanh"
"$VPY" -c "from faster_whisper import WhisperModel; WhisperModel('medium', device='cpu', compute_type='int8')" >> "$LOG" 2>&1 || loi "không tải được Whisper medium"
rm -rf "$tmp"
ok "mô hình đã có trong ~/.cache/huggingface"
fi

if [ $CONG_CU = 1 ]; then
  printf '\n\033[32mOK — đã cài xong công cụ dùng chung. Chờ được duyệt vào repo chính rồi chạy cai-dat.sh của repo chính.\033[0m\n'
  echo "OK công cụ $(date '+%d/%m/%Y %H:%M')" >> "$LOG"
  exit 0
fi

# ---------------------------------------------------------------------------
buoc "10/10 Chạy thử: dựng 10 giây bài 2.4 và soát hình cả bài 2.4 so với mốc"
cd "$REPO/video"
mkdir -p out/bai24
npx remotion render Bai24 out/bai24/_thu-cai-dat.mp4 --frames=0-299 --scale=0.5 --concurrency=4 --log=error >> "$LOG" 2>&1 || loi "dựng thử Bai24 lỗi (xem cai-dat.log)"
dur=$("$AM/bin/ffprobe$EXE" -v error -show_entries format=duration -of csv=p=0 out/bai24/_thu-cai-dat.mp4 | tr -d '\r')
ok "dựng thử 10 giây: out/bai24/_thu-cai-dat.mp4 (${dur} s)"
cd "$REPO"
"$SPY" tools/training/lint_hinh.py Bai24 --rebundle >> "$LOG" 2>&1 || true
[ -s video/out/bai24/lint_hinh.json ] || loi "soát hình không chạy được (xem cai-dat.log)"
if "$SPY" -c "
import json, sys
a = json.load(open('video/out/bai24/lint_hinh.json', encoding='utf-8'))
b = json.load(open('tools/training/moc/lint_hinh_bai24.json', encoding='utf-8'))
sys.exit(0 if a == b else 1)"; then
  ok "soát hình bài 2.4 khớp mốc"
elif [ $OS = win ] && "$SPY" -c "
import json, sys
a = json.load(open('video/out/bai24/lint_hinh.json', encoding='utf-8'))
sys.exit(0 if not any(m.get('muc') == 'LỖI' for m in a) else 1)"; then
  # Windows dựng chữ có thể lệch vài điểm ảnh so với Mac (mốc lập trên Mac): chấp nhận nếu không có LỖI, ghi lại để máy chính xem
  ok "soát hình bài 2.4: 0 LỖI (cảnh báo khác mốc Mac, xem video/out/bai24/lint_hinh.json)"
  echo "CHÚ Ý: lint Bai24 trên Windows khác mốc Mac ở phần cảnh báo" >> "$LOG"
else
  loi "soát hình bài 2.4 KHÔNG khớp mốc (video/out/bai24/lint_hinh.json vs tools/training/moc/lint_hinh_bai24.json)"
fi

# ---------------------------------------------------------------------------
if [ $CO_3D = 1 ]; then
buoc "Chạy thử 3D: dựng lại 2 khung bản cuối Tập 3 (Cycles) và so với khung đã duyệt"
K=$REPO/video/out/kiem-3d; rm -rf "$K"; mkdir -p "$K"
t0=$SECONDS
(cd "$REPO/video/blender/series" && bash blender.sh -b --factory-startup -P v4w.py -- final "kiem=$(wpath "$K"):720,1170") > "$K/blender.log" 2>&1 || loi "dựng thử 3D lỗi (xem video/out/kiem-3d/blender.log)"
giay=$((SECONDS - t0))
thiet_bi=$(grep -o 'SOLARON_DEVICE [A-Z]*' "$K/blender.log" | head -1 | cut -d' ' -f2)
ok "dựng 2 khung trong ${giay} giây, dựng bằng: ${thiet_bi:-?}"
[ "${thiet_bi:-CPU}" != CPU ] || echo "CHÚ Ý: Blender không thấy GPU, đang dựng bằng CPU (rất chậm). Kiểm driver card đồ hoạ." | tee -a "$LOG"
"$VPY" "$(wpath "$REPO/tools/series/kiem_3d.py")" "$(wpath "$K")" | tee -a "$LOG" || loi "hình 3D máy này lệch so với khung đã duyệt (ảnh ở video/out/kiem-3d, mốc ở tools/series/moc)"
echo "kiem-3d: ${giay}s/2 khung, ${thiet_bi:-?}, $(date '+%d/%m/%Y')" > "$REPO/video/out/kiem-3d/ket-qua.txt"
ok "hình 3D khớp khung đã duyệt. Ghi tốc độ vào thẻ máy (docs/tu-dong/may/<ten>.md)."
fi

if [ $CO_3D = 1 ]; then LOAI='đào tạo 2D và social 3D'; else LOAI='đào tạo 2D'; fi
printf '\n\033[32mOK — máy đã sẵn sàng sản xuất video SolarOn (%s).\033[0m\n' "$LOAI"
echo "OK $(date '+%d/%m/%Y %H:%M')" >> "$LOG"
