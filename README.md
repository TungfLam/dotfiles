# Dotfiles Hyprland

Thiết kế đã chốt cho laptop thử nghiệm chạy Arch Linux. Viết cấu hình trên Manjaro, đồng bộ qua Git và áp dụng trên Arch. Dùng Lua cho Hyprland, tách cấu hình màn hình và phần cứng từng máy khỏi phần dùng chung. Bản đầu đã có cấu hình và script triển khai. Chưa kiểm thử trong phiên Hyprland thật.

## Desktop Hybrid

| Thành phần | Lựa chọn |
|---|---|
| Phiên đăng nhập | SDDM, Hyprland, XWayland, chuyển cửa sổ bằng Hyprland |
| Thanh trạng thái | Waybar hiển thị workspace dạng chấm, thông báo, khay hệ thống, kết nối, âm lượng, pin, đồng hồ và trạng thái quay |
| Giao diện tương tác | Quickshell (QML) cho Control Center, lịch sử Cliphist, Overview và giao diện chụp/quay |
| Menu | Rofi mở ứng dụng và menu nguồn |
| Thông báo | SwayNC quản lý thông báo và lịch sử, SwayOSD hiển thị âm lượng và độ sáng |
| Khóa và nghỉ | Hyprlock, Hypridle |
| Hình nền | Waypaper + Awww |
| Font | Inter cho giao diện, JetBrainsMono Nerd Font cho terminal, Noto Color Emoji |

Nhấn cụm trạng thái bên phải Waybar để mở Control Center. Đặt Wi-Fi, Bluetooth, âm lượng, chọn thiết bị âm thanh, độ sáng, pin, chế độ nguồn, Dark Style, Night Light, Không làm phiền, hình nền, chụp màn hình và menu nguồn ở đây.

Mặc định dùng màu động và Dark Style. Khi đổi hình nền, Matugen cập nhật mọi thành phần có template. Dự kiến tích hợp Hyprland, Waybar, Quickshell, Rofi, SwayNC, SwayOSD, Hyprlock, Alacritty và Zathura. Dùng Minimal Pastel khi chọn màu cố định hoặc khi tạo màu động thất bại. Cho phép đổi sáng/tối và bật tắt Hyprsunset độc lập.

## Phím tắt

| Phím | Hành động |
|---|---|
| Super + 1 / 2 / 4 | Alacritty / Firefox / VS Code |
| Super + E | Thunar |
| Super (nhấn rồi thả) | Tổng quan, chọn cửa sổ để khôi phục, Esc để thoát |
| Super + W / Q | Đóng / ẩn cửa sổ |
| Super + Tab | Chọn hoặc nhập số workspace đích cho cửa sổ |
| Ctrl + Super + ← / → | Sang workspace liền kề, tạo nếu thiếu. Từ số 1 sang trái tạo số mới sau số lớn nhất |
| Super + [ / ] | Xếp ô / cửa sổ nổi trên workspace hiện tại |
| Super + Space | Chuyển bộ gõ qua fcitx5-remote |
| Super + KP_Multiply | Xác nhận tắt máy trên bàn phím số |
| Super + D | Rofi mở ứng dụng |
| Super + V | Lịch sử clipboard |
| Super + A | Control Center |
| Super + N | Trung tâm thông báo |
| Super + L | Khóa màn hình |
| Super + Esc | Menu nguồn |
| Super + Shift + S | Chọn vùng để chụp hoặc quay, dừng nếu đang quay |
| Ctrl + Shift + Esc | Mission Center |
| Super + Ctrl + số | Chuyển workspace |
| Super + Ctrl + Shift + số | Đưa cửa sổ sang workspace |
| Super + cuộn chuột | Workspace trước hoặc sau |

Phím mở ứng dụng đưa cửa sổ đang chạy lên trước, chỉ mở mới khi chưa chạy. Chạy Yazi bằng lệnh `yazi` trong terminal.

## Chụp và quay

Quickshell hiển thị vùng chọn, kích thước và các nút Chụp, Quay, Hủy trên cùng giao diện. Ẩn lớp giao diện trước khi ghi hình. Dùng Slurp làm phương án chọn vùng dự phòng.

- Grim lưu ảnh vào `~/Pictures/Screenshots/` và sao chép vào clipboard bằng wl-clipboard.
- wf-recorder lưu video vào `~/Videos/Recordings/`. Waybar hiển thị REC và thời lượng, nhấn vào để dừng.
- Gửi thông báo hoàn thành qua SwayNC.

## Ứng dụng và dịch vụ

