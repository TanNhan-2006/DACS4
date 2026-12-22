# Đồ án Cơ sở 4 — ClinicBook Web v3.2
> **Hệ thống Quản lý & Đặt lịch Phòng khám Đa khoa theo mô hình Client–Server (TCP Socket Server + Cửa sổ Giao diện Server Monitor + HTTP Web Client) tích hợp Trợ lý AI (Google Gemini / OpenAI)**

### 🖥️ Nút Chạy SERVER riêng (Máy 1 — Máy Chủ)
<p align="left">
  <a href="#c%C3%A1ch-1-khuy%C3%AAn-d%C3%B9ng--m%C3%A1y-1-ch%E1%BA%A1y-server-m%C3%A1y-2-ch%E1%BB%89-nh%E1%BA%ADp-link-web"><img src="https://img.shields.io/badge/%E2%96%B6%20CH%E1%BA%A0Y%20SERVER%20CH%C3%8DNH-ClinicBook%20Main%20(TCP%205000%20%2B%20Web%208080)-166534?style=for-the-badge" alt="Chạy Server chính"></a>
  <a href="#c%C3%A1ch-2-t%C3%B9y-ch%E1%BB%8Dn-t%C3%A1ch-ri%C3%AAng-2-ti%E1%BA%BFn-tr%C3%ACnh-java-tr%C3%AAn-2-m%C3%A1y"><img src="https://img.shields.io/badge/%E2%96%B6%20CH%E1%BA%A0Y%20TCP%20SERVER%20RI%C3%8ANG-M%C3%A1y%201%20(Port%205000)-0f766e?style=for-the-badge" alt="Chạy TCP Server riêng"></a>
  <a href="http://127.0.0.1:81/phpmyadmin/index.php?route=/database/structure&db=clinicbook_db"><img src="https://img.shields.io/badge/%F0%9F%97%84%EF%B8%8F%20XAMPP%20phpMyAdmin-clinicbook__db-d97706?style=for-the-badge" alt="phpMyAdmin"></a>
</p>

### 🌐 Nút Mở / Chạy WEB CLIENT riêng (Máy 2 / Trình duyệt)
<p align="left">
  <a href="http://localhost:8080"><img src="https://img.shields.io/badge/%F0%9F%8C%90%20M%E1%BB%9E%20WEB%20CLIENT%20NGAY-http%3A%2F%2Flocalhost%3A8080-1d4ed8?style=for-the-badge" alt="Mở Web Client"></a>
  <a href="http://localhost:8080/#tv-queue"><img src="https://img.shields.io/badge/%F0%9F%93%BA%20M%E1%BB%9E%20B%E1%BA%A2NG%20CH%E1%BB%9C%20TV-%23tv--queue-1e40af?style=for-the-badge" alt="Bảng chờ TV"></a>
  <a href="#c%C3%A1ch-2-t%C3%B9y-ch%E1%BB%8Dn-t%C3%A1ch-ri%C3%AAng-2-ti%E1%BA%BFn-tr%C3%ACnh-java-tr%C3%AAn-2-m%C3%A1y"><img src="https://img.shields.io/badge/%E2%96%B6%20CH%E1%BA%A0Y%20WEB%20CLIENT%20GATEWAY%20RI%C3%8ANG-M%C3%A1y%202%20(Nh%E1%BA%ADp%20IP%20M%C3%A1y%201)-2563eb?style=for-the-badge" alt="Chạy Web Client riêng"></a>
  <a href="https://aistudio.google.com/apikey"><img src="https://img.shields.io/badge/%F0%9F%A4%96%20L%E1%BA%A5y%20Gemini%20API%20Key-AI%20Studio-6b21a8?style=for-the-badge" alt="Gemini API Key"></a>
</p>

<p align="left">
  <a href="#1-n%C3%BAt-nh%E1%BA%A5n-ch%E1%BA%A1y-server-ri%C3%AAng--web-client-ri%C3%AAng-trong-intellij-idea"><img src="https://img.shields.io/badge/%E2%96%B6%20H%C6%B0%E1%BB%9Bng%20d%E1%BA%ABn%20ch%E1%BA%A1y%20Server%20%26%20Web-166534?style=flat-square" alt="Hướng dẫn chạy"></a>
  <a href="#2-s%C6%A1-%C4%91%E1%BB%93-ki%E1%BA%BFn-tr%C3%BAc--c%E1%BA%A5u-tr%C3%BAc-th%C6%B0-m%E1%BB%A5c"><img src="https://img.shields.io/badge/%F0%9F%97%BA%EF%B8%8F%20S%C6%A1%20%C4%91%E1%BB%93%20c%E1%BA%A5u%20tr%C3%BAc-1e40af?style=flat-square" alt="Sơ đồ cấu trúc"></a>
  <a href="#3-ch%E1%BB%A9c-n%C4%83ng-n%E1%BA%B1m-%E1%BB%9F-file-n%C3%A0o-%C3%A1nh-x%E1%BA%A1-%C4%91%E1%BA%A7y-%C4%91%E1%BB%A7"><img src="https://img.shields.io/badge/%F0%9F%93%82%20Ch%E1%BB%A9c%20n%C4%83ng%20%E2%86%92%20File-0f766e?style=flat-square" alt="Ánh xạ file"></a>
  <a href="#4-gi%E1%BA%A3i-th%C3%ADch-chi-ti%E1%BA%BFt-25-b%E1%BA%A3ng--5-view-trong-database-clinicbook_db"><img src="https://img.shields.io/badge/%F0%9F%97%83%EF%B8%8F%20Gi%E1%BA%A3i%20th%C3%ADch%2025%20B%E1%BA%A3ng%20Database-9a3412?style=flat-square" alt="Database"></a>
  <a href="#5-danh-s%C3%A1ch-12-t%C3%A0i-kho%E1%BA%A3n-demo"><img src="https://img.shields.io/badge/%F0%9F%91%A4%2012%20T%C3%A0i%20kho%E1%BA%A3n%20Demo-6b21a8?style=flat-square" alt="Tài khoản demo"></a>
