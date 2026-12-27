# Dotfiles Hyprland

Thiết kế đã chốt cho laptop thử nghiệm chạy Arch Linux. Viết cấu hình trên Manjaro, đồng bộ qua Git và áp dụng trên Arch. Dùng Lua cho Hyprland, tách cấu hình màn hình và phần cứng từng máy khỏi phần dùng chung. Bản V11 có ảnh dựng thử bằng Qt. Các thao tác với compositor và phần cứng cần kiểm tra trên máy Arch.

## Nâng cấp V12

Từ V11, chạy `./update.sh` sau khi mã đã được đẩy lên Git. Không cần gói mới.

- **Floating**. Thả Alt khi dùng Alt + Tab để đưa cửa sổ đã chọn lên trên cùng. Super + ← ghim vào nửa trái, sau đó Super + ↑ thu vào góc trên trái. Các hướng khác tương tự. Từ góc, đi vào trong để đổi góc, đi ra mép để mở rộng thành nửa màn hình.
- Nếu góc đích đã có cửa sổ, hai cửa sổ đổi chỗ. Nếu góc nằm trong một cửa sổ nửa màn hình, cửa sổ cũ thu về góc còn lại. Khi chiếm cả nửa màn hình, cửa sổ cùng kích thước chuyển sang nửa đối diện nếu trống hoặc nhận vị trí cũ của cửa sổ nguồn. Các ô nhỏ hơn bên dưới vẫn giữ nguyên.
- **Tiling và Floating**. Nhấn nhanh Super + F để phóng to và giữ Waybar. Nhấn lại để về bố cục cũ. Trong Tiling, Alt + Tab chuyển trạng thái phóng to sang cửa sổ chia ô mới chọn. Giữ Super + F đủ một giây để vào hoặc thoát toàn màn hình, khôi phục trạng thái trước đó. Esc hủy khi đang giữ. Các cửa sổ đã ẩn bằng Super + Q vẫn được giữ riêng.

## Nâng cấp V11

Trên Arch, chạy `git pull --ff-only && ./install.sh --packages && ./install.sh --apply`. Đăng xuất và đăng nhập lại một lần để Thunar khởi động với cấu hình GTK mới. Hoàn thành các thao tác sao chép tệp trước khi đăng xuất.