| Nhu cầu | Lựa chọn |
|---|---|
| Tệp và tài liệu | Thunar, Yazi, Loupe, MPV, Zathura + zathura-pdf-mupdf, File Roller |
| Làm việc | Firefox, VS Code, Alacritty, Zsh, Mission Center |
| Âm thanh | pipewire, pipewire-pulse, pipewire-alsa, wireplumber, điều khiển bằng wpctl |
| Kết nối | NetworkManager, BlueZ, bluez-utils, Blueman |
| Laptop | brightnessctl, power-profiles-daemon, UPower, Hyprsunset |
| Xác thực | hyprpolkitagent |
| Tích hợp desktop | xdg-desktop-portal, xdg-desktop-portal-hyprland, xdg-desktop-portal-gtk, xorg-xwayland |
| Tiếng Việt | fcitx5, fcitx5-unikey, fcitx5-configtool, fcitx5-gtk, fcitx5-qt |
| Ổ đĩa và tự động mount | udisks2, gvfs, thunar-volman |
| Tiện ích | wl-clipboard, cliphist, xdg-user-dirs, xdg-utils, libnotify, jq |

Người dùng tự cài Neovim khi cần. Dùng Adwaita cho GTK, tích hợp GTK3 cho Qt và giữ mặc định cho icon, con trỏ. Tạm bỏ keyring và các tiện ích tùy chọn khác.

## Chạy lần đầu trên Arch

Dùng tài khoản thường với thư mục cấu hình mặc định `~/.config`. Giữ thư mục dự án ở vị trí cố định vì các liên kết dùng đường dẫn tuyệt đối. Chạy trong thư mục dự án.

```bash
./install.sh                 # Xem trước, không ghi file
./install.sh --packages      # Cập nhật Arch và cài gói bằng pacman
./tests/check.sh
./install.sh --apply         # Liên kết cấu hình và tạo màu ban đầu
```

Cài riêng Waypaper và VS Code Microsoft nếu chưa có. Với máy đã có yay, xem lại PKGBUILD khi chạy `yay -S --needed waypaper visual-studio-code-bin`. Script không tự chạy AUR helper. Kiểm tra lệnh `waypaper` và `code` trước khi dùng.

Nếu chưa có dịch vụ mạng, Bluetooth hay quản lý điện năng khác, bật các dịch vụ tương ứng bằng `sudo systemctl enable --now NetworkManager bluetooth power-profiles-daemon`. Nếu chưa dùng trình đăng nhập khác, bật SDDM cho lần khởi động kế tiếp bằng `sudo systemctl enable sddm`. Các lệnh này không chạy tự động để tránh thay đổi dịch vụ hiện có. Chọn phiên Hyprland khi đăng nhập. Alacritty chạy Zsh riêng, không thay login shell.

Cấu hình đang dùng được chuyển vào `~/.local/state/hybrid/backup-…` theo đúng đường dẫn tương đối. Muốn khôi phục một file, gỡ liên kết vừa tạo rồi chuyển bản sao về chỗ cũ. Waypaper và Fcitx5 chỉ nhận file mẫu lần đầu nếu chưa có cấu hình. Nếu đã có, đối chiếu `config/waypaper/config.ini` và `config/fcitx5/profile` để thêm hook đổi màu và Unikey. Đặt ảnh trong `~/Pictures/Wallpapers`, chọn ảnh ở Control Center. Bật tự gắn ổ trong Thunar → Preferences → Advanced → Volume Management nếu cần.

## Cập nhật và kiểm tra

Từ bản clone Git có upstream chạy `./update.sh`. Script chỉ pull fast-forward, kiểm tra, liên kết file mới, tạo lại màu và yêu cầu nạp lại Hyprland và SwayNC trong phiên đang chạy. Git thay đổi file liên kết ngay khi pull. Kiểm tra trước khi push từ máy chính bằng `./tests/check.sh`. Khi đổi danh sách gói, chạy lại `./install.sh --packages`. Khi đổi autostart hoặc dịch vụ nền, đăng xuất rồi đăng nhập lại.

- Super + Return mở terminal mới, Super + W đóng cửa sổ, Alt + Tab quay lại cửa sổ trước. Kiểm tra lỗi bằng `hyprctl configerrors`.
- Super + A mở bảng nút nhanh. Chọn mạng Wi-Fi và thiết bị Bluetooth đã ghép đôi ngay trong bảng. Dùng nmtui khi cần nhập mật khẩu và Blueman để ghép mới. Chọn thiết bị âm thanh và chế độ pin trực tiếp trong bảng.
- Super + Shift + S mở giao diện chọn vùng. Kiểm tra chụp, quay và dừng quay trên từng màn hình. Khi cần dùng Slurp trực tiếp chạy `~/.local/bin/desk shot` hoặc `~/.local/bin/desk record`.
- Matugen hiện cấp màu cho Waybar, Rofi, Alacritty, SwayNC, Clipboard và Control Center. Các thành phần khác còn dùng màu cố định hoặc mặc định. Hypridle mặc định khóa sau 5 phút. Kiểm tra Super + L và mở khóa trước khi thử suspend.
- `config/hypr/hosts/default.lua` chọn chế độ màn hình ưu tiên, scale 1. Chưa ép 144 Hz hay chọn GPU riêng.

## Kiểm tra bản nâng cấp