</p>

---

## 1. Nút nhấn chạy SERVER riêng & WEB CLIENT riêng trong IntelliJ IDEA

Dự án đã cài sẵn **4 cấu hình chạy 1-click** trong thư mục [`.idea/runConfigurations/`](.idea/runConfigurations/). Mở dự án bằng **IntelliJ IDEA**, chọn đúng nút trên thanh công cụ góc trên phải rồi bấm **▶ Run**:

| Nhóm | Nút trong IntelliJ IDEA | Chức năng | Máy 2 cần làm gì? |
| :--- | :--- | :--- | :--- |
| **🖥️ SERVER (Khuyên dùng)** | **`▶ ClinicBook Main`** (`all`) | Bật **Cửa sổ Giao diện Server Console** (chọn/gõ IP mạng thật, chỉnh Port TCP `5000` & Port Web `8080`, bấm Khởi Động / Dừng / Mở Trình Duyệt) | **KHÔNG cần chạy code!** Chỉ mở Chrome hoặc điện thoại gõ link **`http://<IP-Máy-1>:8080`** |
| **🖥️ SERVER riêng (2 máy Java)** | **`▶ ClinicBook TCP Server (2-Machine Mode)`** (`tcp`) | Chỉ bật **TCP Socket Server `:5000`** + Cửa sổ Server Console trên Máy 1 *(tắt cổng Web trên Máy 1)* | Chạy nút Web Client Gateway bên dưới trên Máy 2 |
| **🌐 WEB CLIENT riêng (2 máy Java)** | **`▶ ClinicBook Web Gateway (Client Mode)`** (`web`) | Mở cửa sổ **`ClinicBook Client Gateway`** trên Máy 2 có ô **nhập IP Máy 1** → bấm **`▶ Kết Nối & Chạy Client`** | Mở trình duyệt **`http://localhost:8080`** trên Máy 2 |
| **🧪 KIỂM THỬ** | **`▶ ClinicBook Unit Tests`** | Chạy bộ **10 ca kiểm thử đơn vị JUnit 5** ngay trong IntelliJ | — |

### Cách 1 (Khuyên dùng) — Máy 1 chạy Server, Máy 2 CHỈ nhập link Web
1. **Trên Máy 1 (Máy Chủ):**
   - Bật **Apache** & **MySQL** trong **XAMPP**, import [`clinicbook_db.sql`](clinicbook_db.sql) qua **phpMyAdmin** (tạo DB `clinicbook_db`).
   - Sao chép [`ClinicBook-Web/.env.example`](ClinicBook-Web/.env.example) → `ClinicBook-Web/.env.local` điền thông tin MySQL.
   - Mở IntelliJ IDEA → chọn **`▶ ClinicBook Main`** → bấm **Run**.
   - Cửa sổ **ClinicBook Server Console** mở ra: tại dãy đầu chọn **`0.0.0.0 (Mọi card mạng - 2 Laptop / ĐT)`** *(hoặc gõ thẳng IP Wi-Fi thật của Máy 1)* → bấm **`▶ Khởi Động Server`** → xem dòng **`Link Máy 2 / Điện thoại: http://<IP-Máy-1>:8080`** (có nút **`Copy Link Máy 2`**).
2. **Trên Máy 2 hoặc Điện thoại (cùng Wi-Fi với Máy 1):**
   - **Không cần cài Java, không cần IntelliJ, không cần XAMPP!**
   - Mở Chrome/Safari gõ đúng link **`http://<IP-Máy-1>:8080`** → đăng nhập và sử dụng web; mọi thao tác sẽ hiện **IP thật của Máy 2 + log gói tin + biểu đồ lưu lượng** ngay trên cửa sổ Server ở Máy 1!

### Cách 2 (Tùy chọn tách riêng 2 tiến trình Java trên 2 máy)
1. **Máy 1 (Server):** Chạy **`▶ ClinicBook TCP Server (2-Machine Mode)`** → chọn `0.0.0.0` (hoặc IP Wi-Fi Máy 1), Port TCP `5000` → bấm **`▶ Khởi Động Server`**. *(Cho phép cổng `5000` qua Windows Firewall)*.
2. **Máy 2 (Client — KHÔNG cần XAMPP/MySQL):** Chạy **`▶ ClinicBook Web Gateway (Client Mode)`** → cửa sổ **`ClinicBook Client Gateway`** bật lên → gõ **IP Máy 1** vào ô `IP Máy 1 (Server)` → bấm **`▶ Kết Nối & Chạy Client`** → tự mở Chrome vào `http://localhost:8080`.

---

## 2. Sơ đồ kiến trúc & Cấu trúc thư mục

