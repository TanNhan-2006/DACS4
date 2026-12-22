# ClinicBook Web v3.0 — Hệ thống Quản lý & Đặt lịch Phòng khám (Client–Server HTTP + TCP Socket)

Ứng dụng quản lý, điều phối và đặt lịch phòng khám đa khoa hoàn chỉnh theo kiến trúc **Client–Server nhiều tầng (HTTP Web Gateway + TCP Socket Server + MariaDB/MySQL)**, phát triển và chạy trực tiếp trong **IntelliJ IDEA (JDK 17 + Maven)** với cơ sở dữ liệu quản trị qua **XAMPP phpMyAdmin**.

---

## 1. Kiến trúc Lập trình Mạng (Client–Server HTTP + TCP Socket)

> **Câu hỏi thường gặp khi học Lập trình Mạng:** *Làm Web HTTP có cần Server không?*  
> **Có — bắt buộc có Server.** Giao thức HTTP bản chất là mô hình **Request–Response Client–Server**. Trình duyệt (Chrome, Edge, Safari trên laptop/điện thoại) đóng vai trò **HTTP Client**; ứng dụng Java chạy trên máy chủ đóng vai trò **HTTP Server (`WebGateway` cổng `8080`)** đồng thời mở kết nối **TCP Socket Client** tới **TCP Socket Server (`TcpServer` cổng `5000`)** và truy vấn **Database Server (MariaDB/MySQL cổng `3306`)**.

```mermaid
flowchart LR
    C1["Trình duyệt Laptop/Điện thoại (Mạng LAN/Wi-Fi)\nHTTP Client · Per-Tab Token"] <-->|"HTTP/1.1 JSON + Static\n0.0.0.0:8080"| GW["WebGateway (Java HttpServer)\nHTTP Server + TCP Client"]
    GW <-->|"TCP/IP Socket\nJSON Lines (UTF-8) · :5000"| TCP["TcpServer (Java ServerSocket)\nMultithreaded TCP Server + Push Event"]
    TCP <-->|"JDBC · HikariCP Pool\n:3306"| DB[("XAMPP MariaDB / MySQL\nclinicbook_db (25 bảng + 5 Views)")]
    TCP -.->|"HTTPS REST API"| AI["Google Gemini / OpenAI API\nTrợ lý AI Chatbot"]
```

### 2 chế độ triển khai cho đồ án Lập trình Mạng

| Chế độ | Run Configuration trong IntelliJ IDEA | Mô tả (Máy 1 & Máy 2 làm gì?) |
|---|---|---|
| **Cách 1 (Khuyên dùng) — Máy 1 chạy Server trọn gói, Máy 2 CHỈ nhập link Web** | **Máy 1:** `ClinicBook Main` (`all`) | **Máy 1** mở cửa sổ **ClinicBook Server Console** (chọn/nhập `IP Lắng nghe`, Port TCP `5000`, Port Web `8080`, nút Khởi Động / Dừng / Mở Trình Duyệt).<br>**Máy 2 / Điện thoại (cùng Wi-Fi):** **KHÔNG cần chạy code** — chỉ mở trình duyệt nhập link **`http://<IP-Máy-1>:8080`** là vào web ngay! |
| **Cách 2 (Tùy chọn nâng cao) — Tách riêng 2 tiến trình Java trên 2 máy (`tcp` + `web`)** | **Máy 1 (Server):** `ClinicBook TCP Server (2-Machine Mode)`<br>**Máy 2 (Client):** `ClinicBook Web Gateway (Client Mode)` | **Máy 1** chỉ mở TCP Socket `0.0.0.0:5000` + Cửa sổ Server Console + kết nối MySQL *(tắt cổng Web trên Máy 1)*.<br>**Máy 2** mở cửa sổ **`ClinicBook Client Gateway`** → gõ IP Máy 1 vào ô nhập → bấm **Kết Nối & Chạy Client** → tự mở Chrome `http://localhost:8080` *(Máy 2 không cần XAMPP/MySQL)*. |

---

## 2. Chạy trên Mạng Thật (LAN / Wi-Fi IP Động — Không cần IP cố định)

