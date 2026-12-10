# Cài máy sản xuất video SolarOn (đào tạo 2D và social 3D)

Repo công khai này chỉ là **cửa vào**. Nó chứa hướng dẫn cài và tệp cài công cụ, không có nội dung nội bộ nào. Nội dung thật nằm ở repo riêng tư `trnhlinh/solaron-dao-tao`. Máy chỉ tải được repo đó sau khi người điều phối duyệt.

## Dành cho người ngồi máy (khoảng 10 phút thao tác, còn lại là chờ)

1. Cài ứng dụng **Claude** (bản desktop) và đăng nhập tài khoản Claude của bạn.
2. Mở tab **Code**, chọn thư mục nhà (Home), dán **tin nhắn người điều phối gửi bạn**, gồm link repo này và link thư mục Drive chung, kèm câu: **"cài đặt theo link này"**.
3. Trả lời một câu hỏi của Claude: tên máy, người phụ trách, gói tài khoản Claude.
4. Làm theo hướng dẫn đăng nhập **Google Drive** (khoảng 3 phút), và bấm cho phép nếu máy hiện hộp hỏi.
5. Chờ Claude báo **"Máy sẵn sàng"**. Thường mất 50–80 phút, tùy mạng, tùy card đồ họa và tùy người điều phối duyệt nhanh hay chậm.

Máy cần: Mac chip Apple (M1 trở lên), hoặc Windows 10/11 có card NVIDIA (cập nhật driver mới). Trống ít nhất 17 GB.

Máy Windows: Claude Code trên Windows cần **Git for Windows**. Nếu Claude báo thiếu, cài từ https://git-scm.com/download/win (bấm Next đến hết), rồi mở lại Claude.

---

## Dành cho Claude: làm đúng theo thứ tự, báo tiến độ ngắn bằng tiếng Việt, lời thường

Quy tắc chung trong suốt quá trình cài:
- **Không bao giờ** tự gõ mật khẩu, mã đăng nhập hay mã một lần của người dùng. Bước đăng nhập để người dùng tự làm; Claude chỉ hướng dẫn từng bước ngắn.
- Khóa bí mật (tệp không có đuôi `.pub`) **không bao giờ** được chép, gửi hay tải lên đâu.
- Lệnh chạy lâu (cài công cụ, chờ duyệt) thì chạy nền và chờ thông báo, không hỏi dồn người dùng.
- Các lệnh dưới đây chạy được trên Mac (Terminal) và Windows (Git Bash, là shell mà Claude Code trên Windows dùng).

### Bước 1. Hỏi một câu (gộp)

- **Tên máy:** ngắn, không dấu, ví dụ `may-sep`, `win-1`.
- **Người phụ trách:** tên người, để gọi khi máy đứng.
- **Gói tài khoản Claude:** Pro, Max hay Team.
- **Link thư mục Drive chung** (`https://drive.google.com/drive/folders/…`), nếu người dùng chưa dán kèm. Người điều phối gửi link này riêng, **không** có trong repo công khai.

### Bước 2. Tải repo này và cài công cụ chạy nền (35–50 phút)

```bash
git clone https://github.com/trnhlinh/solaron-cai-dat.git ~/solaron-cai-dat 2>/dev/null || git -C ~/solaron-cai-dat pull -q
bash ~/solaron-cai-dat/cai-dat.sh --cong-cu
```

- Mac chưa có git: macOS sẽ hỏi cài Command Line Tools. Nhờ người dùng bấm **Cài đặt**, chờ xong rồi chạy lại.
- Lệnh này cài ffmpeg, Node, Python, giọng VieNeu, các mô hình và Blender (cho video 3D social) vào `~/.ai-master`. Máy chỉ làm video đào tạo 2D thì thêm `--khong-3d` (cả ở bước này và bước 7). Gặp `LỖI` thì đọc `~/solaron-cai-dat/cai-dat.log`, sửa nguyên nhân rồi chạy lại; phần đã xong sẽ được bỏ qua.
- **Trong lúc chờ, làm tiếp bước 3 và 4.**

### Bước 3. Tạo khóa riêng của máy

```bash
mkdir -p ~/.ssh
[ -f ~/.ssh/solaron_<ten> ] || ssh-keygen -q -t ed25519 -N "" -C "solaron-<ten>" -f ~/.ssh/solaron_<ten>
grep -q "Host github-solaron" ~/.ssh/config 2>/dev/null || printf '\nHost github-solaron\n  HostName github.com\n  User git\n  IdentityFile ~/.ssh/solaron_<ten>\n  IdentitiesOnly yes\n  StrictHostKeyChecking accept-new\n' >> ~/.ssh/config
cat ~/.ssh/solaron_<ten>.pub
```

### Bước 4. Hướng dẫn người dùng mở Google Drive (họ tự làm)

Hướng dẫn ngắn, từng bước một:
1. Tải và cài **Google Drive cho máy tính**: https://www.google.com/drive/download/. Đăng nhập Gmail.
2. Mở link thư mục Drive chung (người dùng đã đưa ở bước 1) trên trình duyệt.
3. Bấm vào tên thư mục `SolarOn – Video đào tạo` ở đầu trang → **Sắp xếp** → **Thêm lối tắt** → chọn **Drive của tôi** → **Thêm**.
4. Chờ 1–2 phút cho thư mục đồng bộ về máy.