### 2.1. Sơ đồ kiến trúc mạng Client–Server 3 tầng

```mermaid
flowchart TB
    subgraph Clients["MÁY KHÁCH / TRÌNH DUYỆT (Laptop · Điện thoại cùng LAN)"]
        B1["Tab 1: Bệnh nhân\n(Per-Tab X-Clinic-Token)"]
        B2["Tab 2: Bác sĩ / Lễ tân / KTV"]
        B3["Tab 3: Admin Web\n(Có tab Giám sát Server + Kick)"]
        TV["Màn hình TV Sảnh chờ\n(#tv-queue)"]
    end

    subgraph WebTier["TẦNG WEB GATEWAY (WebGateway.java · Port 8080)"]
        GW["HTTP/1.1 Server (0.0.0.0:8080)\nStatic UI + REST /api/action\nRate Limit · Origin CSRF · Per-Tab Session"]
        LINK["TcpLink.java\nTCP Client + Listener sự kiện đẩy"]
    end

    subgraph ServerTier["MÁY CHỦ TCP SERVER (TcpServer.java · Port 5000)"]
        TCP["Multithreaded ServerSocket (0.0.0.0:5000)\nJSON Lines UTF-8 · Semaphore(128)\nPush NOTIFICATION · Revoke / Kick"]
        MON["ServerMonitor.java\nTelemetry · 12x10s Traffic · Log · Pause"]
        GUI["ServerMonitorGui.java\nCửa sổ Desktop Swing trên Máy Server"]
        SVC["ClinicService + Booking + Workflow\nBillingAndReviews + Catalog + AiAssistant"]
    end

    subgraph DataTier["CƠ SỞ DỮ LIỆU & AI BÊN NGOÀI"]
        DB[("XAMPP MariaDB / MySQL\nclinicbook_db\n25 Bảng + 5 Views")]
        AI["Google Gemini (gemini-3.5-flash-lite)\n/ OpenAI API (HTTPS)"]
    end

    B1 & B2 & B3 & TV <-->|"HTTP JSON + Static"| GW
    GW <--> LINK
    LINK <-->|"TCP/IP Socket :5000"| TCP
    TCP <--> MON
    MON <--> GUI
    TCP <--> SVC
    SVC <-->|"JDBC · HikariCP Pool :3306"| DB
    SVC -.->|"HTTPS REST + Failover"| AI
```

### 2.2. Sơ đồ quy trình khám bệnh thực tế (Clinical Workflow)

```mermaid
flowchart LR
    A["1. Bệnh nhân đặt lịch 30p\n(Bản thân / Người thân)\nChặn trùng giờ PATIENT_CONFLICT"] --> B["2. Lễ tân / Admin\nCheck-in 1 chạm (hoặc Walk-in)\nCấp số thứ tự hàng đợi"]
    B --> C["3. Bác sĩ gọi số 1 chạm\n(Tự nhận phòng) → Bắt đầu khám\n(Hỗ trợ Requeue / Hủy chờ)"]
    C --> D["4. Ghi khám & Chẩn đoán ICD-10\n+ Chỉ định Xét nghiệm (nếu cần)"]
    D --> E["5. KTV Xét nghiệm\nTiếp nhận → Trả kết quả\n(Admin hủy được phiếu treo)"]
    E --> F["6. Hoàn thành lượt khám\n(Chặn nếu thiếu chẩn đoán\nhoặc còn XN chưa xong)"]
    F --> G["7. Kê Đơn thuốc điện tử\nTự trừ kho + đồng bộ viện phí\n(Khóa sửa sau khi đã thu tiền)"]
    G --> H["8. Hóa đơn & VietQR\nThu phí / Hoàn tiền\n→ Bệnh nhân đánh giá sao"]
```

### 2.3. Cấu trúc cây thư mục dự án

```text
ClinicBook-Web-20261221T084004Z-1-001/
├── README.md                                  # Tài liệu tổng quan (file này)
├── clinicbook_db.sql                          # File SQL tổng hợp (25 bảng + 5 Views, import qua phpMyAdmin)
├── .gitignore                                 # Chặn đưa .env.local, target/, file tạm lên Git
├── .idea/runConfigurations/                   # 4 nút chạy sẵn trong IntelliJ IDEA
│   ├── ClinicBook_Main.xml                    # ▶ Chạy 1 máy (TCP + Web + Swing Server GUI)
│   ├── ClinicBook_TCP_Server.xml              # ▶ Chạy Máy 1 Server (TCP 0.0.0.0:5000 + Swing GUI)
│   ├── ClinicBook_Web_Client.xml              # ▶ Chạy Máy 2 Client (Web Gateway :8080)
│   └── ClinicBook_Tests.xml                   # ▶ Chạy JUnit 5 Unit Tests
└── ClinicBook-Web/
    ├── pom.xml                                # Cấu hình Maven (Java 17, Gson, MySQL JDBC, HikariCP, BCrypt, JUnit 5)
    ├── .env.example                           # Mẫu biến môi trường (copy sang .env.local)
    ├── README.md                              # Tài liệu kỹ thuật chi tiết module Java
    ├── database/                              # 11 file SQL khởi tạo & nâng cấp tuần tự (01 → 11)
    └── src/
        ├── main/java/com/clinicbook/          # 18 lớp Java Backend + TCP Server + Swing Server Monitor
        ├── main/resources/web/                # 7 file Frontend (HTML5, CSS3, ES Modules JS)
        └── test/java/com/clinicbook/          # Kiểm thử đơn vị JUnit 5
```