- `WebGateway` mặc định lắng nghe `CLINIC_WEB_HOST=0.0.0.0` (tất cả card mạng).
- Khi khởi động, hệ thống **tự động quét card mạng IPv4 đang hoạt động** và in toàn bộ địa chỉ truy cập ra Console của IntelliJ IDEA (và hiển thị ngay trên **Admin → Tổng quan** qua `/api/network-info`), ví dụ:
  - Máy cục bộ: `http://localhost:8080` hoặc `http://127.0.0.1:8080`
  - Mạng LAN / Wi-Fi hiện tại: `http://192.168.101.102:8080`
- **Khi đổi sang Wi-Fi khác (IP tự đổi qua DHCP)**: chỉ cần mở theo IP mới in trên Console — **không cần sửa file cấu hình**, vì `WebGateway` tự động kiểm tra `Origin` khớp động theo `Host` đang truy cập.
- Nếu thiết bị khác cùng Wi-Fi chưa vào được cổng `8080`, hãy đảm bảo Windows Firewall đã cho phép `java.exe` (Inbound Allow) trên mạng Private/Public.

---

## 3. Tính năng nổi bật (Phiên bản v3.0)

1. **Đăng nhập nhiều tài khoản trên nhiều Tab cùng lúc (Per-Tab Session Isolation)**:
   - Mỗi tab trình duyệt lưu token phiên riêng trong `sessionStorage` và gửi qua header `X-Clinic-Tab: 1` + `X-Clinic-Token`.
   - Có thể mở đồng thời Tab 1 = `admin`, Tab 2 = `doctor1`, Tab 3 = `reception1`, Tab 4 = `lab1`, Tab 5 = `patient1` trong cùng một trình duyệt mà **không bị đá đăng xuất lẫn nhau**.
2. **Trợ lý AI Chatbot tự trả lời thật (Gemini + OpenAI) + Trợ lý Khai triệu chứng**:
   - Nút **Hỏi AI** nổi ở góc dưới phải (dùng được cả ngoài Cổng công khai lẫn trong Workspace) và khung chat tích hợp trong mục **Trợ lý AI**.
   - Tự động nạp dữ liệu thật từ MySQL (chuyên khoa, đội ngũ bác sĩ, học vị, giá khám, xét nghiệm, giờ làm việc, lịch gần nhất) làm ngữ cảnh cho AI, kèm cảnh báo an toàn y khoa.
   - Hỗ trợ cả **Google Gemini (`gemini-3.5-flash-lite`)** và **OpenAI (`gpt-4.1-mini`)** với hot-reload tức thì từ giao diện Admin.
3. **Giao diện Sáng / Tối (Light / Dark Mode)**:
   - Nút chuyển Sáng/Tối ở Cổng thông tin, Đăng nhập và Thanh trên Workspace, tự động lưu vào `localStorage`, tối ưu độ tương phản cho bảng dữ liệu, biểu đồ SVG, hộp thoại và Mobile Card View.
4. **Cổng thông tin công khai & Bảng chờ TV**:
   - Xem chuyên khoa, bác sĩ (học vị, kinh nghiệm, ảnh đại diện `avatar_url`, giá khám, đánh giá sao), kiểm tra khung giờ trống 30 phút trực tiếp trước khi đăng nhập.
   - Màn hình **Bảng chờ TV (`#tv-queue`)** tự cập nhật 5 giây/lần cho sảnh phòng khám.
5. **Quy trình Lâm sàng & Thanh toán khép kín**:
   - Đặt lịch theo khung giờ trống 30 phút (Interactive Slot Picker), Tiếp đón Walk-in, cấp **Phiếu khám QR**, Check-in cấp số tự động, Gọi số, Khám lâm sàng & **Chẩn đoán ICD-10**, Xem **Bệnh sử bệnh nhân**.
   - **Đơn thuốc điện tử (In ấn)** + **tự động trừ tồn kho thuốc** & cảnh báo tồn kho thấp (`≤ 20`) lên Dashboard Admin.
   - **Xét nghiệm cận lâm sàng** (Chỉ định → Tiếp nhận → Trả kết quả → In phiếu KQ).
   - **Hóa đơn viện phí & Thanh toán VietQR** (tự động tổng hợp Phí khám + Xét nghiệm + Thuốc, sinh mã QR chuyển khoản, in hóa đơn, hoàn tiền).
   - **Hồ sơ người thân**, **Đánh giá Bác sĩ (1–5★)**, **Chuông thông báo Real-time**, **Đổi mật khẩu** & **Quên mật khẩu (gửi yêu cầu tới Admin duyệt cấp lại)**.