Sau khi nhận mã mới, chạy `./tests/check.sh && ./install.sh --apply` rồi đăng xuất và vào lại Hyprland để Qt và SwayNC nhận thiết lập mới. File GTK3 settings.ini cũ được sao lưu khi cài. Script chủ đề đặt cả font, giao diện GTK và ưu tiên sáng/tối qua GSettings của tài khoản. Một số ứng dụng có theme riêng cần mở lại hoặc tự chọn chế độ theo hệ thống.

- Super + A mở bảng nhanh. Nhấn biểu tượng loa để tắt tiếng. Mở Wi-Fi hoặc Bluetooth để xem danh sách, dùng nút nguồn trong trang đó để bật/tắt radio.
- Waybar hiển thị nhiệt độ khi có cảm biến coretemp, k10temp hoặc zenpower. Cuộn trên loa để điều chỉnh, nhấn phải để tắt tiếng.
- Nếu phím âm lượng không phản hồi, chạy `wpctl get-volume @DEFAULT_AUDIO_SINK@`, `~/.local/bin/desk volume up` rồi đọc lại âm lượng. Nếu có thay đổi, kiểm tra `hyprctl binds | grep XF86Audio` và thử phím kèm Fn. Nếu không có thiết bị mặc định, kiểm tra `wpctl status` và `systemctl --user status pipewire wireplumber pipewire-pulse`.

## Cập nhật workspace và đồng hồ

Chạy `./install.sh --packages` để thêm Pavucontrol, Btop, Cava, Nyancat, Python, pyte và pipx. Sau đó chạy `./install.sh --extras` với yay hoặc paru để cài tty-clock từ AUR và terminal-rain-lightning bằng pipx. Nếu chưa có đường dẫn lệnh pipx trong shell, dùng `~/.local/bin/terminal-rain`. Chạy `./tests/check.sh && ./install.sh --apply`, kiểm tra `hyprctl configerrors`, rồi đăng xuất và đăng nhập lại để bật trình theo dõi cửa sổ.

Workspace mới mặc định xếp ô. Chế độ nổi cho phép di chuyển tự do bằng Super + kéo chuột trái. Kéo viền hoặc góc để đổi kích thước ở cả hai chế độ. Cửa sổ toàn màn hình được bỏ qua khi đổi chế độ. Trạng thái lưu theo phiên, không tạo thanh tiêu đề kiểu GNOME. Overview dùng ảnh xem trước nếu compositor hỗ trợ, tên ứng dụng và tiêu đề nếu không có ảnh. Super + Space không ghi đè phím riêng đã cấu hình bên trong Fcitx5.

Hyprlock luôn hiện ô nhập mật khẩu. Lệnh `~/.local/bin/desk clock` đọc một khung hình của `tty-clock -sc -C 5` trong terminal ảo mỗi giây. Nếu thiếu pyte hoặc tty-clock, đồng hồ hiển thị HH:MM:SS.

## Minimal Pastel

Với máy đã cài bản trước, sau khi đồng bộ hãy chạy `sudo pacman -Syu --needed python-pillow`, sau đó `./tests/check.sh && ./install.sh --apply`. Đóng các popup cũ và mở lại. Waybar nhận SIGUSR2 để nạp lại cấu hình. Không cần xóa lịch sử Cliphist.

- **Super + V** mở Clipboard. Ctrl + 1/2/3 lọc tất cả, chữ (kể cả liên kết) hoặc ảnh. Tìm kiếm theo bản xem trước. Dùng ↑/↓ và Enter hoặc nhấn chuột để sao chép. Shift + Delete hoặc nút thùng rác xóa ngay mục tương ứng khỏi lịch sử. Esc đóng bảng. Ảnh thu nhỏ được tạo trong bộ nhớ cho các dòng hiển thị, ảnh trên 32 megapixel dùng biểu tượng thay thế.
- **Super + A** hoặc nút máy bay giấy mở bảng điều khiển. Nhấn icon Wi-Fi/Bluetooth để bật tắt, phần chữ để mở danh sách. Mũi tên cạnh âm lượng mở danh sách đầu ra và Pavucontrol. Nhấn CPU, RAM hoặc nhiệt độ để mở Mission Center. Dấu — chỉ dữ liệu chưa có.
- **Waybar** dùng chấm hồng cho workspace hiện tại và chấm rỗng cho workspace trống. Đồng hồ ở phải. Super + D và Super + Esc vẫn dùng Rofi.
- **Kiểm tra trên Arch** ở 1366×768 và 1920×1080. Thử đổi sáng/tối, màu cố định/động, kiểm tra độ tương phản, tiêu đề dài, thumbnail, chọn rồi dán dữ liệu nhiều dòng, hủy bằng Esc và nhấn nhanh lặp lại phím mở bảng. Kiểm tra `~/.local/bin/desk state` nếu thanh trượt không cập nhật.

Ảnh dựng bằng Qt với dữ liệu mẫu trên màn hình 1366×768 — [Điều khiển nhanh](previews/Control.png) · [Clipboard](previews/Clipboard.png).