---

## 3. Chức năng nằm ở file nào? (Ánh xạ đầy đủ)

### 3.1. Backend Java ([`ClinicBook-Web/src/main/java/com/clinicbook/`](ClinicBook-Web/src/main/java/com/clinicbook/))

| Tệp mã nguồn | Nhóm chức năng chính |
| :--- | :--- |
| [`Main.java`](ClinicBook-Web/src/main/java/com/clinicbook/Main.java) | Điểm khởi chạy chương trình; đọc `.env.local` & biến môi trường; rẽ nhánh 3 chế độ `all` / `tcp` / `web`; tự phát hiện IP LAN IPv4 động; mở `ServerMonitorGui` (Máy 1) hoặc `ClientLauncherGui` (Máy 2). |
| [`ServerRuntime.java`](ClinicBook-Web/src/main/java/com/clinicbook/ServerRuntime.java) | Bộ quản lý vòng đời Khởi Động / Dừng / Đổi IP & Port trực tiếp (`start`, `stop`, `extractBindIp`, `probeTcp`) không cần tắt cửa sổ Server Console. |
| [`ClientLauncherGui.java`](ClinicBook-Web/src/main/java/com/clinicbook/ClientLauncherGui.java) | **Cửa sổ kết nối cho Máy 2** (`mode=web`): nhập IP Máy 1 + Port TCP/Web, kiểm tra kết nối tới Máy 1 và bấm 1 nút mở trình duyệt Web Client. |
| [`TcpServer.java`](ClinicBook-Web/src/main/java/com/clinicbook/TcpServer.java) | **TCP Socket Server đa luồng** (`ServerSocket :5000`, `Semaphore(128)`); quản lý danh sách `Peer` đang kết nối, phát thông báo realtime (`NOTIFICATION`), xử lý `SERVER_MONITOR` / `SERVER_KICK` / `SERVER_TOGGLE_PAUSE` / `SERVER_CLEAR_LOGS`, thu hồi phiên (`AUTH_REVOKED`). |
| [`ServerMonitor.java`](ClinicBook-Web/src/main/java/com/clinicbook/ServerMonitor.java) | Bộ thu thập số liệu thời gian thực (thread-safe): đếm request OK/lỗi, độ trễ trung bình, biểu đồ 12 mốc × 10 giây, bộ đệm 250 log gói tin gần nhất, ping MySQL, trạng thái tạm dừng bảo trì. |
| [`ServerMonitorGui.java`](ClinicBook-Web/src/main/java/com/clinicbook/ServerMonitorGui.java) | **Cửa sổ Giao diện Server Desktop (Java Swing)** hiển thị trên Máy Server: KPI trực tiếp, bảng Client đang online + nút **Ngắt phiên (Kick)**, biểu đồ lưu lượng Graphics2D, bảng log TCP lọc theo từ khóa, nút mở trình duyệt/TV/dừng Server. |
| [`WebGateway.java`](ClinicBook-Web/src/main/java/com/clinicbook/WebGateway.java) | **HTTP Web Server** (`HttpServer 0.0.0.0:8080`); phục vụ giao diện web tĩnh, API `/api/action`, `/api/session`, `/api/revision`, `/api/network-info`; cô lập phiên theo từng tab (`X-Clinic-Token`); chặn đăng nhập sai quá 8 lần/5 phút; chuyển tiếp IP thật (`_clientIp`) sang `TcpServer`. |
| [`TcpLink.java`](ClinicBook-Web/src/main/java/com/clinicbook/TcpLink.java) | **TCP Client** kết nối từ `WebGateway` tới `TcpServer`; gửi/nhận khung tin bất đồng bộ bằng `CompletableFuture`, cập nhật số hiệu phiên bản `revision` khi có thông báo đẩy từ Server. |
| [`Wire.java`](ClinicBook-Web/src/main/java/com/clinicbook/Wire.java) | Định nghĩa giao thức mạng JSON Lines UTF-8 (`Request`, `Response`, `Event`), giới hạn kích thước gói tin 256 KB chống tràn bộ nhớ. |
| [`ClinicService.java`](ClinicBook-Web/src/main/java/com/clinicbook/ClinicService.java) | Bộ định tuyến nghiệp vụ trung tâm; xác thực đăng nhập BCrypt, đăng ký tài khoản bệnh nhân mới, đổi mật khẩu, yêu cầu quên mật khẩu, phân quyền 5 vai trò (`ADMIN`, `RECEPTIONIST`, `DOCTOR`, `LAB_TECHNICIAN`, `PATIENT`), thống kê Dashboard & nhật ký Audit. |
| [`Booking.java`](ClinicBook-Web/src/main/java/com/clinicbook/Booking.java) | Chia khung giờ trống 30 phút (`sliceSlots`), kiểm tra trùng giờ bác sĩ/phòng/bệnh nhân (`PATIENT_CONFLICT`), tạo/đổi/xác nhận/hủy lịch khám (hỗ trợ khám hộ người thân `relativeId` & hủy lịch đã Check-in còn đang chờ), quản lý ca trực bác sĩ (`SCHEDULE_SAVE`, `SCHEDULE_BULK_CREATE`). |
| [`Workflow.java`](ClinicBook-Web/src/main/java/com/clinicbook/Workflow.java) | Chu trình tại phòng khám: Tiếp đón Walk-in thông minh, Check-in 1 chạm cấp số thứ tự, Hủy số chờ (`QUEUE_CANCEL`), Đưa lại hàng đợi (`QUEUE_REQUEUE`), Bác sĩ gọi số tự nhận phòng (`QUEUE_CALL`), Bắt đầu/Ghi chẩn đoán ICD-10/Hoàn thành khám (`VISIT_*` có ràng buộc y khoa), Xét nghiệm (`LAB_*`), Kê đơn thuốc tự trừ/hoàn kho & đồng bộ hóa đơn (`PRESCRIPTION_*`), Bảng chờ TV công khai, Bệnh sử bệnh nhân. |
| [`BillingAndReviews.java`](ClinicBook-Web/src/main/java/com/clinicbook/BillingAndReviews.java) | Tự động tính và cập nhật viện phí (công khám + xét nghiệm + tiền thuốc), lập hóa đơn sau khi hoàn thành khám, thu phí (`CASH`/`BANK_QR`/`CARD`/`INSURANCE`), hoàn tiền (kèm thông báo), đánh giá bác sĩ 1–5 sao, hệ thống thông báo chuông (`notifications`). |
| [`Catalog.java`](ClinicBook-Web/src/main/java/com/clinicbook/Catalog.java) | Cổng thông tin công khai (`PUBLIC_PORTAL`), tra cứu danh mục dùng chung (`LOOKUPS`), quản lý Bệnh nhân, Người thân, Bác sĩ, Chuyên khoa, Phòng khám, Tài khoản, Loại xét nghiệm, Kho thuốc, Cài đặt phòng khám (ẩn khóa bí mật), duyệt yêu cầu đặt lại mật khẩu. |
| [`AiAssistant.java`](ClinicBook-Web/src/main/java/com/clinicbook/AiAssistant.java) | **Trợ lý AI thống nhất**: gọi Google Gemini (`gemini-3.5-flash-lite` với cơ chế tự động failover khi 404/503) hoặc OpenAI API; nạp dữ liệu bác sĩ/giá khám/xét nghiệm/lịch trực thật từ MySQL; fallback trả lời từ tri thức nội bộ khi chưa nhập key; tóm tắt phiếu trước khám chống bịa đặt. |
| [`AppointmentIntake.java`](ClinicBook-Web/src/main/java/com/clinicbook/AppointmentIntake.java) | Quản lý Phiếu tự khai triệu chứng trước khám của bệnh nhân (lưu triệu chứng, thời gian khởi phát, thuốc đang dùng, dị ứng) và kích hoạt AI tóm tắt cho bác sĩ. |
| [`OpenAiIntake.java`](ClinicBook-Web/src/main/java/com/clinicbook/OpenAiIntake.java) | Bộ kiểm chứng nghiêm ngặt (`verify`) trích dẫn tóm tắt AI trước khám: đảm bảo mọi câu AI trích xuất đều tồn tại nguyên văn trong lời khai của bệnh nhân (chống ảo giác AI). |
| [`EmailNotifier.java`](ClinicBook-Web/src/main/java/com/clinicbook/EmailNotifier.java) | Gửi email SMTP bất đồng bộ tùy chọn (chào mừng đăng ký, thông báo lịch khám) khi Admin cấu hình SMTP trong `clinic_settings`. |
| [`Database.java`](ClinicBook-Web/src/main/java/com/clinicbook/Database.java) | Quản lý bể kết nối **HikariCP** tới MariaDB/MySQL, thực thi giao dịch ACID (`READ COMMITTED`, tự động rollback khi lỗi), hàm `pingMs()` kiểm tra sức khỏe DB. |
| [`Input.java`](ClinicBook-Web/src/main/java/com/clinicbook/Input.java) & [`Fault.java`](ClinicBook-Web/src/main/java/com/clinicbook/Fault.java) | Kiểm tra hợp lệ dữ liệu đầu vào (độ dài chuỗi, ngày/giờ múi giờ Việt Nam `Asia/Ho_Chi_Minh`, số nguyên, enum) và ngoại lệ nghiệp vụ có mã lỗi rõ ràng. |