6. **Hệ thống Quản trị Admin toàn diện (20 phân hệ)**:
   - Tổng quan KPI + Biểu đồ SVG + Cảnh báo tồn kho thấp + Địa chỉ LAN + Xuất CSV; Lịch khám; Hàng đợi; Lượt khám; Xét nghiệm; Hóa đơn; Trợ lý AI; Bệnh nhân; Hồ sơ người thân; Bác sĩ; Lịch làm việc (hỗ trợ tạo ca hàng loạt theo tuần); Chuyên khoa; Phòng khám; Danh mục Xét nghiệm; Kho thuốc; Đánh giá; Tài khoản & Phân quyền; **Yêu cầu đặt lại MK**; Cài đặt phòng khám (bảo mật che khóa API); Nhật ký Audit Log.

---

## 4. Hướng dẫn Nhập API Key cho Chat AI

Bạn có **2 cách** để nhập API Key (khuyến nghị **Cách 1** vì có hiệu lực ngay, không cần khởi động lại máy chủ):

### Cách 1: Nhập trực tiếp trên giao diện Admin (Khuyến nghị — Hiệu lực tức thì)
1. Lấy API Key miễn phí từ Google AI Studio tại: `https://aistudio.google.com/apikey` *(khóa Google AI Studio chuẩn bắt đầu bằng `AIza...` hoặc `AQ...`)* — hoặc khóa OpenAI (`sk-...`) tại `https://platform.openai.com/api-keys`.
2. Đăng nhập tài khoản **`admin`** → vào menu **Cài đặt phòng khám**.
3. Tại dòng **`gemini_api_key`** (hoặc **`openai_api_key`**), bấm **Nhập / Đổi khóa** → dán API Key → bấm **Lưu**.
4. Mở nút **Hỏi AI** ở góc dưới phải và nhắn câu hỏi bất kỳ — hệ thống sẽ gọi AI thật ngay lập tức!

### Cách 2: Nhập vào tệp cấu hình `ClinicBook-Web/.env.local`
Mở tệp `ClinicBook-Web/.env.local`, điền khóa của bạn rồi khởi động lại `ClinicBook Main` trong IntelliJ IDEA:
```properties
GEMINI_API_KEY=dan_khoa_gemini_cua_ban_tai_day
CLINIC_GEMINI_MODEL=gemini-3.5-flash-lite
# Hoặc dùng OpenAI:
OPENAI_API_KEY=sk-...khoa_cua_ban...
CLINIC_OPENAI_MODEL=gpt-4.1-mini
```

---

## 5. Cài đặt & Chạy bằng IntelliJ IDEA + XAMPP phpMyAdmin

### Bước 1: Nhập Cơ sở dữ liệu qua XAMPP phpMyAdmin
1. Bật **Apache** và **MySQL** trong **XAMPP Control Panel**.
2. Mở trình duyệt truy cập phpMyAdmin (mặc định `http://localhost/phpmyadmin/` hoặc `http://127.0.0.1:81/phpmyadmin/`).
3. Tạo database `clinicbook_db` (`utf8mb4_unicode_ci`) và **Import** tệp tổng hợp [`clinicbook_db.sql`](../clinicbook_db.sql) *(hoặc chạy lần lượt các file trong thư mục `ClinicBook-Web/database/` từ `01` đến `10_upgrade_v3_ai_theme_network.sql`)*.

### Bước 2: Chạy ứng dụng & Unit Tests trong IntelliJ IDEA
1. Mở thư mục gốc dự án trong **IntelliJ IDEA** (đã cấu hình sẵn **JDK 17** và Maven).
2. Kiểm tra tệp `ClinicBook-Web/.env.local` (thông số kết nối MySQL: `CLINIC_DB_URL`, `CLINIC_DB_USER`, `CLINIC_DB_PASSWORD`).
3. Trên thanh Run Configuration góc trên phải IntelliJ IDEA:
   - Chọn **`ClinicBook Main`** và bấm **Run (▶)** để chạy cả TCP Server (`:5000`) + Web Gateway (`0.0.0.0:8080`).
   - Chọn **`ClinicBook Unit Tests`** và bấm **Run (▶)** để chạy toàn bộ JUnit 5 tests.