Thunar dùng [adw-gtk3](https://github.com/lassekongo83/adw-gtk3) và [Papirus](https://github.com/PapirusDevelopmentTeam/papirus-icon-theme) theo Dark Style. Theme và icon áp dụng chung cho ứng dụng GTK trong phiên, riêng cửa sổ Thunar có độ đục 92% qua Hyprland. Các thiết lập GTK không thay đổi ngôn ngữ hay bộ gõ.

## Nâng cấp V9

Từ V8, chạy `./update.sh` trong bản clone trên Arch sau khi mã mới đã lên Git. Nếu dùng bản nén, giải nén vào thư mục cố định và chạy `./tests/check.sh && ./install.sh --apply`. Nếu dùng theme Hybrid, chạy thêm `./install.sh --sddm` một lần để cập nhật giao diện đăng nhập.

Waybar dùng bốn ô trắng ngà pha màu hình nền. Wi-Fi và Bluetooth hiển thị tối đa 7 ký tự đầu cùng hai dấu chấm nếu tên dài hơn. Khi chưa kết nối thiết bị, Bluetooth chỉ hiện biểu tượng. Theo chiều rộng logic nhỏ nhất, dưới 1680 px còn 5 ký tự, dưới 1520 còn 3 và dưới 1400 chỉ hiện icon. Rê chuột để xem tên đầy đủ. Các chỉ số phần cứng giữ chỗ kể cả khi GPU ngủ.

Alacritty chuyển màu qua 16 bước trong 800 ms khi đổi ảnh nền cùng chế độ sáng hoặc tối. Khi đổi giữa hai chế độ, terminal áp dụng cặp màu chữ và nền mới cùng lúc để giữ độ tương phản. SwayNC và SwayOSD dùng hiệu ứng CSS khi ứng dụng nạp lại bảng màu. Rofi nhận bảng màu ở lần mở sau.

[Xem Alt + Tab](previews/Switcher.png) · [Kéo cửa sổ](previews/DragPreview.png) · [Menu nguồn](previews/PowerMenu.png) · [Quick Settings](previews/Control.png) · [HybridMist](previews/Cursors.png)

### Cửa sổ và chuột

- Alt + Tab hiển thị ngay khi danh sách cửa sổ sẵn sàng, tối đa năm thẻ một lần. Tab, Shift + Tab và phím mũi tên đổi lựa chọn. Thả Alt, Enter hoặc nhấn vào thẻ để xác nhận. Esc hủy. Cửa sổ ẩn có dấu mắt gạch chéo và chỉ hiện lại khi được chọn.
- Con trỏ giữ nguyên vị trí khi đổi focus. Nếu trỏ ở A và Alt + Tab sang B, bạn có thể di chuột trong A mà vẫn gõ ở B. Bấm A để lấy lại focus hoặc rê sang cửa sổ khác.
- Super + mũi tên đổi chỗ với ô chung cạnh gần nhất. Cửa sổ nổi ghim theo nửa hoặc góc màn hình, trừ vùng dành cho Waybar.
- Giữ Super và kéo chuột trái ít nhất 8 px. Thả giữa một cửa sổ để đổi chỗ hoặc trong 1/4 sát cạnh để chia đôi theo hướng mũi tên. Esc hoặc thả ở khoảng trống để hủy. Chỉ khi thả mới thay đổi bố cục. Với lưới có nhiều cách chia hoặc ô quá nhỏ, biểu tượng hai mũi tên báo trước thao tác đổi chỗ. Kích thước thực có thể khác khi ứng dụng giới hạn kích thước tối thiểu.
- `./install.sh --apply` dựng HybridMist từ các hình vector trong `lib/cursors.py`. Theme có cả Hyprcursor và Xcursor, năm kích thước từ 24 đến 64 px. Cấu hình mặc định dùng 24 px. Các ứng dụng tự vẽ chuột có thể dùng hình riêng.

### Giữ máy thức và menu nguồn

Trong Super + A, biểu tượng chuông trên cùng bật hoặc tắt Do Not Disturb. Bấm ô Caffeine cạnh Power Mode để giữ máy thức tới khi bấm lại hoặc thoát phiên. Cốc sáng màu vàng khi bật. Super + L và khóa trước khi suspend vẫn hoạt động. Nút nguồn mở cùng menu với Super + Esc. Lock và Suspend chạy ngay. Log out, Restart và Power off yêu cầu xác nhận cùng lựa chọn trong bốn giây. Có thể dùng ←, →, Enter và Esc. Super + phím nhân bên bàn phím số chọn sẵn Power off.

### Chụp màn hình

Super + Shift + S lưu tạm ảnh từng màn hình trong thư mục riêng dưới `$XDG_RUNTIME_DIR`. Chọn bằng các nút trên [thanh công cụ](previews/Capture.png) hoặc bàn phím.

| Phím | Thao tác |
|---|---|
| 1 | Kéo chọn vùng, mặc định khi mở |
| 2 | Rê và nhấn để chọn khung cửa sổ, giữ phần bị che trên ảnh |
| 3 | Chọn toàn bộ màn hình, nhấn trên màn hình khác để chuyển |
| Enter | Lưu PNG từ ảnh đã đóng băng và sao chép vào clipboard |
| R | Đóng giao diện rồi quay trực tiếp trong khung đã chọn |
| Esc hoặc × bên cạnh nút quay | Hủy |

Kéo cạnh hoặc góc để sửa kích thước, kéo bên trong để di chuyển. Nhấn lại Super + Shift + S khi đang quay để dừng. Tệp tạm được xóa khi kết thúc. Sau khi ứng dụng bị ngắt bất thường, lần chụp sau dọn thư mục tạm cũ hơn một giờ.

Nếu giao diện chưa sẵn sàng sau 1,2 giây kể từ lúc lấy ảnh, Slurp cho phép kéo vùng thay thế và vẫn dùng ảnh đã đóng băng. Khi Grim không lấy được ảnh ban đầu, Slurp chuyển sang chụp trực tiếp. Esc hủy. Chạy `~/.local/bin/desk capture-status` để xem trạng thái IPC và bước gần nhất. Nếu thời gian không đổi khi nhấn phím, kiểm tra `hyprctl configerrors` và thử `~/.local/bin/desk capture` để phân biệt lỗi phím tắt với lỗi mở bảng.


### Đăng nhập và khóa màn hình

Chạy hai lệnh sau bằng tài khoản desktop sau khi áp dụng dotfiles. Lệnh cài gọi sudo và giữ nguyên phiên hiện tại. Nhấn Esc hoặc đóng cửa sổ xem thử để thoát.

```bash
./install.sh --sddm
sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/hybrid
```

SDDM và Hyprlock dùng chung bản ảnh Lock Screen đã làm mờ và phủ màu tối. Nút ••• ở góc dưới bên phải màn hình đăng nhập mở menu tài khoản, phiên và nguồn. Nhấn Tab rồi Enter để mở, Esc để quay lại ô mật khẩu. Avatar lấy từ ảnh tài khoản mà từng dịch vụ đọc được, nếu thiếu sẽ dùng chữ cái đầu tên đăng nhập.

Ảnh này **hiện trước khi đăng nhập**, nên hãy chọn ảnh phù hợp với mọi người dùng máy. Một tài khoản quản lý bản sao JPEG và màu trong `/var/lib/hybrid-sddm`. Mỗi lần chọn Lock Screen hoặc Both, script thay hai tệp này mà không cần sudo. Các tệp QML hệ thống chỉ được cập nhật khi chạy lại lệnh cài theme.

Nếu xem thử gặp lỗi, chạy `./install.sh --remove-sddm` trước khi đăng xuất. Lệnh này gỡ cấu hình chọn theme, phục hồi tệp cũ nếu đã sao lưu và dừng đồng bộ. Nếu cần, vào TTY bằng Ctrl + Alt + F3 và chạy lệnh trong thư mục dotfiles. Không restart SDDM khi đang làm việc.

[Đăng nhập](previews/Sddm.png) · [Khóa màn hình](previews/LockPreview.png) · [Chọn vùng](previews/Capture.png)

### Điều khiển và thông báo

- Super + A → Dark Style để chuyển giữa nền tối và sáng dịu. Nút Colors chọn trộn màu pastel với ảnh hoặc dùng màu cố định.
- Thông báo và bảng Super + N nằm dưới đồng hồ. Bấm thông báo chụp hoặc quay để chọn tệp trong trình quản lý tệp, dùng Thunar mở thư mục nếu hệ thống không hỗ trợ chọn tệp. Với thông báo khác, ứng dụng gửi quyết định hành động mặc định và liên kết.
- Super + V dùng chung tiến trình Quickshell với các bảng khác. Nếu IPC gặp lỗi, thử `~/.local/bin/desk clipboard` trong terminal để xem thông báo.

### Hình nền

Nhấn nút hình ảnh bên trái CPU hoặc chọn Wallpaper trong Super + A. Mặc định bảng mở ở Desktop. Chọn Desktop, Lock Screen hoặc Both rồi nhấn ảnh để áp dụng ngay. Bảng vẫn mở để thử ảnh tiếp theo. Biểu tượng màn hình và ổ khóa đánh dấu hai lựa chọn. Dùng Esc hoặc nhấn ra ngoài để đóng.

- Nút Import hoặc dấu + sao chép JPG, PNG, WebP vào `~/Pictures/Wallpapers`. Giới hạn 64 megapixel mỗi ảnh. Bản trùng nội dung được dùng lại, tên trùng được thêm số. Ảnh gốc giữ nguyên.
- Năm ảnh mặc định nằm trong `assets/wallpapers`. Ảnh hiện tại của V3 được ưu tiên cho desktop. Nếu chưa có lựa chọn thì dùng Gargantua. Thư mục `~/.local/share/hybrid/wallpapers` lưu hai liên kết độc lập. Ảnh khóa có hiệu lực từ lần khóa tiếp theo.
- Lệnh `~/.local/bin/desk wallpaper` mở Quickshell qua IPC. Các lệnh `desk walls list`, `desk walls set desktop /đường/dẫn/ảnh.jpg` và `desk walls restore` hỗ trợ kiểm tra trực tiếp. Có thể thay desktop bằng lock hoặc both. Awww áp dụng ảnh desktop chung cho mọi màn hình. Waypaper vẫn dùng được với hook `desk theme`.
- Khi bật Adaptive, Matugen tạo màu theo ảnh desktop cho Waybar và terminal. Chọn riêng Lock Screen giữ nguyên bảng màu. Nền Waybar có độ đục 86%, đồng hồ hiển thị HH:MM:SS và DD/MM/YYYY. Hyprlock và SDDM hiện giờ 24h không có giây và ngày tháng tiếng Anh. Awww chuyển ảnh bằng sóng trong 1,8 giây, không chạy hiệu ứng khi đăng nhập.

### Terminal

Alacritty mở Zsh riêng bằng ZDOTDIR. Cấu hình giữ nguyên ~/.zshrc, dùng lịch sử chung, gợi ý, tô cú pháp và hoàn thành lệnh. Mở terminal mới để nhận cấu hình. Chuột phải dán, Shift + Enter gửi ESC rồi Enter. Khi xếp ô, Hyprland quyết định kích thước cửa sổ.

Chạy `fastfetch` khi cần. Gõ phần đầu của lệnh đã chạy và dùng mũi tên phải để nhận gợi ý từ zsh-autosuggestions. Tệp Fastfetch từ Manjaro được liên kết vào cấu hình tài khoản và sao lưu bản cũ nếu có. Logo và biểu tượng OS dùng Arch. Tiêu đề cá nhân và mục tra IP công khai được giữ nguyên. Truy vấn IP cần kết nối mạng và có thể làm chậm dấu nhắc. Alacritty đổi màu ANSI và hai màu 213, 216 qua palette.

[Thư viện ảnh](previews/Wallpapers.png) · [Mô phỏng bố cục khóa bằng Qt](previews/LockPreview.png)

## Desktop Hybrid

| Thành phần | Lựa chọn |
|---|---|
| Phiên đăng nhập | SDDM, Hyprland, XWayland, chuyển cửa sổ bằng Hyprland |
| Thanh trạng thái | Waybar hiển thị workspace dạng chấm, thông báo, khay hệ thống, kết nối, âm lượng, pin, đồng hồ và trạng thái quay |
| Giao diện tương tác | Quickshell (QML) cho Control Center, lịch sử Cliphist, Overview và giao diện chụp/quay |
| Menu | Rofi mở ứng dụng và menu nguồn |
| Thông báo | SwayNC quản lý thông báo và lịch sử, SwayOSD hiển thị âm lượng và độ sáng |
| Khóa và nghỉ | Hyprlock, Hypridle |
| Hình nền | Quickshell + Awww, Waypaper tùy chọn |
| Font | Inter cho giao diện, JetBrainsMono Nerd Font cho terminal, Noto Color Emoji |

Nhấn cụm trạng thái bên phải Waybar để mở Control Center. Đặt Wi-Fi, Bluetooth, âm lượng, chọn thiết bị âm thanh, độ sáng, pin, chế độ nguồn, Dark Style, Night Light, Không làm phiền, hình nền, chụp màn hình và menu nguồn ở đây.

Mặc định dùng màu động và Dark Style. Khi đổi hình nền desktop, Matugen cập nhật mọi thành phần có template. Waybar, viền Hyprland, Quickshell, Rofi, SwayNC, SwayOSD và Alacritty dùng chung bảng màu. Nếu thiếu Matugen, bảng màu vẫn dùng màu trung bình của ảnh và màu pastel. Cho phép đổi sáng/tối và bật tắt Hyprsunset độc lập.

## Phím tắt

| Phím | Hành động |
|---|---|
| Super + 1 / 2 / 4 | Alacritty / Firefox / VS Code |
| Super + E | Thunar |
| Super (nhấn rồi thả) | Tổng quan, chọn cửa sổ để khôi phục, Esc để thoát |
| Super + W / Q | Đóng / ẩn cửa sổ |
| Alt + Tab / Alt + Shift + Tab | Duyệt cửa sổ trong workspace hiện tại, gồm cả cửa sổ ẩn |
| Super + ← / → / ↑ / ↓ | Đổi chỗ trong Tiling hoặc ghim theo cạnh và góc trong Floating |
| Super + F (Tiling và Floating) | Nhấn để phóng to, giữ 1 giây để toàn màn hình |
| Super + kéo trái / phải | Xem trước bố cục hoặc di chuyển cửa sổ nổi / thay đổi kích thước |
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
| Super + Ctrl + Shift + số | Đưa cửa sổ sang workspace và ở lại workspace hiện tại |
| Super + cuộn chuột | Workspace trước hoặc sau |

Super + 1 / 2 / 4 / E luôn gửi yêu cầu mở mới. Ứng dụng chỉ cho phép một cửa sổ vẫn có thể dùng lại cửa sổ cũ. Chạy Yazi bằng lệnh `yazi` trong terminal.

## Chụp và quay

Quickshell hiển thị vùng chọn, kích thước và các nút Chụp, Quay, Hủy trên cùng giao diện. Ẩn lớp giao diện trước khi ghi hình. Dùng Slurp làm phương án chọn vùng dự phòng.

- Grim lưu ảnh vào `~/Pictures/Screenshots/` và sao chép vào clipboard bằng wl-clipboard.
- wf-recorder lưu video vào `~/Videos/Recordings/`. Waybar hiển thị REC và thời lượng, nhấn vào để dừng.
- Gửi thông báo hoàn thành qua SwayNC.

## Ứng dụng và dịch vụ

| Nhu cầu | Lựa chọn |
|---|---|
| Tệp và tài liệu | Thunar, Yazi, Hybrid Photos/Video/Music/Text, Loupe, MPV, Zathura + zathura-pdf-mupdf, File Roller |
| Làm việc | Firefox, VS Code, Alacritty, Zsh, Mission Center |
| Âm thanh | pipewire, pipewire-pulse, pipewire-alsa, wireplumber, điều khiển bằng wpctl |
| Kết nối | NetworkManager, BlueZ, bluez-utils, Blueman |
| Laptop | brightnessctl, power-profiles-daemon, UPower, Hyprsunset |
| Xác thực | hyprpolkitagent |
| Tích hợp desktop | xdg-desktop-portal, xdg-desktop-portal-hyprland, xdg-desktop-portal-gtk, xorg-xwayland |
| Tiếng Việt | fcitx5, fcitx5-unikey, fcitx5-configtool, fcitx5-gtk, fcitx5-qt |
| Ổ đĩa và tự động mount | udisks2, gvfs, thunar-volman |
| Tiện ích | wl-clipboard, cliphist, xdg-user-dirs, xdg-utils, libnotify, jq |

Người dùng tự cài Neovim khi cần. Dùng adw-gtk3 cho GTK 3, tích hợp GTK3 cho Qt, icon Papirus và con trỏ HybridMist. Tạm bỏ keyring và các tiện ích tùy chọn khác.

## Chạy lần đầu trên Arch

Dùng tài khoản thường với thư mục cấu hình mặc định `~/.config`. Giữ thư mục dự án ở vị trí cố định vì các liên kết dùng đường dẫn tuyệt đối. Chạy trong thư mục dự án.

```bash
./install.sh                 # Xem trước, không ghi file
./install.sh --packages      # Cập nhật Arch và cài các gói pacman, AUR, pipx
./tests/check.sh
./install.sh --apply         # Liên kết cấu hình và tạo màu ban đầu
```

Cài riêng VS Code Microsoft nếu chưa có. Waypaper chỉ là lựa chọn bổ sung. Với máy đã có yay, xem lại PKGBUILD khi chạy `yay -S --needed waypaper visual-studio-code-bin`. Kiểm tra lệnh `waypaper` và `code` trước khi dùng.

Nếu chưa có dịch vụ mạng, Bluetooth hay quản lý điện năng khác, bật các dịch vụ tương ứng bằng `sudo systemctl enable --now NetworkManager bluetooth power-profiles-daemon`. Nếu chưa dùng trình đăng nhập khác, bật SDDM cho lần khởi động kế tiếp bằng `sudo systemctl enable sddm`. Các lệnh này không chạy tự động để tránh thay đổi dịch vụ hiện có. Chọn phiên Hyprland khi đăng nhập. Alacritty chạy Zsh riêng, không thay login shell.

Cấu hình đang dùng được chuyển vào `~/.local/state/hybrid/backup-…` theo đúng đường dẫn tương đối. Muốn khôi phục một file, gỡ liên kết vừa tạo rồi chuyển bản sao về chỗ cũ. Waypaper và Fcitx5 chỉ nhận file mẫu lần đầu nếu chưa có cấu hình. Nếu đã có, đối chiếu `config/waypaper/config.ini` và `config/fcitx5/profile` để thêm hook đổi màu và Unikey. Đặt ảnh trong `~/Pictures/Wallpapers`, chọn ảnh ở Control Center. Bật tự gắn ổ trong Thunar → Preferences → Advanced → Volume Management nếu cần.

## Cập nhật và kiểm tra

Từ bản clone Git có upstream chạy `./update.sh`. Script chỉ pull fast-forward, kiểm tra, liên kết file mới, tạo lại màu và yêu cầu nạp lại Hyprland và SwayNC trong phiên đang chạy. Git thay đổi file liên kết ngay khi pull. Kiểm tra trước khi push từ máy chính bằng `./tests/check.sh`. Khi đổi danh sách gói, chạy lại `./install.sh --packages`. Khi đổi autostart hoặc dịch vụ nền, đăng xuất rồi đăng nhập lại.

- Super + Return mở terminal mới, Super + W đóng cửa sổ, Alt + Tab duyệt cửa sổ trong workspace. Kiểm tra lỗi bằng `hyprctl configerrors`.
- Super + A mở bảng nút nhanh. Chọn mạng Wi-Fi và thiết bị Bluetooth đã ghép đôi ngay trong bảng. Nhập mật khẩu Wi-Fi cá nhân ngay trong bảng. Nút nâng cao mở nmtui, nút ghép đôi mới mở Blueman. Chọn thiết bị âm thanh và chế độ pin trực tiếp trong bảng.
- Super + Shift + S mở giao diện chọn vùng. Kiểm tra chụp, quay và dừng quay trên từng màn hình. Khi cần dùng Slurp trực tiếp chạy `~/.local/bin/desk shot` hoặc `~/.local/bin/desk record`.
- Matugen hiện cấp màu cho Waybar, Rofi, Alacritty, SwayNC, Clipboard và Control Center. Hypridle mặc định khóa sau 5 phút. Kiểm tra Super + L và mở khóa trước khi thử suspend.
- `config/hypr/hosts/default.lua` chọn chế độ màn hình ưu tiên, scale 1. Chưa ép 144 Hz hay chọn GPU riêng.

## Kiểm tra bản nâng cấp

Sau khi nhận mã mới, chạy `./tests/check.sh && ./install.sh --apply` rồi đăng xuất và vào lại Hyprland để Qt và SwayNC nhận thiết lập mới. File GTK3 settings.ini cũ được sao lưu khi cài. Script chủ đề đặt cả font, giao diện GTK và ưu tiên sáng/tối qua GSettings của tài khoản. Một số ứng dụng có theme riêng cần mở lại hoặc tự chọn chế độ theo hệ thống.

- Super + A mở bảng nhanh. Nhấn biểu tượng loa để tắt tiếng. Nhấn phần chính của ô Wi-Fi hoặc Bluetooth để bật tắt, mũi tên để xem danh sách.
- Waybar hiển thị nhiệt độ khi có cảm biến coretemp, k10temp hoặc zenpower. Cuộn trên loa để điều chỉnh, nhấn phải để tắt tiếng.
- Nếu phím âm lượng không phản hồi, chạy `wpctl get-volume @DEFAULT_AUDIO_SINK@`, `~/.local/bin/desk volume up` rồi đọc lại âm lượng. Nếu có thay đổi, kiểm tra `hyprctl binds | grep XF86Audio` và thử phím kèm Fn. Nếu không có thiết bị mặc định, kiểm tra `wpctl status` và `systemctl --user status pipewire wireplumber pipewire-pulse`.

## Cập nhật workspace và đồng hồ

Chạy `./install.sh --packages` bằng tài khoản thường. Script dùng yay hoặc paru có sẵn. Nếu thiếu cả hai, script tải mã đóng gói yay từ AUR, hiển thị PKGBUILD và hỏi trước khi chạy makepkg.

Để thêm gói, ghi tên vào danh sách tương ứng rồi chạy lại cùng lệnh. Tách các tên bằng khoảng trắng hoặc xuống dòng. Dùng `#` để ghi chú.

| Danh sách | Nguồn | Ví dụ |
|---|---|---|
| `packages.txt` | pacman | fastfetch |
| `packages-aur.txt` | AUR | tty-clock |
| `packages-pipx.txt` | pipx | `git+https://github.com/rmaake1/terminal-rain-lightning.git` |

Nếu chưa có đường dẫn lệnh pipx trong shell, dùng `~/.local/bin/terminal-rain`. Chạy `./tests/check.sh && ./install.sh --apply`, kiểm tra `hyprctl configerrors`, rồi đăng xuất và đăng nhập lại để bật trình theo dõi cửa sổ.

Workspace mới mặc định xếp ô. Chế độ nổi cho phép di chuyển tự do bằng Super + kéo chuột trái. Kéo viền hoặc góc để đổi kích thước ở cả hai chế độ. Cửa sổ toàn màn hình được bỏ qua khi đổi chế độ. Trạng thái lưu theo phiên, không tạo thanh tiêu đề kiểu GNOME. Overview dùng ảnh xem trước nếu compositor hỗ trợ, tên ứng dụng và tiêu đề nếu không có ảnh. Super + Space không ghi đè phím riêng đã cấu hình bên trong Fcitx5.

Hyprlock luôn hiện ô mật khẩu trống. Đồng hồ dùng nhãn gốc của Hyprlock và tự điều chỉnh theo từng màn hình khi gọi qua `desk lock`. Lệnh `~/.local/bin/desk clock` in giờ hiện tại. Gói `tty-clock` vẫn dùng được độc lập trong terminal.

## Hybrid V3

Cấu hình dùng Quickshell 0.3.2 với Networking, Bluetooth, UPower và PipeWire. Trên máy đã cài bản trước, sau khi mã mới có trên nhánh upstream, chạy trong thư mục dotfiles của máy Arch.

```bash
sudo pacman -Syu --needed quickshell python-pillow
./update.sh
hyprctl configerrors
```

Nếu vừa giải nén bản mới vào thư mục riêng, dùng `./tests/check.sh && ./install.sh --apply` thay cho `./update.sh`. Giữ nguyên đường dẫn thư mục sau khi cài. Lần chuyển sang V3 nên đăng xuất rồi vào lại để thay tiến trình theo dõi cửa sổ và Hypridle. Các thay đổi giao diện về sau không cần khởi động lại máy. Dùng `~/.local/bin/desk settings` để kiểm tra dữ liệu phụ của bảng. Nếu cần xem lỗi Quickshell khi tiến trình chưa chạy, chạy `~/.local/bin/desk shell` trong terminal.

### Overview

Nhấn Super rồi thả. Rê chuột lên hình workspace, dùng phím mũi tên hoặc cuộn để chọn. Viền tím là đích, vạch dài là workspace thực. Nhấn Super lần nữa hoặc Enter để vào đích, nhấn Esc để hủy. Nhấn thẳng vào một workspace để vào ngay.

Kéo cửa sổ ở hàng dưới lên một workspace hoặc dấu +. Bảng vẫn ở workspace nguồn. Cửa sổ ẩn được khôi phục ở đích. Thả ngoài vùng đích để hủy. Nhấn vào cửa sổ để chuyển đến nó. Biểu tượng mắt gạch chéo đánh dấu cửa sổ ẩn. Khi không lấy được khung hình, bảng dùng biểu tượng hoặc tên ứng dụng.

### Quick Settings và Waybar

Super + A mở hoặc đóng bảng đang chạy nền. Nút mũi tên cạnh âm lượng, Wi-Fi, Bluetooth và Power Mode mở lựa chọn ngay dưới hàng. Nhấn loa để tắt tiếng. Nhập mật khẩu Wi-Fi cá nhân rồi nhấn Enter. Các tùy chọn nâng cao và ghép đôi thiết bị mới dùng ứng dụng riêng.

Đồng hồ ở giữa. CPU, RAM, lưu lượng tải xuống và tải lên cập nhật mỗi giây. Nhiệt độ CPU và từng GPU xuất hiện khi có cảm biến hwmon đọc được. Tải GPU hiện trực tiếp khi driver xuất `gpu_busy_percent`. Thứ tự là CPU, dung lượng đã dùng trên `/`, RAM, dGPU, iGPU. Ổ đĩa cập nhật mỗi 10 giây. Rê chuột để xem dung lượng theo GiB, gồm cả `/home` nếu nằm trên thiết bị khác. Thiết bị chưa phân loại ghi GPU, chỉ số thiếu ghi —. GPU đang ngủ hiện dấu gạch ngang và không bị đánh thức để đọc cảm biến.

### Trình xem file

Sau khi lấy mã mới, chạy `./install.sh --packages` trước lần áp dụng đầu tiên. `./install.sh --apply` đăng ký ứng dụng mặc định cho các loại tệp bên dưới. Nếu đã có `mimeapps.list`, bản sao ban đầu nằm ở `~/.local/state/hybrid/mimeapps.before-viewers`. Có thể chọn Loupe, MPV hoặc trình soạn thảo khác qua Open With.

| Ứng dụng | Thao tác |
|---|---|
| Hybrid Photos | Cuộn chuột hoặc touchpad để zoom quanh con trỏ, giữ chuột trái kéo khi ảnh lớn hơn khung, 0 để đặt lại, F để toàn màn hình. Ảnh động hiện khung đầu. |
| Hybrid Video | Space phát hoặc dừng, ← và → tua 10 giây, F toàn màn hình và ẩn điều khiển |
| Hybrid Music | Phát nhạc riêng, dùng Space và ← → như video, chỉnh âm lượng bằng biểu tượng loa |
| Hybrid Text | Đọc TXT UTF-8 tối đa 8 MiB, Ctrl + F tìm, Enter đến kết quả tiếp theo |

Hybrid Music và Video có dải sóng âm. FFmpeg đọc luồng âm thanh đầu tiên ở nền. File dài có thể cần thời gian phân tích, trong lúc đó vẫn tua được bằng thanh ngang. Phần đã phát mang màu nhấn. Nhấn hoặc kéo rồi thả trên dải sóng để tua. Hai nút cạnh Play lùi và tiến 10 giây. Nút × ở bên trái chỉnh tốc độ từ 0.5 đến 2.0 theo bước 0.1. Khi mở tệp khác, tốc độ trở về 1.0.

Esc thoát tìm kiếm hoặc toàn màn hình rồi đóng cửa sổ. Khi mở tệp cục bộ từ Thunar, mỗi loại dùng lại cửa sổ trong workspace đang đứng, kể cả cửa sổ ẩn bằng Super + Q. Các workspace khác độc lập. Dùng `~/.local/bin/desk view image "/path/to/photo.png"` để thử trực tiếp, thay `image` bằng `audio`, `video` hoặc `text` tùy loại tệp.

### Clipboard

Super + V mở lịch sử và chọn mục trùng với nội dung đang sao chép, ưu tiên bản ghim. Bấm thùng rác đỏ bên phải hàng bộ lọc hai lần trong 4 giây để xóa toàn bộ lịch sử thường, kể cả các mục bị lọc. Bản ghim được giữ nguyên. Ctrl + 1/2/3 lọc tất cả, chữ và liên kết hoặc ảnh. Tìm theo bản xem trước. Nhấn vào dòng hoặc dùng ↑/↓ và Enter để sao chép. Esc đóng bảng. Ảnh thu nhỏ được tạo trong bộ nhớ cho các dòng hiển thị.

Nút ghim giữ nguyên dữ liệu, kể cả ảnh và văn bản nhiều dòng. Ghim mới nhất đứng đầu. Sao chép lại giữ nguyên thứ tự. Bỏ ghim xóa bản riêng, giữ bản trong Cliphist nếu còn. Thùng rác hoặc Shift + Delete xóa mục thường ngay. Với mục ghim, nhấn lần hai trong 4 giây để xóa cả ghim lẫn bản trùng trong lịch sử.

**Dữ liệu ghim không mã hóa** nằm trong `$XDG_DATA_HOME/hybrid/clipboard/pins.sqlite3`, mặc định ở `~/.local/share/hybrid/clipboard/`. Chỉ tài khoản hiện tại có quyền đọc ghi theo quyền tệp thông thường. Xóa lịch sử Cliphist hay khởi động lại vẫn giữ ghim. Tránh ghim mật khẩu và khóa truy cập.

### Kiểm thử và ảnh mẫu

Chạy `python3 tests/render.py /tmp/hybrid-ui` với Qt 6 để dựng thử ở 1366×768, 1920×1080 và 2560×1440. Các ảnh dưới đây dùng dữ liệu mẫu và chế độ dự phòng khi không có khung hình Wayland. Xem thêm [quy trình thiết kế và nguồn tham khảo](skills/hyprland-desktop-design/SKILL.md).

[Overview](previews/Overview.png) · [Quick Settings](previews/Control.png) · [Wi-Fi](previews/Wifi.png) · [Clipboard](previews/Clipboard.png)


### Tham khảo V5

Cấu hình animation dựa trên [mẫu Lua của Hyprland 0.57.2](https://github.com/hyprwm/Hyprland/blob/v0.57.2/example/hyprland.lua). Phần chuyển ảnh và đồng bộ nền đăng nhập tham khảo [ML4W](https://github.com/mylinuxforwork/dotfiles/blob/main/CHANGELOG.md).

### Kiểm tra V7 trên Arch

Chạy `hyprctl configerrors` sau khi đăng nhập. Mở hai terminal trùng tên và một trình duyệt. Thử chuyển focus qua lại, di chuột trong cửa sổ cũ, bấm vào nó, rồi thử với một cửa sổ ẩn. Thử cả kéo sát cạnh và kéo lên thumbnail workspace trống. Kiểm tra thêm chế độ nổi và vị trí con trỏ sau khi chuyển workspace.

Bật Caffeine rồi kiểm tra `systemd-inhibit --list` có một dòng Hybrid cho idle. Chờ hơn năm phút, kiểm tra Super + L trước khi thử suspend. Tắt Caffeine và kiểm tra dòng này biến mất. Bộ kiểm tra cục bộ dùng dịch vụ mô phỏng cho các thao tác này.

Tham khảo [trình chuyển cửa sổ GNOME](https://gitlab.gnome.org/GNOME/gnome-shell/-/blob/main/js/ui/altTab.js) cho cách duyệt và xác nhận, [dispatcher Lua của Hyprland](https://github.com/hyprwm/Hyprland/blob/v0.57.2/src/config/lua/bindings/LuaBindingsDispatchers.cpp) cho `follow=false`, [Dwindle](https://github.com/hyprwm/Hyprland/blob/v0.57.2/src/layout/algorithm/tiled/dwindle/DwindleAlgorithm.cpp) cho hướng chia ô và [Hypridle](https://wiki.hypr.land/hypr-ecosystem/user/hypridle/) cho Caffeine.