### 3.2. Frontend Web ([`ClinicBook-Web/src/main/resources/web/`](ClinicBook-Web/src/main/resources/web/))

| Tệp mã nguồn | Nhóm chức năng chính |
| :--- | :--- |
| [`index.html`](ClinicBook-Web/src/main/resources/web/index.html) | Khung HTML5 Single-Page App: Cổng công khai `#portal`, Màn hình TV `#tv-display`, Đăng nhập/Đăng ký `#login`, Không gian làm việc `#workspace`, Trang Trợ lý AI `#gemini-page`, hộp thoại Phiếu trước khám & Modal in ấn. |
| [`app.js`](ClinicBook-Web/src/main/resources/web/app.js) | Điều phối toàn bộ ứng dụng web: quản lý Token độc lập từng tab (`sessionStorage`), Light/Dark Mode, Polling realtime mỗi 2.5s, Slot Picker 30 phút, Modal Phiếu QR / Hóa đơn VietQR / Đơn thuốc điện tử / Bệnh sử / Đánh giá sao, **Trang Admin Giám sát Server + Biểu đồ lưu lượng SVG + Kick từ xa**. |
| [`screens.js`](ClinicBook-Web/src/main/resources/web/screens.js) | Định nghĩa cấu hình **21 màn hình** theo 5 vai trò (Tổng quan, Lịch khám, Hàng đợi, Lượt khám & Bệnh án, Xét nghiệm, Hóa đơn & Thu phí, Trợ lý AI, Hồ sơ bệnh nhân & người thân, Bác sĩ, Lịch làm việc, Chuyên khoa, Phòng khám, Danh mục XN, Kho thuốc, Đánh giá, Tài khoản, Quên mật khẩu, Cài đặt, **Giám sát Server**, Nhật ký). |
| [`portal.js`](ClinicBook-Web/src/main/resources/web/portal.js) | Giao diện **Cổng thông tin công khai** (tìm bác sĩ/chuyên khoa, xem lịch trống 30p trước khi đăng nhập) và **Bảng chờ TV công khai** (`#tv-queue`, tự làm mới mỗi 5 giây, ẩn một phần tên bệnh nhân bảo vệ quyền riêng tư). |
| [`chat.js`](ClinicBook-Web/src/main/resources/web/chat.js) | Giao diện **Chat AI ClinicBook** dùng chung cho cả nút nổi **Hỏi AI** góc dưới phải và trang **Trợ lý AI** toàn màn hình, đồng bộ lịch sử chat, hiển thị trạng thái kết nối Gemini/OpenAI. |
| [`icons.js`](ClinicBook-Web/src/main/resources/web/icons.js) | Bộ biểu tượng SVG nội tuyến sắc nét và bộ sinh mã **QR SVG thuần** cho phiếu khám điện tử / fallback VietQR offline. |
| [`styles.css`](ClinicBook-Web/src/main/resources/web/styles.css) | Hệ thống giao diện Responsive (Desktop + Mobile `390px` dạng Card không tràn ngang), **Light / Dark Mode**, bố cục in ấn `@media print` cho Phiếu QR, Đơn thuốc, Hóa đơn, Phiếu xét nghiệm. |

