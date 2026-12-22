# Đồ án Cơ sở 4 — ClinicBook Web v3.0
> **Hệ thống Quản lý & Đặt lịch Phòng khám Đa khoa theo mô hình Client–Server (HTTP Web Server + TCP Socket Server) tích hợp Trợ lý AI (Google Gemini / OpenAI)**

---

## Tổng quan kiến trúc Mạng (Client–Server 3 tầng)

```mermaid
flowchart LR
    C["Trình duyệt Laptop / Điện thoại (LAN / Wi-Fi)\nHTTP Client · Per-Tab Session Token"] <-->|"HTTP/1.1 JSON + Static\n0.0.0.0:8080"| GW["WebGateway (Java HttpServer)\nHTTP Web Server + TCP Client"]
    GW <-->|"TCP/IP Socket\nJSON Lines UTF-8 · :5000"| TCP["TcpServer (Java ServerSocket)\nMultithreaded TCP Server + Push Event"]
    TCP <-->|"JDBC · HikariCP Pool\n:3306"| DB[("XAMPP MariaDB / MySQL\nclinicbook_db · 25 bảng + 5 Views")]
    TCP -.->|"HTTPS REST API"| AI["Google Gemini (gemini-3.5-flash-lite)\n/ OpenAI API"]
```

- **HTTP Web Server (`WebGateway.java`)**: Tự xây dựng bằng `com.sun.net.httpserver.HttpServer`, lắng nghe động `0.0.0.0:8080` (tự nhận diện IP LAN/Wi-Fi động), hỗ trợ đăng nhập nhiều tài khoản trên nhiều tab cùng trình duyệt (`X-Clinic-Token` + `sessionStorage`).
- **TCP Socket Server (`TcpServer.java`, `TcpLink.java`, `Wire.java`)**: Tự xây dựng bằng `ServerSocket` đa luồng (`Semaphore(128)`), giao thức JSON Lines UTF-8, đẩy sự kiện thời gian thực (`NOTIFICATION`), hỗ trợ tách 2 máy độc lập (`tcp` trên máy Server + `web` trên máy Client).
- **Trợ lý AI Chatbot (`AiAssistant.java`, `GeminiDemo.java`, `OpenAiIntake.java`)**: Tích hợp Google Gemini (`gemini-3.5-flash-lite`, tự động failover khi 404/503) & OpenAI, nạp ngữ cảnh dữ liệu phòng khám thật từ MySQL, chống bịa đặt trích dẫn hồ sơ khám.
- **Cơ sở dữ liệu (`clinicbook_db.sql` & `ClinicBook-Web/database/`)**: 25 bảng InnoDB chuẩn hóa + 5 Views + 2 Stored Procedures, khóa giao dịch `SELECT ... FOR UPDATE` chống đặt trùng lịch & trừ âm tồn kho thuốc.

---

## Tính năng chính

- **Cổng thông tin công khai & Bảng chờ TV (`#tv-queue`)**: Tra cứu chuyên khoa, bác sĩ (học vị, ảnh đại diện, kinh nghiệm, giá khám, đánh giá sao), xem khung giờ trống 30 phút trước khi đăng nhập.
- **5 vai trò & 20 phân hệ Quản trị Admin**: Quản trị viên, Lễ tân, Bác sĩ, Kỹ thuật viên Xét nghiệm, Bệnh nhân.
- **Quy trình lâm sàng khép kín**: Đặt lịch 30 phút → Phiếu khám QR → Tiếp đón Walk-in / Check-in cấp số → Gọi số phòng khám → Khám & Chẩn đoán ICD-10 → Xét nghiệm cận lâm sàng → Đơn thuốc điện tử tự trừ kho & cảnh báo tồn kho thấp → Hóa đơn thanh toán VietQR → Đánh giá bác sĩ → Quên mật khẩu & Admin duyệt cấp lại.
- **Giao diện hiện đại**: Chế độ **Sáng / Tối (Light / Dark Mode)**, Responsive Mobile 390px dạng thẻ Card, nút **Hỏi AI** nổi toàn trang.

---

## Hướng dẫn cài đặt & chạy nhanh (IntelliJ IDEA + XAMPP phpMyAdmin)

1. **Cơ sở dữ liệu (XAMPP phpMyAdmin)**:
   - Bật **Apache** & **MySQL** trong XAMPP Control Panel.
   - Mở phpMyAdmin, tạo database `clinicbook_db` (`utf8mb4_unicode_ci`) và **Import** tệp [`clinicbook_db.sql`](clinicbook_db.sql) *(hoặc chạy lần lượt `01` → `10` trong `ClinicBook-Web/database/`)*.
2. **Cấu hình môi trường cục bộ**:
   - Sao chép [`ClinicBook-Web/.env.example`](ClinicBook-Web/.env.example) thành `ClinicBook-Web/.env.local` và điền tài khoản kết nối MySQL (`CLINIC_DB_USER`, `CLINIC_DB_PASSWORD`).
   - Để bật Chat AI tự trả lời thật: nhập **Gemini API Key** (lấy tại `aistudio.google.com/apikey`) vào **Admin → Cài đặt phòng khám → `gemini_api_key`** *(có hiệu lực ngay)* hoặc vào `.env.local`.
3. **Chạy trong IntelliJ IDEA (JDK 17 + Maven)**:
   - Mở thư mục gốc dự án bằng **IntelliJ IDEA**.
   - Chọn Run Configuration **`ClinicBook Main`** để chạy chế độ 1 máy (`TCP :5000` + `HTTP 0.0.0.0:8080`), hoặc dùng cặp **`ClinicBook TCP Server (2-Machine Mode)`** + **`ClinicBook Web Gateway (Client Mode)`** để demo 2 máy tách biệt.
   - Chọn **`ClinicBook Unit Tests`** để chạy bộ kiểm thử JUnit 5.

> Xem tài liệu kỹ thuật đầy đủ, bảng tài khoản demo (`ClinicBook@Demo17`) và giao thức TCP/HTTP tại: [**`ClinicBook-Web/README.md`**](ClinicBook-Web/README.md)

---

## Cấu trúc thư mục

```text
.
├── clinicbook_db.sql                         # File SQL tổng hợp (import trực tiếp qua phpMyAdmin)
├── .idea/runConfigurations/                  # Cấu hình chạy sẵn trong IntelliJ IDEA (1 máy, 2 máy, JUnit 5)
└── ClinicBook-Web/
    ├── pom.xml                               # Maven (Java 17, Gson, MySQL JDBC, HikariCP, BCrypt, JUnit 5)
    ├── .env.example                          # File cấu hình mẫu (không chứa khóa bí mật)
    ├── README.md                             # Tài liệu chi tiết & danh sách tài khoản demo
    ├── database/                             # Bộ script SQL migration 01 → 10
    └── src/
        ├── main/java/com/clinicbook/         # Backend Java (WebGateway, TcpServer, AiAssistant, Services...)
        ├── main/resources/web/               # Frontend HTML/CSS/JS (Light/Dark, Portal, TV, AI Chatbox)
        └── test/java/com/clinicbook/         # Kiểm thử đơn vị JUnit 5
```
