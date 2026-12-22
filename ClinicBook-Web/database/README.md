# ClinicBook · Giai đoạn 2

Bộ SQL tạo cơ sở dữ liệu `clinicbook_db` cho thiết kế Client–Server ở Giai đoạn 1. Gói gồm 16 bảng InnoDB, bốn view, hai stored procedure chỉ đọc, dữ liệu demo và 15 phép kiểm tra SQL. Backend Java sẽ dùng hợp đồng bên dưới khi triển khai JDBC.

## Cài đặt

Sử dụng MySQL 8.0.16 trở lên trong nhánh 8.x để MySQL thực thi các ràng buộc `CHECK`. phpMyAdmin là công cụ import. Kiểm tra `SELECT VERSION()` trên kết nối trước khi chạy để biết máy chủ thực tế. XAMPP có thể cung cấp MariaDB trong mục được ghi là MySQL. [Tài liệu MySQL về CHECK](https://dev.mysql.com/doc/refman/8.0/en/create-table-check-constraints.html)

Tài khoản import cần quyền tạo database, bảng, index, view và routine, cùng quyền chèn, đọc và chạy routine tương ứng trong `clinicbook_db`. Tài khoản JDBC runtime chỉ cần quyền đọc và ghi nghiệp vụ cần thiết. Cấp thêm `EXECUTE` nếu DAO gọi procedure. Do view và routine dùng `SQL SECURITY INVOKER`, tài khoản runtime cần quyền đọc trên các đối tượng mà chúng truy cập.

| Thứ tự | File | Nội dung và kết quả |
|---|---|---|
| 1 | [01_create_database.sql](01_create_database.sql) | Tạo `clinicbook_db` với `utf8mb4`. |
| 2 | [02_create_tables.sql](02_create_tables.sql) | Tạo 16 bảng InnoDB theo thứ tự phụ thuộc FK, với PK, UNIQUE, ENUM và CHECK. |
| 3 | [03_create_indexes.sql](03_create_indexes.sql) | Tạo index cho tìm kiếm, kiểm tra giao khoảng theo bác sĩ/phòng, hàng đợi và nhật ký. |
| 4 | [04_insert_sample_data.sql](04_insert_sample_data.sql) | Nạp dữ liệu demo trong một transaction. Ngày hôm qua, hôm nay và ngày mai tính tại lúc import theo giờ Việt Nam. |
| 5 | [05_create_views.sql](05_create_views.sql) | Tạo view lịch hẹn, hàng đợi, tóm tắt xét nghiệm và thống kê ngày. |
| 6 | [06_create_procedures.sql](06_create_procedures.sql) | Tạo procedure hàng đợi theo phòng/ngày và thống kê theo khoảng ngày. |
| 7 | [07_test_queries.sql](07_test_queries.sql) | Kiểm tra schema và số liệu mẫu, rồi gọi hai procedure. Dự kiến 15 dòng `PASS`. |

### phpMyAdmin và MySQL Workbench

1. Trong phpMyAdmin, mở cấp máy chủ, chọn **Import**, chọn file **01** và định dạng **SQL**. Giữ mã hóa tệp là UTF-8. Nếu database đã được cấp sẵn và tài khoản thiếu quyền tạo database, xác nhận tên là `clinicbook_db` rồi bắt đầu ở file **02**.
2. Chọn `clinicbook_db` ở thanh bên. Import từng file **02** đến **07** theo thứ tự, xem kết quả sau mỗi lần. Hai procedure chỉ có thân một câu `SELECT`, nên file **06** dùng dấu chấm phẩy chuẩn của công cụ import.
3. Trong Workbench, dùng **File → Open SQL Script** và chạy toàn bộ từng file theo cùng thứ tự. Với CLI, chạy `mysql --default-character-set=utf8mb4 -u <installer_user> -p` rồi dùng lệnh `SOURCE` cho từng file theo thứ tự. Mỗi file từ **02** chọn database bằng `USE`.
4. Với dữ liệu mới import, phòng P101 của bác sĩ BS001 có hai phiếu hôm nay, số 1 rồi số 2. Procedure thống kê ba ngày trả lần lượt **7** lịch, **1** chờ xác nhận, **1** đã xác nhận, **1** đã hủy, **1** lịch hoàn thành, **1** lượt hoàn thành và **2** yêu cầu xét nghiệm. Khoảng rỗng trả các số đếm bằng 0.

Dùng database trống cho lần import đầy đủ. Các file **02–04** có đối tượng và ID mẫu cố định, nên chạy lại trên dữ liệu cũ sẽ báo lỗi bảng, index hoặc khóa trùng. DDL MySQL có thể đã được áp dụng một phần nếu quá trình import bị ngắt. Nếu cần giữ dữ liệu đang có, xác định câu cuối đã chạy và áp dụng tiếp các câu còn thiếu. Chỉ khởi tạo lại trên database demo có thể bỏ.

Nếu thấy lỗi FK, kiểm tra thứ tự nạp và chạy lại từ schema trống hoặc từ câu bị lỗi với dữ liệu cha đã có. Nếu file **06** báo lỗi quyền, kiểm tra quyền `CREATE ROUTINE` và quyền thay thế các routine đã tồn tại. Lỗi ở file **07** trả mã phép kiểm và số đếm thực tế để đối chiếu. Các phép kiểm đếm theo bộ mẫu được thiết kế cho lần import mới.

## Tài khoản demo

Mật khẩu chung của bộ demo là **`ClinicBook@Demo17`**. Mỗi tài khoản có BCrypt cost 12 với salt riêng. Đây là tài khoản ứng dụng cho Backend ClinicBook, tách khỏi tài khoản kết nối MySQL.

| Username | Vai trò | Liên kết hoặc trạng thái |
|---|---|---|
| `admin` | ADMIN | Hoạt động |
| `reception1`, `reception2` | RECEPTIONIST | Hoạt động |
| `doctor1`, `doctor2`, `doctor3` | DOCTOR | BS001, BS002, BS003 |
| `lab1` | LAB_TECHNICIAN | Hoạt động |
| `patient1`, `patient2` | PATIENT | BN001, BN002 |
| `patient_locked` | PATIENT | BN003, khóa để kiểm thử đăng nhập |

BN004 là hồ sơ mẫu do lễ tân quản lý, chưa liên kết tài khoản.

## Hợp đồng cho Backend Java 17

Tất cả tên bảng, cột và giá trị ENUM trong **02** là tên chuẩn của lớp Repository. DTO JSON có thể dùng camelCase, với ánh xạ tường minh tại Repository hoặc mapper. Ví dụ, `appointments.appointment_date` → `appointmentDate` và `queue_tickets.ticket_number` → `ticketNumber`.

| Miền | Bảng và cột liên kết chính |
|---|---|
| Xác thực | `users.id`, `username`, `display_name`, `password_hash`, `role`, `status`. Lấy hồ sơ qua `patients.user_id` hoặc `doctors.user_id`. Password hash chỉ dùng tại Server. |
| Danh mục | `patients`, `doctors`, `specialties`, `rooms`, `lab_tests` dùng `id`, `code`, `is_active`. `patients.full_name` và `doctors.full_name` khác tên cột `name` của các danh mục. `doctors.specialty_id` là chuyên khoa hiện hành. |
| Ca làm | `doctor_schedules.doctor_id`, `room_id`, `work_date`, `start_time`, `end_time`, `is_active`. |
| Lịch khám | `appointments.patient_id`, `doctor_id`, `specialty_id`, `room_id`, `appointment_date`, `start_time`, `end_time`, `reason`, `status`, `version`, `created_by`. `version` bắt đầu từ 0 và tăng mỗi khi lịch thay đổi. |
| Hàng đợi và lượt khám | `queue_counters(room_id, queue_date)` giữ `last_number`. Phiếu dùng `queue_tickets.appointment_id`, `room_id`, `queue_date`, `ticket_number`, `checked_in_by`, `status`. Lượt khám dùng `visits.queue_ticket_id`, `examination_content`, `notes`, `started_at`, `ended_at`, `status`. |
| Xét nghiệm | `lab_orders.visit_id`, `lab_test_id`, `assigned_to`, `status`, `instructions`, `cancellation_reason`. Kết quả dùng `lab_results.lab_order_id`, `reported_by`, `result_text` và `reported_at`. |
| Lịch sử và đồng bộ | `appointment_logs.appointment_id`, `actor_user_id`, `action`, `before_data`, `after_data`. `notifications.user_id`, `event_type`, `payload`. `audit_logs.actor_user_id`, `entity_type`, `entity_id`, `action`, `request_id`, `details`. |

- **Kiểu JDBC.** Ánh xạ `BIGINT` có dấu sang `long` hoặc `Long`, `INT` sang `int`, `DATE` sang `LocalDate`, `TIME` sang `LocalTime` và `DATETIME` sang `LocalDateTime`. Lấy giá trị nullable dưới dạng nullable. Đọc và ghi ENUM theo chuỗi chính xác trong **02**. Dùng chuỗi JSON và Gson để ánh xạ các cột JSON.
- **Ngày giờ.** Thiết lập session JDBC dùng `+07:00` để giá trị mặc định `CURRENT_TIMESTAMP` khớp giờ nghiệp vụ `Asia/Ho_Chi_Minh`. Ca và lịch dùng khoảng nửa mở, nằm trong một ngày. Chạy kết nối ghi ở strict SQL mode để sai kiểu hoặc sai ENUM trả lỗi.
- **Khóa và mã định danh.** Lấy ID tự tăng bằng JDBC generated keys. Ứng dụng cấp mã nghiệp vụ duy nhất cho hồ sơ và lịch. Dùng cờ `is_active` để ngừng hoạt động danh mục, và `users.status` để khóa tài khoản. Tồn tại hồ sơ liên kết, đúng vai trò và quyền xem bản ghi được xác thực tại Service.
- **Lịch và chống trùng.** Mọi thao tác ghi ảnh hưởng việc đặt lịch dùng transaction JDBC ở `READ COMMITTED` và cùng quy ước khóa. Khóa các dòng bác sĩ bằng PK theo ID tăng, rồi các dòng phòng theo ID tăng, trước khi khóa và kiểm tra phiên bản lịch hiện có. Đổi lịch khóa cả tài nguyên cũ lẫn mới. Trong giao dịch, kiểm tra ca chứa trọn khung giờ và xét hai điều kiện `existing.start_time < new_end`, `existing.end_time > new_start`. Kiểm tra riêng theo bác sĩ và phòng, bỏ qua lịch `CANCELLED` và bản ghi đang đổi. Thao tác dừng hoặc đổi danh mục phải phối hợp qua khóa bác sĩ/phòng liên quan khi làm thay đổi tính hợp lệ của lịch. [MySQL InnoDB Locking Reads](https://dev.mysql.com/doc/refman/8.0/en/innodb-locking-reads.html)
- **Hàng đợi.** Trong cùng transaction, khóa bác sĩ rồi lịch. Nếu lịch đã có phiếu, trả phiếu hiện tại. Nếu chưa, tạo dòng bộ đếm ở mốc 0 khi cần bằng một upsert, khóa dòng theo PK ghép, tăng số, tạo phiếu và cập nhật trạng thái lịch. FK ghép đảm bảo phòng/ngày trên phiếu khớp lịch. Gọi bệnh nhân và cập nhật lượt khám cũng khóa bác sĩ trước khi chọn hoặc cập nhật phiếu.
- **Xét nghiệm.** Lấy bác sĩ phụ trách qua `lab_orders → visits → queue_tickets → appointments`. Kỹ thuật viên nhận việc bằng cách gán `assigned_to`. Ghi kết quả và chuyển `COMPLETED` trong một transaction. Khi hủy, Server lưu lý do cho cả trường hợp bác sĩ hủy `PENDING` và kỹ thuật viên hủy `PROCESSING`.
- **Nhật ký và đồng bộ.** Lưu nhật ký lịch và sự kiện theo tài khoản nhận trong transaction nghiệp vụ. Server đẩy notification qua Socket sau commit. Payload chỉ chứa định danh cần tải lại. Kiểm tra quyền lại khi Client truy vấn view hoặc bảng thông qua Server.
- **Thống kê.** `sp_statistics_by_range` nhận ngày đầu tính bao gồm và cận cuối tính loại trừ. Lịch nhóm theo ngày hẹn, lượt hoàn thành theo ngày kết thúc, yêu cầu xét nghiệm theo ngày tạo. `confirmed_count` chỉ đếm trạng thái hiện tại `CONFIRMED`. Tổng bệnh nhân và bác sĩ lấy từ `patients` và `doctors`. Tỷ lệ hoàn thành hoặc hủy lấy số lịch ở trạng thái tương ứng chia cho tổng lịch trong kỳ, quy về 0 khi mẫu số bằng 0.

Các file **02–03** thiết lập ràng buộc và index ở MySQL. Các quy tắc cần kiểm tra qua nhiều dòng hoặc theo quyền được thực hiện trong giao dịch của Server. Stored procedure phục vụ đọc và đối chiếu, còn các giao dịch chống trùng và cấp số thuộc luồng JDBC nghiệp vụ. Bộ SQL có thể dùng độc lập để chuẩn bị môi trường Backend.

## Kết quả kiểm tra

- MySQL Community Server **8.4.13** thực thi thành công bảy file trên database mới. Các câu lệnh được tách bằng bộ import SQL của **phpMyAdmin 5.2.1**. File **07** trả **15/15 PASS**.
- Xác minh cả 10 hash BCrypt bằng mật khẩu demo và một mật khẩu sai. MySQL từ chối ca giờ rỗng, FK bệnh nhân sai, số hàng đợi trùng, phòng trên phiếu lệch lịch, lượt hoàn thành thiếu giờ kết thúc, yêu cầu đang xử lý thiếu người nhận và kết quả xét nghiệm bị nhập lần thứ hai.
- Hai kết nối MySQL xác nhận giao dịch thứ hai phải chờ khóa dòng bác sĩ và thấy lịch giao nhau ngay sau khi giao dịch đầu commit. Đây là phép kiểm ở tầng database. Kiểm thử JDBC và tranh lịch qua hai JavaFX Client thực hiện trong giai đoạn tích hợp.