### 3.3. Kiểm thử & Script SQL

| Tệp mã nguồn | Nhóm chức năng chính |
| :--- | :--- |
| [`ClinicBookUnitTest.java`](ClinicBook-Web/src/test/java/com/clinicbook/ClinicBookUnitTest.java) | 10 ca kiểm thử JUnit 5: validate `Input`, giao thức `Wire`, kiểm chứng chống bịa đặt `OpenAiIntake`, chia slot & phát hiện `PATIENT_CONFLICT` trong `Booking`, `BCrypt`, ưu tiên provider & che khóa `AiAssistant`, tri thức nội bộ AI, thống kê/lưu lượng/tạm dừng `ServerMonitor`, chuẩn hóa IP lắng nghe `ServerRuntime`, và suy luận link LAN/Local theo `bindIp`. |
| [`clinicbook_db.sql`](clinicbook_db.sql) | Bản xuất chuẩn đầy đủ 25 bảng + 5 Views + dữ liệu demo sạch (đã ẩn khóa API bí mật), dùng để Import 1 bước qua **XAMPP phpMyAdmin**. |
| [`ClinicBook-Web/database/01..11`](ClinicBook-Web/database/) | 11 file migration theo lịch sử phát triển (khởi tạo schema `01`, dữ liệu mẫu `02`, khóa & nâng cấp `03..10`, sửa logic khám hộ người thân `11_fix_clinical_logic.sql`). |

---

## 4. Giải thích chi tiết 25 Bảng & 5 View trong Database (`clinicbook_db`)

### 4.1. Sơ đồ quan hệ thực thể cốt lõi (ER Diagram)

```mermaid
erDiagram
    users ||--o| patients : "tài khoản BN"
    users ||--o| doctors : "tài khoản BS"
    specialties ||--o{ doctors : "chuyên khoa"
    patients ||--o{ patient_relatives : "người thân"
    doctors ||--o{ doctor_schedules : "ca trực"
    rooms ||--o{ doctor_schedules : "phòng trực"
    patients ||--o{ appointments : "đặt lịch"
    patient_relatives o|--o{ appointments : "khám hộ (relative_id)"
    doctors ||--o{ appointments : "phụ trách"
    rooms ||--o{ appointments : "tại phòng"
    appointments ||--o| appointment_intakes : "phiếu trước khám"
    appointments ||--o{ appointment_logs : "lịch sử trạng thái"
    appointments ||--o| queue_tickets : "check-in cấp số"
    queue_counters ||--o{ queue_tickets : "đánh số phòng/ngày"
    queue_tickets ||--o| visits : "lượt khám"
    visits ||--o{ lab_orders : "chỉ định XN"
    lab_tests ||--o{ lab_orders : "loại XN"
    lab_orders ||--o| lab_results : "kết quả XN"
    visits ||--o| prescriptions : "đơn thuốc"
    prescriptions ||--o{ prescription_items : "chi tiết thuốc"
    medicines o|--o{ prescription_items : "trừ tồn kho"
    appointments ||--o| invoices : "hóa đơn viện phí"
    appointments ||--o| doctor_reviews : "đánh giá BS"
```

### 4.2. Giải thích chi tiết từng bảng (25 bảng InnoDB)