4. Xem địa chỉ truy cập cục bộ & LAN in trên Console IntelliJ IDEA và mở trên trình duyệt.

---

## 6. Danh sách Tài khoản Demo

Mật khẩu chung của toàn bộ tài khoản mẫu: **``** *(mã hóa BCrypt 12 rounds)*.
ClinicBook@Demo17
| Vai trò | Tên đăng nhập | Quyền & Nghiệp vụ demo |
|---|---|---|
| **Quản trị viên (Admin)** | `admin` | Toàn quyền 20 phân hệ quản trị, cài đặt AI Key, VietQR, duyệt quên mật khẩu, thống kê & Audit Log |
| **Lễ tân** | `reception1`, `reception2` | Tiếp đón Walk-in, đặt/xác nhận/đổi/hủy lịch, Check-in cấp số, thu tiền hóa đơn VietQR |
| **Bác sĩ** | `doctor1` (Nội), `doctor2` (Tim mạch), `doctor3` (Da liễu), `doctor4` (Nhi), `doctor5` (TMH) | Gọi số, khám lâm sàng & ICD-10, xem bệnh sử, chỉ định xét nghiệm, kê/in đơn thuốc tự trừ kho |
| **Kỹ thuật viên XN** | `lab1` | Tiếp nhận chỉ định xét nghiệm, nhập kết quả cận lâm sàng, in phiếu kết quả |
| **Bệnh nhân** | `patient1`, `patient2` | Đặt lịch 30 phút, khai phiếu trước khám, xem phiếu QR, hồ sơ người thân, xem đơn thuốc/hóa đơn, đánh giá sao |
| **Tài khoản bị khóa** | `patient_locked` | Dùng kiểm thử từ chối đăng nhập tài khoản bị khóa |

---

## 7. Cấu trúc Mã nguồn chính

- `ClinicBook-Web/src/main/java/com/clinicbook/`:
  - `Main.java`, `ServerRuntime.java` — Khởi động chế độ `all` / `tcp` / `web`, quản lý Khởi Động / Dừng / Đổi IP sống, tự dò IP LAN IPv4 động.
  - `WebGateway.java` — HTTP Server (`0.0.0.0:8080`), xác thực phiên cô lập theo Tab (`X-Clinic-Token`), rate-limit, chuyển tiếp IP thật (`_clientIp`), `/api/network-info`.
  - `TcpServer.java`, `TcpLink.java`, `Wire.java` — TCP Socket Server (`0.0.0.0:5000`), giao thức JSON Lines UTF-8, đẩy sự kiện thời gian thực, hỗ trợ `SERVER_MONITOR` / `SERVER_KICK` / `SERVER_TOGGLE_PAUSE`.
  - `ServerMonitor.java`, `ServerMonitorGui.java`, `ClientLauncherGui.java` — Telemetry thời gian thực, Cửa sổ Server Console (dãy nhập IP Lắng nghe + Port + Start/Stop/Open Browser) & Cửa sổ kết nối riêng cho Máy 2.
  - `ClinicService.java`, `Catalog.java`, `Booking.java`, `Workflow.java`, `BillingAndReviews.java` — Toàn bộ nghiệp vụ phòng khám, trừ tồn kho thuốc, duyệt quên mật khẩu.
  - `AiAssistant.java`, `OpenAiIntake.java`, `AppointmentIntake.java`, `EmailNotifier.java` — Chatbot AI & Tóm tắt phiếu trước khám thống nhất (Gemini + OpenAI) nạp ngữ cảnh DB thật, gửi mail SMTP tùy chọn.
  - `Database.java` — HikariCP Connection Pool (MariaDB 10.4+ & MySQL 8.0+).
- `ClinicBook-Web/src/main/resources/web/`: `index.html`, `styles.css` (Light + Dark), `app.js`, `screens.js`, `portal.js`, `chat.js`, `icons.js`.
- `ClinicBook-Web/database/`: Bộ SQL `01` → `11_fix_clinical_logic.sql`.
- `ClinicBook-Web/src/test/java/com/clinicbook/ClinicBookUnitTest.java`: Kiểm thử đơn vị JUnit 5 (10 test cases).