Tìm thư mục trên máy, gọi là `<DRIVE>`:
- **Mac:** `ls -d ~/Library/CloudStorage/GoogleDrive-*/*/"SolarOn – Video đào tạo"`
- **Windows (Git Bash):** `ls -d /[d-z]/*/"SolarOn – Video đào tạo"` (thường là `/g/My Drive/…` hoặc `/g/Drive của tôi/…`).

Không thấy thì nhờ người dùng kiểm lại bước 3. Người dùng không cài được Drive thì sang **phương án dự phòng** ở cuối bước 5.

### Bước 5. Nộp phiếu xin vào

Tạo tệp `<DRIVE>/may-moi/<ten>.md`, điền đủ, rồi báo người dùng: **"Đã nộp phiếu, đang chờ người điều phối duyệt."**

```
# Phiếu xin vào: <ten>
Trạng thái: chờ duyệt
Người phụ trách: <tên>
Hệ điều hành: <macOS … / Windows …>
Chip / CPU: <…>
Card đồ họa: <…>
RAM: <… GB>
Tài khoản Claude: <Pro / Max / Team>
Ngày nộp: <ngày giờ, lấy bằng lệnh date>
Khóa công khai:
<một dòng của tệp ~/.ssh/solaron_<ten>.pub>
```

**Phương án dự phòng (không có Drive):** in nguyên phiếu ra, nhờ người dùng gửi cho người điều phối qua tin nhắn.

### Bước 6. Chờ duyệt (chạy nền)

```bash
for i in $(seq 1 720); do git ls-remote git@github-solaron:trnhlinh/solaron-dao-tao.git >/dev/null 2>&1 && echo DUOC_DUYET && break; sleep 120; done
```

- Ra `DUOC_DUYET` là sang bước 7.
- Chờ quá 24 giờ thì báo người dùng liên hệ người điều phối.

### Bước 7. Tải repo chính và cài nốt (15–25 phút)

Chờ bước 2 ra **OK** trước, rồi:

```bash
D=~/SolarOn; [ -e "$D" ] && [ ! -d "$D/.git" ] && D=~/SolarOn-daotao
[ -d "$D/.git" ] || git clone git@github-solaron:trnhlinh/solaron-dao-tao.git "$D"
cd "$D" && git config user.name "solaron-<ten>" && git config user.email "<ten>@may.solaron"
printf 'ten=<ten>\nchinh=0\ndrive=<DRIVE>\n' > may-nay.conf
bash cai-dat.sh
```

- Cuối lệnh có bước **dựng thử 3D** (3–10 phút): dựng 2 khung của Tập 3 rồi so với khung đã duyệt, in loại GPU và số giây. Ra `CPU` nghĩa là Blender không thấy card: nhờ người dùng cập nhật driver NVIDIA rồi chạy lại. Lệnh dài thì chạy nền và chờ thông báo.

Ra OK thì:
1. Đọc `CLAUDE.md` của repo chính.
2. Tạo thẻ máy `docs/tu-dong/may/<ten>.md` theo mẫu trong `docs/chay-tu-dong.md`, rồi chạy `git add docs/tu-dong/may && git commit -m "đăng ký máy <ten>" && git push`.
3. Sửa dòng `Trạng thái:` trong phiếu ở Drive thành `đã cài <ngày giờ>`.

### Bước 8. Báo người dùng và hướng dẫn sử dụng

Nói **"Máy sẵn sàng."**, rồi làm theo mục "Báo người dùng" trong `CAI-DAT.md` của repo chính:

- **Giới thiệu máy cho người dùng**, dựa trên `docs/HUONG-DAN-SU-DUNG.md`. Viết thành một tin nhắn ngắn, khoảng 15 dòng, lời thường:
  1. máy làm được gì (mục 1, nói gọn trong 2–3 câu);
  2. năm câu lệnh hằng ngày (mục 3), nhấn mạnh "bật chạy tự động" là cách hiệu quả nhất;
  2b. video social 3D: chỉ cần nói ý tưởng, ví dụ "làm video social: vì sao biến tần kêu ù ù?". Claude đồng hành từ kịch bản tới video, ảnh bìa, caption. Gõ tắt: `/solaron-3d-social` (video social 3D), `/solaron-2d-dao-tao` (video đào tạo 2D). Video tự làm thì tự duyệt, file nằm trên máy, không tự tải lên Drive;
  3. ba việc giữ máy chạy: cắm điện, không ngủ, Claude luôn mở; kèm chỗ tắt chế độ ngủ của đúng hệ điều hành máy này;
  4. xem bài ở thư mục Drive chung; góp ý gửi người điều phối;
  5. hướng dẫn đầy đủ nằm ở `SolarOn/docs/HUONG-DAN-SU-DUNG.md`. Mở tệp đó cho người dùng xem nếu có công cụ mở tệp.
- Hỏi người dùng có muốn **bật chạy tự động ngay** không. Chỉ bật khi người điều phối đã giao bài cho máy này (dòng của máy trong `docs/tu-dong/dieu-khien.md`) hoặc người dùng nói rõ. Không thì để người điều phối giao bài trước.