#### Nhóm 1 — Tài khoản, Phân quyền & Bảo mật (3 bảng)
1. **`users`**: Lưu toàn bộ tài khoản đăng nhập hệ thống (`id`, `username`, `display_name`, `password_hash` mã hóa BCrypt, `role`: `ADMIN`/`RECEPTIONIST`/`DOCTOR`/`LAB_TECHNICIAN`/`PATIENT`, `status`: `ACTIVE`/`LOCKED`).
2. **`password_reset_requests`**: Lưu các yêu cầu quên mật khẩu gửi từ màn hình đăng nhập (`user_id`, `username`, `phone`, `reason`, `status`: `PENDING`/`RESOLVED`/`REJECTED`, `resolved_by`) để Admin duyệt và cấp lại mật khẩu mới.
3. **`audit_logs`**: Nhật ký kiểm toán ghi lại mọi hành động tạo/sửa/xóa quan trọng của người dùng (`actor_user_id`, `action`, `entity_type`, `entity_id`, `request_id`, `created_at`).

#### Nhóm 2 — Danh mục Phòng khám & Lịch trực (5 bảng)
4. **`specialties`**: Danh mục chuyên khoa (`id`, `code`, `name`, `description`, `is_active`), ví dụ Nội tổng quát, Tim mạch, Nhi khoa, Tai Mũi Họng, Da liễu.
5. **`rooms`**: Danh mục phòng khám vật lý (`id`, `code` như `P101`, `name`, `location`, `is_active`).
6. **`doctors`**: Hồ sơ bác sĩ (`id`, `user_id`, `code`, `full_name`, `specialty_id`, `degree`, `experience_years`, `consultation_fee`, `bio`, `avatar_color`, `avatar_url`, `phone`, `email`, `is_active`).
7. **`doctor_schedules`**: Lịch phân ca trực của từng bác sĩ tại từng phòng theo ngày (`doctor_id`, `room_id`, `work_date`, `start_time`, `end_time`, `is_active`). Là nguồn để hệ thống tự chia khung giờ 30 phút và kiểm tra chống trùng ca.
8. **`clinic_settings`**: Bảng cấu hình động dạng `setting_key` – `setting_value` (tên/địa chỉ/hotline phòng khám, giờ làm việc, thời lượng slot 30 phút, cấu hình ngân hàng VietQR, khóa AI `gemini_api_key` / `openai_api_key`, cấu hình SMTP).

#### Nhóm 3 — Hồ sơ Bệnh nhân & Người thân (2 bảng)
9. **`patients`**: Hồ sơ bệnh nhân (`id`, `user_id`, `code` như `BN-...`, `full_name`, `date_of_birth`, `gender`, `phone`, `email`, `address`, `is_active`).
10. **`patient_relatives`**: Hồ sơ người thân do bệnh nhân lưu sẵn để đặt lịch khám hộ (`patient_id`, `full_name`, `relationship` như Con/Cha/Mẹ, `date_of_birth`, `gender`, `phone`, `notes` tiền sử/dị ứng).

#### Nhóm 4 — Đặt lịch & Điều phối Hàng đợi (5 bảng)
11. **`appointments`**: Bảng trung tâm lưu mọi lịch hẹn và tiếp đón Walk-in (`code` dạng `LH-...`/`WL-...`, `patient_id`, `relative_id` FK tới `patient_relatives`, `doctor_id`, `specialty_id`, `room_id`, `appointment_date`, `start_time`, `end_time`, `reason`, `status`: `PENDING`/`CONFIRMED`/`CHECKED_IN`/`IN_PROGRESS`/`COMPLETED`/`CANCELLED`/`NO_SHOW`, `version` khóa lạc quan chống ghi đè).
12. **`appointment_intakes`**: Phiếu tự khai trước khám gắn 1–1 với lịch hẹn (`appointment_id`, `symptoms`, `onset`, `medications`, `allergies`, `consent_given`) làm dữ liệu gốc cho AI tóm tắt.
13. **`appointment_logs`**: Nhật ký vòng đời của từng lịch khám (`appointment_id`, `actor_user_id`, `action`, `before_data`, `after_data` dạng JSON) phục vụ truy vết minh bạch.
14. **`queue_counters`**: Bộ đếm số thứ tự an toàn đa luồng theo từng phòng và từng ngày (`room_id`, `queue_date`, `last_number`), được khóa `FOR UPDATE` khi Check-in/Walk-in để không bao giờ trùng số.
15. **`queue_tickets`**: Vé số thứ tự chờ khám trong ngày (`appointment_id`, `room_id`, `queue_date`, `ticket_number`, `status`: `WAITING`/`CALLED`/`IN_PROGRESS`/`COMPLETED`/`SKIPPED`, `checked_in_by`).

#### Nhóm 5 — Khám bệnh, Cận lâm sàng, Đơn thuốc & Kho thuốc (7 bảng)
16. **`visits`**: Hồ sơ lượt khám thực tế của bác sĩ gắn 1–1 với `queue_tickets` (`queue_ticket_id`, `status`: `IN_PROGRESS`/`COMPLETED`, `examination_content`, `diagnosis`, `icd_code`, `follow_up_date`, `notes`, `started_at`, `ended_at`).
17. **`lab_tests`**: Danh mục loại xét nghiệm cận lâm sàng (`code`, `name`, `price`, `unit`, `reference_range`, `description`, `is_active`).
18. **`lab_orders`**: Phiếu chỉ định xét nghiệm bác sĩ tạo trong lượt khám (`visit_id`, `lab_test_id`, `instructions`, `status`: `PENDING`/`PROCESSING`/`COMPLETED`/`CANCELLED`, `assigned_to`, `cancellation_reason`).
19. **`lab_results`**: Kết quả xét nghiệm do Kỹ thuật viên trả (`lab_order_id`, `reported_by`, `result_text`, `reported_at`).
20. **`medicines`**: Danh mục & tồn kho thuốc phòng khám (`code`, `name`, `unit`, `unit_price`, `stock_qty`, `default_dosage`, `is_active`). Tự động trừ kho khi kê đơn và cảnh báo Admin khi tồn kho ≤ 20.
21. **`prescriptions`**: Đầu phiếu đơn thuốc điện tử gắn 1–1 với lượt khám (`visit_id`, `doctor_id`, `notes`, `created_at`, `updated_at`).
22. **`prescription_items`**: Từng dòng thuốc trong đơn (`prescription_id`, `medicine_id`, `medicine_name`, `unit`, `dosage`, `quantity`, `unit_price`) dùng để in đơn thuốc và cộng tự động vào tiền thuốc trên hóa đơn.

#### Nhóm 6 — Viện phí, Đánh giá & Thông báo (3 bảng)
23. **`invoices`**: Hóa đơn thanh toán gắn 1–1 với lịch khám đã hoàn thành (`code` dạng `HD-...`, `appointment_id`, `patient_id`, `consultation_fee`, `lab_fee`, `medicine_fee`, `total_amount`, `payment_method`: `CASH`/`BANK_QR`/`CARD`/`INSURANCE`, `status`: `UNPAID`/`PAID`/`REFUNDED`, `paid_by`, `paid_at`, `notes`).
24. **`doctor_reviews`**: Đánh giá chất lượng khám của bệnh nhân sau khi hoàn thành lượt khám (`appointment_id`, `doctor_id`, `patient_id`, `rating` 1–5 sao, `comment`).
25. **`notifications`**: Hộp thông báo chuông thời gian thực cho từng người dùng (`user_id`, `event_type`, `title`, `message`, `payload`, `is_read`, `read_at`, `created_at`).

### 4.3. Giải thích 5 SQL Views tổng hợp

| Tên View | Chức năng truy vấn nhanh |
| :--- | :--- |
| **`v_appointments_detail`** | Ghép sẵn `appointments` + `patients` + `doctors` + `specialties` + `rooms` để truy vấn danh sách lịch khám rõ ràng, giảm lặp JOIN. |
| **`v_queue_board`** | Ghép `queue_tickets` với `v_appointments_detail` phục vụ màn hình Hàng đợi và Bảng chờ TV công khai (`#tv-queue`). |
| **`v_lab_order_summary`** | Ghép `lab_orders` + `lab_tests` + `visits` + `queue_tickets` + `appointments` + `patients` + `lab_results` cho KTV Xét nghiệm, Bác sĩ và Bệnh nhân tra cứu kết quả. |
| **`v_daily_statistics`** | Thống kê theo ngày: tổng lịch, lịch chờ/xác nhận/hủy/hoàn thành, tổng lượt khám hoàn tất và số chỉ định xét nghiệm (dùng cho biểu đồ Dashboard Admin). |
| **`v_revenue_daily`** | Tổng hợp doanh thu hóa đơn theo ngày (`invoice_count`, `paid_revenue` đã thu, `unpaid_amount` chưa thu). |

---

## 5. Danh sách 12 tài khoản Demo

> Mật khẩu mặc định chung cho toàn bộ tài khoản demo: **`ClinicBook@Demo17`**

| Vai trò | Tên đăng nhập | Mật khẩu | Ghi chú |
| :--- | :--- | :--- | :--- |
| **Quản trị viên (Admin)** | `admin` | `ClinicBook@Demo17` | Toàn quyền quản trị, Cài đặt API Key AI, **Giám sát Server & Kick phiên**, Hoàn tiền, Duyệt quên mật khẩu |
| **Lễ tân** | `reception1`, `reception2` | `ClinicBook@Demo17` | Tiếp đón Walk-in, Check-in 1 chạm, Hủy/Gọi lại số chờ, Xác nhận/Đổi lịch, Thu phí VietQR |
| **Bác sĩ** | `doctor1` → `doctor5` | `ClinicBook@Demo17` | Gọi số 1 chạm, Khám & Chẩn đoán ICD-10, Xem AI tóm tắt trước khám, Chỉ định XN, Kê & in đơn thuốc |
| **Kỹ thuật viên XN** | `lab1` | `ClinicBook@Demo17` | Tiếp nhận chỉ định xét nghiệm, nhập & in trả kết quả cận lâm sàng |
| **Bệnh nhân** | `patient1`, `patient2` | `ClinicBook@Demo17` | Đặt lịch 30p (cho bản thân / người thân), Phiếu QR, Khai trước khám, Xem đơn thuốc/hóa đơn, Đánh giá, Chat AI |
| **Tài khoản bị khóa** | `patient_locked` | `ClinicBook@Demo17` | Dùng để kiểm thử cơ chế chặn đăng nhập tài khoản `LOCKED` |

> Xem thêm tài liệu kỹ thuật chi tiết tại: [**`ClinicBook-Web/README.md`**](ClinicBook-Web/README.md)
