-- phpMyAdmin SQL Dump
-- version 5.2.1
-- https://www.phpmyadmin.net/
--
-- Máy chủ: 127.0.0.1
-- Thời gian đã tạo: Th12 21, 2026 lúc 03:39 PM
-- Phiên bản máy phục vụ: 10.4.32-MariaDB
-- Phiên bản PHP: 8.2.12

SET SQL_MODE = "NO_AUTO_VALUE_ON_ZERO";
START TRANSACTION;
SET time_zone = "+00:00";


/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!40101 SET NAMES utf8mb4 */;

--
-- Cơ sở dữ liệu: `clinicbook_db`
--

DELIMITER $$
--
-- Thủ tục
--
CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_queue_by_room_date` (IN `p_room_id` BIGINT, IN `p_queue_date` DATE, IN `p_doctor_id` BIGINT)  READS SQL DATA SQL SECURITY INVOKER SELECT queue_ticket_id, queue_date, ticket_number, queue_status, appointment_id,
       appointment_status, patient_id, patient_name, doctor_id, doctor_name,
       room_id, room_code, room_name, checked_in_at
FROM v_queue_board
WHERE room_id = p_room_id
  AND queue_date = p_queue_date
  AND (p_doctor_id IS NULL OR doctor_id = p_doctor_id)
ORDER BY ticket_number$$

CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_statistics_by_range` (IN `p_from_date` DATE, IN `p_to_date_exclusive` DATE)  READS SQL DATA SQL SECURITY INVOKER SELECT COALESCE(SUM(appointment_count), 0) AS appointment_count,
       COALESCE(SUM(pending_count), 0) AS pending_count,
       COALESCE(SUM(confirmed_count), 0) AS confirmed_count,
       COALESCE(SUM(cancelled_count), 0) AS cancelled_count,
       COALESCE(SUM(completed_appointment_count), 0) AS completed_appointment_count,
       COALESCE(SUM(completed_visit_count), 0) AS completed_visit_count,
       COALESCE(SUM(lab_order_count), 0) AS lab_order_count
FROM v_daily_statistics
WHERE activity_date >= p_from_date AND activity_date < p_to_date_exclusive$$

DELIMITER ;

-- --------------------------------------------------------

--
-- Cấu trúc bảng cho bảng `appointments`
--

CREATE TABLE `appointments` (
  `id` bigint(20) NOT NULL,
  `code` varchar(24) NOT NULL,
  `patient_id` bigint(20) NOT NULL,
  `doctor_id` bigint(20) NOT NULL,
  `specialty_id` bigint(20) NOT NULL,
  `room_id` bigint(20) NOT NULL,
  `appointment_date` date NOT NULL,
  `start_time` time NOT NULL,
  `end_time` time NOT NULL,
  `reason` varchar(500) NOT NULL,
  `status` enum('PENDING','CONFIRMED','CHECKED_IN','IN_PROGRESS','COMPLETED','CANCELLED','NO_SHOW') NOT NULL DEFAULT 'PENDING',
  `version` int(11) NOT NULL DEFAULT 0,
  `created_by` bigint(20) NOT NULL,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ;

--
-- Đang đổ dữ liệu cho bảng `appointments`
--

INSERT INTO `appointments` (`id`, `code`, `patient_id`, `doctor_id`, `specialty_id`, `room_id`, `appointment_date`, `start_time`, `end_time`, `reason`, `status`, `version`, `created_by`, `created_at`, `updated_at`) VALUES
(1, 'LH-DEMO-001', 1, 1, 1, 1, '2026-12-20', '08:00:00', '08:30:00', 'Lượt khám đã hoàn thành', 'COMPLETED', 4, 8, '2026-12-19 15:00:00', '2026-12-20 08:25:00'),
(2, 'LH-DEMO-002', 2, 1, 1, 1, '2026-12-21', '08:00:00', '08:30:00', 'Lịch đã check-in tại quầy', 'COMPLETED', 4, 2, '2026-12-19 15:00:00', '2026-12-21 19:48:00'),
(3, 'LH-DEMO-003', 4, 1, 1, 1, '2026-12-21', '08:30:00', '09:00:00', 'Lịch đã check-in tại quầy', 'CHECKED_IN', 2, 3, '2026-12-19 15:00:00', '2026-12-21 19:24:32'),
(4, 'LH-DEMO-004', 2, 1, 1, 1, '2026-12-22', '08:00:00', '08:30:00', 'Lịch chờ xác nhận', 'PENDING', 0, 9, '2026-12-19 15:00:00', '2026-12-19 15:00:00'),
(5, 'LH-DEMO-005', 3, 2, 2, 2, '2026-12-22', '09:00:00', '09:30:00', 'Lịch đã xác nhận', 'CONFIRMED', 1, 2, '2026-12-19 15:00:00', '2026-12-21 19:24:32'),
(6, 'LH-DEMO-006', 4, 1, 1, 1, '2026-12-22', '08:00:00', '08:30:00', 'Lịch đã hủy trước giờ khám', 'CANCELLED', 1, 2, '2026-12-19 15:00:00', '2026-12-21 19:24:32'),
(7, 'LH-DEMO-007', 3, 2, 2, 2, '2026-12-20', '08:30:00', '09:00:00', 'Bệnh nhân vắng khi được gọi', 'NO_SHOW', 3, 2, '2026-12-19 15:00:00', '2026-12-20 08:40:00'),
(8, 'LH-E37E5B7ED7B843B', 1, 1, 1, 1, '2026-12-22', '09:30:00', '10:00:00', 'Đổi giờ kiểm thử', 'CANCELLED', 3, 8, '2026-12-21 19:47:58', '2026-12-21 19:48:01'),
(9, 'WL-0A22628015', 1, 4, 4, 4, '2026-12-21', '08:00:00', '08:15:00', 'Kiểm thử tiếp đón Walk-in tại quầy', 'COMPLETED', 4, 2, '2026-12-21 20:21:35', '2026-12-21 20:25:07'),
(10, 'WL-C2C06F0B9C', 1, 4, 4, 4, '2026-12-21', '08:15:00', '08:30:00', 'Kiểm thử tiếp đón Walk-in tại quầy', 'COMPLETED', 4, 2, '2026-12-21 20:25:05', '2026-12-21 20:30:33'),
(11, 'WL-2B099BD64D', 1, 4, 4, 4, '2026-12-21', '08:30:00', '08:45:00', 'Kiểm thử tiếp đón Walk-in tại quầy', 'CHECKED_IN', 2, 2, '2026-12-21 20:30:32', '2026-12-21 20:30:32');

-- --------------------------------------------------------

--
-- Cấu trúc bảng cho bảng `appointment_intakes`
--

CREATE TABLE `appointment_intakes` (
  `appointment_id` bigint(20) NOT NULL,
  `symptoms` varchar(1500) NOT NULL,
  `onset` varchar(300) DEFAULT NULL,
  `medications` varchar(500) DEFAULT NULL,
  `allergies` varchar(500) DEFAULT NULL,
  `ai_consent` tinyint(1) NOT NULL DEFAULT 0,
  `revision` int(10) UNSIGNED NOT NULL DEFAULT 1,
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Đang đổ dữ liệu cho bảng `appointment_intakes`
--

INSERT INTO `appointment_intakes` (`appointment_id`, `symptoms`, `onset`, `medications`, `allergies`, `ai_consent`, `revision`, `updated_at`) VALUES
(8, 'Ho khan nhẹ 2 ngày', 'Hôm kia', 'Không', 'Không', 1, 1, '2026-12-21 12:47:58');

-- --------------------------------------------------------

--
-- Cấu trúc bảng cho bảng `appointment_logs`
--

CREATE TABLE `appointment_logs` (
  `id` bigint(20) NOT NULL,
  `appointment_id` bigint(20) NOT NULL,
  `actor_user_id` bigint(20) NOT NULL,
  `action` enum('CREATED','CONFIRMED','RESCHEDULED','CANCELLED','CHECKED_IN','VISIT_STARTED','VISIT_COMPLETED','NO_SHOW') NOT NULL,
  `before_data` longtext CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL CHECK (json_valid(`before_data`)),
  `after_data` longtext CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (json_valid(`after_data`)),
  `created_at` datetime NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Đang đổ dữ liệu cho bảng `appointment_logs`
--

INSERT INTO `appointment_logs` (`id`, `appointment_id`, `actor_user_id`, `action`, `before_data`, `after_data`, `created_at`) VALUES
(1, 1, 8, 'CREATED', NULL, '{\"status\": \"PENDING\", \"appointmentDate\": \"2026-12-20\", \"doctorId\": 1, \"roomId\": 1}', '2026-12-19 15:00:00'),
(2, 2, 2, 'CREATED', NULL, '{\"status\": \"PENDING\", \"appointmentDate\": \"2026-12-21\", \"doctorId\": 1, \"roomId\": 1}', '2026-12-19 15:00:00'),
(3, 3, 3, 'CREATED', NULL, '{\"status\": \"PENDING\", \"appointmentDate\": \"2026-12-21\", \"doctorId\": 1, \"roomId\": 1}', '2026-12-19 15:00:00'),
(4, 4, 9, 'CREATED', NULL, '{\"status\": \"PENDING\", \"appointmentDate\": \"2026-12-22\", \"doctorId\": 1, \"roomId\": 1}', '2026-12-19 15:00:00'),
(5, 5, 2, 'CREATED', NULL, '{\"status\": \"PENDING\", \"appointmentDate\": \"2026-12-22\", \"doctorId\": 2, \"roomId\": 2}', '2026-12-19 15:00:00'),
(6, 6, 2, 'CREATED', NULL, '{\"status\": \"PENDING\", \"appointmentDate\": \"2026-12-22\", \"doctorId\": 1, \"roomId\": 1}', '2026-12-19 15:00:00'),
(7, 7, 2, 'CREATED', NULL, '{\"status\": \"PENDING\", \"appointmentDate\": \"2026-12-20\", \"doctorId\": 2, \"roomId\": 2}', '2026-12-19 15:00:00'),
(8, 1, 2, 'CONFIRMED', '{\"status\": \"PENDING\"}', '{\"status\": \"CONFIRMED\"}', '2026-12-19 15:00:00'),
(9, 1, 2, 'CHECKED_IN', '{\"status\": \"CONFIRMED\"}', '{\"status\": \"CHECKED_IN\"}', '2026-12-20 07:55:00'),
(10, 1, 4, 'VISIT_STARTED', '{\"status\": \"CHECKED_IN\"}', '{\"status\": \"IN_PROGRESS\"}', '2026-12-20 08:00:00'),
(11, 1, 4, 'VISIT_COMPLETED', '{\"status\": \"IN_PROGRESS\"}', '{\"status\": \"COMPLETED\"}', '2026-12-20 08:25:00'),
(12, 2, 2, 'CONFIRMED', '{\"status\": \"PENDING\"}', '{\"status\": \"CONFIRMED\"}', '2026-12-19 15:00:00'),
(13, 2, 2, 'CHECKED_IN', '{\"status\": \"CONFIRMED\"}', '{\"status\": \"CHECKED_IN\"}', '2026-12-21 19:24:32'),
(14, 3, 3, 'CONFIRMED', '{\"status\": \"PENDING\"}', '{\"status\": \"CONFIRMED\"}', '2026-12-19 15:00:00'),
(15, 3, 3, 'CHECKED_IN', '{\"status\": \"CONFIRMED\"}', '{\"status\": \"CHECKED_IN\"}', '2026-12-21 19:24:32'),
(16, 5, 2, 'CONFIRMED', '{\"status\": \"PENDING\"}', '{\"status\": \"CONFIRMED\"}', '2026-12-21 19:24:32'),
(17, 6, 2, 'CANCELLED', '{\"status\": \"PENDING\"}', '{\"status\": \"CANCELLED\"}', '2026-12-21 19:24:32'),
(18, 7, 2, 'CONFIRMED', '{\"status\": \"PENDING\"}', '{\"status\": \"CONFIRMED\"}', '2026-12-19 15:00:00'),
(19, 7, 2, 'CHECKED_IN', '{\"status\": \"CONFIRMED\"}', '{\"status\": \"CHECKED_IN\"}', '2026-12-20 08:20:00'),
(20, 7, 5, 'NO_SHOW', '{\"status\": \"CHECKED_IN\"}', '{\"status\": \"NO_SHOW\"}', '2026-12-20 08:40:00'),
(21, 8, 8, 'CREATED', NULL, '{\"doctorId\": 1, \"specialtyId\": 1, \"roomId\": 1, \"appointmentDate\": \"2026-12-22\", \"startTime\": \"09:00:00\", \"endTime\": \"09:30:00\", \"status\": \"PENDING\"}', '2026-12-21 19:47:58'),
(22, 8, 2, 'CONFIRMED', '{\"status\":\"PENDING\"}', '{\"status\":\"CONFIRMED\"}', '2026-12-21 19:47:59'),
(23, 2, 4, 'VISIT_STARTED', '{\"status\":\"CHECKED_IN\"}', '{\"status\":\"IN_PROGRESS\"}', '2026-12-21 19:47:59'),
(24, 2, 4, 'VISIT_COMPLETED', '{\"status\":\"IN_PROGRESS\"}', '{\"status\":\"COMPLETED\"}', '2026-12-21 19:48:00'),
(25, 8, 8, 'RESCHEDULED', '{\"doctorId\": 1, \"specialtyId\": 1, \"roomId\": 1, \"appointmentDate\": \"2026-12-22\", \"startTime\": \"09:00:00\", \"endTime\": \"09:30:00\", \"status\": \"CONFIRMED\"}', '{\"doctorId\": 1, \"specialtyId\": 1, \"roomId\": 1, \"appointmentDate\": \"2026-12-22\", \"startTime\": \"09:30:00\", \"endTime\": \"10:00:00\", \"status\": \"PENDING\"}', '2026-12-21 19:48:01'),
(26, 8, 8, 'CANCELLED', '{\"status\":\"PENDING\"}', '{\"status\":\"CANCELLED\"}', '2026-12-21 19:48:01'),
(27, 9, 2, 'CREATED', NULL, '{\"status\":\"CONFIRMED\",\"walkIn\":true}', '2026-12-21 20:21:35'),
(28, 9, 2, 'CHECKED_IN', '{\"status\":\"CONFIRMED\"}', '{\"status\":\"CHECKED_IN\"}', '2026-12-21 20:21:36'),
(29, 10, 2, 'CREATED', NULL, '{\"status\":\"CONFIRMED\",\"walkIn\":true}', '2026-12-21 20:25:05'),
(30, 10, 2, 'CHECKED_IN', '{\"status\":\"CONFIRMED\"}', '{\"status\":\"CHECKED_IN\"}', '2026-12-21 20:25:05'),
(31, 9, 13, 'VISIT_STARTED', '{\"status\":\"CHECKED_IN\"}', '{\"status\":\"IN_PROGRESS\"}', '2026-12-21 20:25:06'),
(32, 9, 13, 'VISIT_COMPLETED', '{\"status\":\"IN_PROGRESS\"}', '{\"status\":\"COMPLETED\"}', '2026-12-21 20:25:07'),
(33, 11, 2, 'CREATED', NULL, '{\"walkIn\":true,\"status\":\"CONFIRMED\"}', '2026-12-21 20:30:32'),
(34, 11, 2, 'CHECKED_IN', '{\"status\":\"CONFIRMED\"}', '{\"status\":\"CHECKED_IN\"}', '2026-12-21 20:30:32'),
(35, 10, 13, 'VISIT_STARTED', '{\"status\":\"CHECKED_IN\"}', '{\"status\":\"IN_PROGRESS\"}', '2026-12-21 20:30:33'),
(36, 10, 13, 'VISIT_COMPLETED', '{\"status\":\"IN_PROGRESS\"}', '{\"status\":\"COMPLETED\"}', '2026-12-21 20:30:33');

-- --------------------------------------------------------

--
-- Cấu trúc bảng cho bảng `audit_logs`
--

CREATE TABLE `audit_logs` (
  `id` bigint(20) NOT NULL,
  `actor_user_id` bigint(20) NOT NULL,
  `action` varchar(50) NOT NULL,
  `entity_type` varchar(50) NOT NULL,
  `entity_id` bigint(20) DEFAULT NULL,
  `request_id` varchar(80) DEFAULT NULL,
  `details` longtext CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL CHECK (json_valid(`details`)),
  `created_at` datetime NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Đang đổ dữ liệu cho bảng `audit_logs`
--

INSERT INTO `audit_logs` (`id`, `actor_user_id`, `action`, `entity_type`, `entity_id`, `request_id`, `details`, `created_at`) VALUES
(1, 1, 'DEMO_DATA_IMPORTED', 'DATABASE', NULL, NULL, '{\"dataset\": \"clinicbook-demo\"}', '2026-12-21 19:24:32'),
(3, 8, 'APPOINTMENT_CREATE', 'APPOINTMENT', 8, '54c5f40b-8d7f-4002-a5a0-0afd24eb7b1f', NULL, '2026-12-21 19:47:58'),
(4, 8, 'INTAKE_SAVE', 'INTAKE', 8, '3df30798-4bf3-4b06-8cc2-e43f4749dbb4', NULL, '2026-12-21 19:47:58'),
(5, 2, 'APPOINTMENT_CONFIRM', 'APPOINTMENT', 8, 'c316d35d-7ef8-4323-8ac3-e1057020b96c', NULL, '2026-12-21 19:47:59'),
(6, 2, 'QUEUE_CHECK_IN', 'QUEUE', 2, '6cfd1fcb-96c5-4313-8e85-e1d7105271b4', NULL, '2026-12-21 19:47:59'),
(7, 4, 'QUEUE_CALL', 'QUEUE', 2, '6f43d3f2-9e84-48db-a68f-2d5606ae7a74', NULL, '2026-12-21 19:47:59'),
(8, 4, 'VISIT_START', 'VISIT', 2, 'd2eebe0c-0dd9-425e-b6b4-bd3a45276432', NULL, '2026-12-21 19:47:59'),
(9, 4, 'VISIT_SAVE', 'VISIT', 2, '567bb134-de87-4c4e-877d-0f55a6a96780', NULL, '2026-12-21 19:47:59'),
(10, 4, 'VISIT_COMPLETE', 'VISIT', 2, '6558bd5e-641f-4775-a970-180fb6f91ab1', NULL, '2026-12-21 19:48:00'),
(11, 8, 'PATIENT_SAVE', 'PATIENT', 1, '766b575c-f97f-45a1-8311-58f3ab88462b', NULL, '2026-12-21 19:48:01'),
(12, 8, 'APPOINTMENT_RESCHEDULE', 'APPOINTMENT', 8, '398b58c7-ecec-4daa-94e2-9a28a5f38807', NULL, '2026-12-21 19:48:01'),
(13, 8, 'APPOINTMENT_CANCEL', 'APPOINTMENT', 8, '6db32275-bfdd-4881-8b3d-4706813ea6e4', NULL, '2026-12-21 19:48:01'),
(14, 2, 'WALKIN_CREATE', 'WALKIN', 5, '03f2b6c7-61dd-40e1-8f26-47072691ba30', NULL, '2026-12-21 20:21:36'),
(15, 8, 'RELATIVE_SAVE', 'RELATIVE', 2, '10acf7ee-7f0f-46d2-a051-e82fdc34fbcc', NULL, '2026-12-21 20:21:38'),
(16, 1, 'LAB_TEST_SAVE', 'LAB', 6, '03c43817-226c-4759-abd2-6868056cf8b2', NULL, '2026-12-21 20:21:38'),
(17, 1, 'MEDICINE_SAVE', 'MEDICINE', 8, '889cd54b-7e51-43e7-b2d0-b0d388752265', NULL, '2026-12-21 20:21:38'),
(18, 1, 'CATALOG_DISABLE', 'CATALOG', 6, 'e7d97a4e-162a-494a-b3f6-8c3aae89a91c', NULL, '2026-12-21 20:21:38'),
(19, 1, 'CATALOG_ENABLE', 'CATALOG', 6, '2f1dad94-a211-443e-80c6-8d0a9ed0401d', NULL, '2026-12-21 20:21:38'),
(20, 1, 'SCHEDULE_BULK_CREATE', 'SCHEDULE', 5, '7b26c359-5a68-48a5-8bb3-2526b545c4db', NULL, '2026-12-21 20:21:38'),
(21, 8, 'AUTH_CHANGE_PASSWORD', 'USER', 8, '623b7b60-24c3-437b-8952-f223f5fa8775', NULL, '2026-12-21 20:21:39'),
(22, 8, 'AUTH_CHANGE_PASSWORD', 'USER', 8, 'a6f40d1c-a791-42ec-9f86-5b7cf49aa667', NULL, '2026-12-21 20:21:41'),
(23, 1, 'LAB_TEST_SAVE', 'LAB', 7, '518d798c-0dfa-4f8b-98c5-55c83ef7bce4', NULL, '2026-12-21 20:22:51'),
(24, 1, 'MEDICINE_SAVE', 'MEDICINE', 9, 'd8a6b02f-b461-498e-b035-69273cafb236', NULL, '2026-12-21 20:22:51'),
(25, 2, 'WALKIN_CREATE', 'WALKIN', 6, 'f277d966-bfd7-44e6-977b-2b317ee441e6', NULL, '2026-12-21 20:25:05'),
(26, 13, 'QUEUE_CALL', 'QUEUE', 5, '749da786-764a-4bca-a691-175a49530340', NULL, '2026-12-21 20:25:06'),
(27, 13, 'VISIT_START', 'VISIT', 3, '040db75c-144b-47f3-863a-0e4c30e9b65f', NULL, '2026-12-21 20:25:06'),
(28, 13, 'VISIT_SAVE', 'VISIT', 3, '31356328-af98-491a-85fd-b3eb0f1335bb', NULL, '2026-12-21 20:25:06'),
(29, 13, 'LAB_CREATE', 'LAB', 3, '73713dc0-c903-4576-a0ba-e63c9a84825e', NULL, '2026-12-21 20:25:06'),
(30, 7, 'LAB_ACCEPT', 'LAB', 3, 'bb7ead09-6a59-43f4-a6c2-629acf79f5cc', NULL, '2026-12-21 20:25:07'),
(31, 7, 'LAB_COMPLETE', 'LAB', 3, '847a479b-e638-4cd7-892d-bce9ed4683bc', NULL, '2026-12-21 20:25:07'),
(32, 13, 'PRESCRIPTION_SAVE', 'PRESCRIPTION', 2, 'ab970952-3604-4e79-a418-5afd180b1e7d', NULL, '2026-12-21 20:25:07'),
(33, 13, 'VISIT_COMPLETE', 'VISIT', 3, '9ded240b-79df-4022-bb4c-5e8ab46fd5f4', NULL, '2026-12-21 20:25:07'),
(34, 8, 'REVIEW_CREATE', 'REVIEW', 2, '9ce97803-bc7d-4fc8-8c16-0c683639e603', NULL, '2026-12-21 20:25:07'),
(35, 8, 'RELATIVE_SAVE', 'RELATIVE', 3, '9eadee4d-3a98-4989-bdb3-3ee52002792e', NULL, '2026-12-21 20:25:07'),
(36, 2, 'INVOICE_PAY', 'INVOICE', 2, '8435bc67-3583-42d4-aaa2-0fe2df4dedf0', NULL, '2026-12-21 20:25:07'),
(37, 1, 'LAB_TEST_SAVE', 'LAB', 11, 'a80bb474-d705-42bd-8074-b9b251a4030e', NULL, '2026-12-21 20:25:07'),
(38, 1, 'MEDICINE_SAVE', 'MEDICINE', 17, 'ebed6232-54c6-4414-b825-5029e46c15fc', NULL, '2026-12-21 20:25:07'),
(39, 1, 'CATALOG_DISABLE', 'CATALOG', 11, '243c68ca-f8ce-40c4-b22d-4109cc812552', NULL, '2026-12-21 20:25:07'),
(40, 1, 'CATALOG_ENABLE', 'CATALOG', 11, '98896048-746e-4a4d-91f7-a839f26d16a7', NULL, '2026-12-21 20:25:07'),
(41, 1, 'SCHEDULE_BULK_CREATE', 'SCHEDULE', 5, '9833d80b-7b66-4770-8d6c-91f5666ae859', NULL, '2026-12-21 20:25:08'),
(42, 8, 'AUTH_CHANGE_PASSWORD', 'USER', 8, 'eebdcbce-9a35-4b42-b334-435fac3b2eae', NULL, '2026-12-21 20:25:10'),
(43, 8, 'AUTH_CHANGE_PASSWORD', 'USER', 8, '1fa6b879-438b-4aa7-bd85-7811b53b2ee9', NULL, '2026-12-21 20:25:15'),
(44, 2, 'WALKIN_CREATE', 'WALKIN', 7, '877ce0fd-cf62-47a8-bd91-f6197d0f1edf', NULL, '2026-12-21 20:30:32'),
(45, 13, 'QUEUE_CALL', 'QUEUE', 6, 'c6d392a1-410b-4e5f-9341-6e51665a1621', NULL, '2026-12-21 20:30:33'),
(46, 13, 'VISIT_START', 'VISIT', 4, '291234ca-7964-4cfc-8c4e-3402b9cdb083', NULL, '2026-12-21 20:30:33'),
(47, 13, 'VISIT_SAVE', 'VISIT', 4, 'd5bc2bd4-bc50-453e-8d43-a4d65adf7810', NULL, '2026-12-21 20:30:33'),
(48, 13, 'LAB_CREATE', 'LAB', 4, '613a190b-fa6d-48f0-9dad-bb07b4747d49', NULL, '2026-12-21 20:30:33'),
(49, 7, 'LAB_ACCEPT', 'LAB', 4, '560fb7c1-7806-4255-8f85-13e940db57bf', NULL, '2026-12-21 20:30:33'),
(50, 7, 'LAB_COMPLETE', 'LAB', 4, 'c13ec901-0ddf-4420-875a-ed7797bc2bf8', NULL, '2026-12-21 20:30:33'),
(51, 13, 'PRESCRIPTION_SAVE', 'PRESCRIPTION', 3, '8a282d3b-31f5-4e9f-baf5-364ed138140b', NULL, '2026-12-21 20:30:33'),
(52, 13, 'VISIT_COMPLETE', 'VISIT', 4, '0647ac16-eade-4f25-aa6b-8111501c7f9b', NULL, '2026-12-21 20:30:33'),
(53, 8, 'REVIEW_CREATE', 'REVIEW', 3, 'd669621e-550d-41fe-ba65-c11eb44132a5', NULL, '2026-12-21 20:30:34'),
(54, 8, 'RELATIVE_SAVE', 'RELATIVE', 4, '38ffcde5-6250-407d-88be-27b129790ea3', NULL, '2026-12-21 20:30:34'),
(55, 2, 'INVOICE_PAY', 'INVOICE', 3, '34d322eb-3da8-4b9f-8765-260b545e55a2', NULL, '2026-12-21 20:30:34'),
(56, 1, 'LAB_TEST_SAVE', 'LAB', 12, 'dfb1359e-2863-4f2e-b3cc-0f53b6e11cd3', NULL, '2026-12-21 20:30:34'),
(57, 1, 'MEDICINE_SAVE', 'MEDICINE', 18, 'aea9d22f-f7ff-4b9c-b278-4d007a3994d6', NULL, '2026-12-21 20:30:34'),
(58, 1, 'CATALOG_DISABLE', 'CATALOG', 12, 'c33c53f7-2ab5-40b2-bc87-7d8a257a69c6', NULL, '2026-12-21 20:30:34'),
(59, 1, 'CATALOG_ENABLE', 'CATALOG', 12, '4d639add-fbe1-4221-8714-bfaa6821d42c', NULL, '2026-12-21 20:30:34'),
(60, 1, 'SCHEDULE_BULK_CREATE', 'SCHEDULE', 5, '0685d82f-f609-4ec0-94d2-cb320ef9de7f', NULL, '2026-12-21 20:30:34'),
(61, 8, 'AUTH_CHANGE_PASSWORD', 'USER', 8, 'b8ea0e58-6952-4166-a4f9-4a0c1c2f8572', NULL, '2026-12-21 20:30:35'),
(62, 8, 'AUTH_CHANGE_PASSWORD', 'USER', 8, '440b30c7-0a27-4f3b-a02b-1ad4391669d7', NULL, '2026-12-21 20:30:36'),
(63, 15, 'AUTH_REGISTER', 'USER', 15, '6d080c51-872f-4223-8030-15a64c7f6c82', NULL, '2026-12-21 20:38:53'),
(64, 1, 'SETTINGS_SAVE', 'SETTINGS', 1, 'e5d724e7-31f0-4607-bebb-172e4bbca9d0', NULL, '2026-12-21 21:32:01'),
(65, 1, 'SETTINGS_SAVE', 'SETTINGS', 1, '5f1feb05-4901-44fd-b506-b6b19967fb82', NULL, '2026-12-21 21:32:02'),
(66, 1, 'PASSWORD_RESET_RESOLVE', 'PASSWORD', 1, '6493a14e-7bff-4949-902a-cf35ebe4eeef', NULL, '2026-12-21 21:32:02'),
(67, 1, 'USER_RESET_PASSWORD', 'USER', 9, '3087829b-183c-48c1-b4fe-a3b4c3d9f030', NULL, '2026-12-21 21:32:03'),
(68, 4, 'PRESCRIPTION_SAVE', 'PRESCRIPTION', 5, '0aab4b6d-7f62-480a-89b3-5838be21be99', NULL, '2026-12-21 21:32:04'),
(69, 4, 'PRESCRIPTION_SAVE', 'PRESCRIPTION', 5, 'b407b083-79e7-4bfb-9f6d-b38e6f3805c9', NULL, '2026-12-21 21:32:04'),
(70, 1, 'DOCTOR_SAVE', 'DOCTOR', 1, 'ef35a57f-5691-49d1-a76f-62772f857836', NULL, '2026-12-21 21:32:04'),
(71, 1, 'DOCTOR_SAVE', 'DOCTOR', 1, '19b6942e-7e0b-46b3-9d4e-1f6d16d7ac60', NULL, '2026-12-21 21:32:04'),
(72, 1, 'SETTINGS_SAVE', 'SETTINGS', 1, '66db87c2-66b0-4e2f-8459-19b7322f0373', NULL, '2026-12-21 21:32:58'),
(73, 1, 'SETTINGS_SAVE', 'SETTINGS', 1, 'a5d1f1d9-72bd-4ba0-bfd5-7795c6afebab', NULL, '2026-12-21 21:32:58'),
(74, 1, 'PASSWORD_RESET_RESOLVE', 'PASSWORD', 2, 'db59b9b8-a023-4ab0-8622-b7d10305c966', NULL, '2026-12-21 21:32:59'),
(75, 1, 'USER_RESET_PASSWORD', 'USER', 9, '11a6b6c5-5d67-43a9-a84f-05f982b8af5a', NULL, '2026-12-21 21:33:00'),
(76, 4, 'PRESCRIPTION_SAVE', 'PRESCRIPTION', 5, '6323b8e0-47d4-4473-9d6a-14de3d7d4277', NULL, '2026-12-21 21:33:01'),
(77, 4, 'PRESCRIPTION_SAVE', 'PRESCRIPTION', 5, '988eca31-0e51-4c19-bd1b-fa318263df60', NULL, '2026-12-21 21:33:01'),
(78, 4, 'PRESCRIPTION_SAVE', 'PRESCRIPTION', 5, 'e1405fcc-0018-4ab0-ace0-f78acc6ee060', NULL, '2026-12-21 21:33:01'),
(79, 1, 'DOCTOR_SAVE', 'DOCTOR', 1, '33dba547-84f3-4100-a3cb-9826f4813c68', NULL, '2026-12-21 21:33:01'),
(80, 1, 'DOCTOR_SAVE', 'DOCTOR', 1, '30187930-fbe2-47a3-bc95-7951ee6af371', NULL, '2026-12-21 21:33:01'),
(81, 1, 'SETTINGS_SAVE', 'SETTINGS', 1, '7c936ff9-ce69-4c35-9a4e-cc63bc8fc5ac', NULL, '2026-12-21 21:37:28'),
(82, 1, 'SETTINGS_SAVE', 'SETTINGS', 1, '0dbba954-7fe1-4411-8697-482b1374a32b', NULL, '2026-12-21 21:37:28'),
(83, 1, 'PASSWORD_RESET_RESOLVE', 'PASSWORD', 3, 'fe276d5a-3b48-4f5f-b72e-b7ff71206ec7', NULL, '2026-12-21 21:37:29'),
(84, 1, 'USER_RESET_PASSWORD', 'USER', 9, '762074f1-3670-4c64-85f9-e3c27cddc7d8', NULL, '2026-12-21 21:37:30'),
(85, 4, 'PRESCRIPTION_SAVE', 'PRESCRIPTION', 5, 'e2b507d5-0fa0-4a41-8305-8bf330e57c45', NULL, '2026-12-21 21:37:30'),
(86, 4, 'PRESCRIPTION_SAVE', 'PRESCRIPTION', 5, '8bf1ce7a-29ba-4945-bad9-9c9026be8d61', NULL, '2026-12-21 21:37:30'),
(87, 4, 'PRESCRIPTION_SAVE', 'PRESCRIPTION', 5, '1cfafe82-fd2d-4005-b4f1-1fff2bc9f832', NULL, '2026-12-21 21:37:30'),
(88, 1, 'DOCTOR_SAVE', 'DOCTOR', 1, '3ac69f9a-104f-4cf4-8220-f4d6a176abd7', NULL, '2026-12-21 21:37:30'),
(89, 1, 'DOCTOR_SAVE', 'DOCTOR', 1, '0ba81fc4-3402-4f2a-8292-454c89302e05', NULL, '2026-12-21 21:37:30');

-- --------------------------------------------------------

--
-- Cấu trúc bảng cho bảng `clinic_settings`
--

CREATE TABLE `clinic_settings` (
  `setting_key` varchar(64) NOT NULL,
  `setting_value` varchar(500) NOT NULL,
  `label` varchar(120) NOT NULL,
  `updated_by` bigint(20) DEFAULT NULL,
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Đang đổ dữ liệu cho bảng `clinic_settings`
--

INSERT INTO `clinic_settings` (`setting_key`, `setting_value`, `label`, `updated_by`, `updated_at`) VALUES
('ai_model', 'gemini-3.5-flash-lite', 'Mô hình AI Chat (VD: gemini-3.5-flash-lite hoặc gpt-4.1-mini)', NULL, '2026-12-21 21:19:34'),
('ai_provider', 'auto', 'Nhà cung cấp AI Chat (auto / gemini / openai)', NULL, '2026-12-21 21:19:34'),
('bank_account', '0123456789', 'Số tài khoản nhận viện phí', 1, '2026-12-21 20:00:05'),
('bank_code', 'VCB', 'Mã ngân hàng VietQR (VD: VCB, MB, TCB, BIDV)', 1, '2026-12-21 20:00:05'),
('bank_owner', 'PHONG KHAM DA KHOA CLINICBOOK', 'Chủ tài khoản ngân hàng', 1, '2026-12-21 20:00:05'),
('clinic_address', '123 Nguyễn Văn Cừ, Quận 5, TP. Hồ Chí Minh', 'Địa chỉ phòng khám', 1, '2026-12-21 20:00:05'),
('clinic_name', 'Phòng khám Đa khoa ClinicBook', 'Tên phòng khám', 1, '2026-12-21 20:00:05'),
('clinic_phone', '1900 6868', 'Hotline hỗ trợ', 1, '2026-12-21 20:00:05'),
('gemini_api_key', '', 'Google Gemini API Key (bắt đầu bằng AIza... - nhập để bật Chat AI)', 1, '2026-12-21 21:37:28'),
('openai_api_key', '', 'OpenAI API Key (bắt đầu bằng sk-... - tùy chọn thay thế Gemini)', NULL, '2026-12-21 21:19:34'),
('slot_duration_minutes', '30', 'Thời lượng mỗi khung giờ khám (phút)', 1, '2026-12-21 20:00:05'),
('smtp_from', '', 'Email người gửi hiển thị (From)', NULL, '2026-12-21 21:19:34'),
('smtp_host', '', 'Máy chủ SMTP Email (VD: smtp.gmail.com, để trống nếu tắt)', NULL, '2026-12-21 21:19:34'),
('smtp_password', '', 'Mật khẩu ứng dụng SMTP (App Password)', NULL, '2026-12-21 21:19:34'),
('smtp_port', '587', 'Cổng SMTP (587 STARTTLS / 465 SSL)', NULL, '2026-12-21 21:19:34'),
('smtp_user', '', 'Tài khoản Email SMTP', NULL, '2026-12-21 21:19:34'),
('working_hours', '07:30 – 17:30 (Thứ 2 – Thứ 7)', 'Giờ làm việc', 1, '2026-12-21 20:00:05');

-- --------------------------------------------------------

--
-- Cấu trúc bảng cho bảng `doctors`
--

CREATE TABLE `doctors` (
  `id` bigint(20) NOT NULL,
  `user_id` bigint(20) DEFAULT NULL,
  `specialty_id` bigint(20) NOT NULL,
  `code` varchar(20) NOT NULL,
  `full_name` varchar(120) NOT NULL,
  `degree` varchar(80) NOT NULL DEFAULT 'Bác sĩ chuyên khoa',
  `experience_years` int(11) NOT NULL DEFAULT 5,
  `consultation_fee` int(11) NOT NULL DEFAULT 200000,
  `bio` varchar(600) DEFAULT NULL,
  `avatar_color` varchar(16) NOT NULL DEFAULT '#284d36',
  `avatar_url` varchar(500) DEFAULT NULL,
  `phone` varchar(25) DEFAULT NULL,
  `email` varchar(254) DEFAULT NULL,
  `is_active` tinyint(1) NOT NULL DEFAULT 1,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ;

--
-- Đang đổ dữ liệu cho bảng `doctors`
--

INSERT INTO `doctors` (`id`, `user_id`, `specialty_id`, `code`, `full_name`, `degree`, `experience_years`, `consultation_fee`, `bio`, `avatar_color`, `avatar_url`, `phone`, `email`, `is_active`, `created_at`, `updated_at`) VALUES
(1, 4, 1, 'BS001', 'Nguyễn Minh', 'BS.CKII', 14, 250000, 'Chuyên gia Nội tổng quát với hơn 14 năm kinh nghiệm khám, tầm soát bệnh lý chuyển hóa và tư vấn sức khỏe định kỳ.', '#284d36', NULL, '0910000001', 'minh@example.test', 1, '2026-12-21 19:24:32', '2026-12-21 21:37:30'),
(2, 5, 2, 'BS002', 'Trần Hà', 'ThS.BS', 11, 300000, 'Chuyên sâu Tim mạch – tăng huyết áp, rối loạn nhịp tim và siêu âm tim chẩn đoán sớm.', '#1e5b70', NULL, '0910000002', 'ha@example.test', 1, '2026-12-21 19:24:32', '2026-12-21 20:00:01'),
(3, 6, 3, 'BS003', 'Lê Linh', 'BS.CKI', 9, 220000, 'Điều trị các bệnh lý da liễu lâm sàng, dị ứng, viêm da cơ địa và chăm sóc phục hồi da y khoa.', '#6b4c7a', NULL, '0910000003', 'linh@example.test', 1, '2026-12-21 19:24:32', '2026-12-21 20:00:01'),
(4, 13, 4, 'BS004', 'Phạm Quốc Tuấn', 'TS.BS', 16, 280000, 'Tiến sĩ Nhi khoa, chuyên sâu hô hấp nhi, dinh dưỡng và theo dõi phát triển toàn diện cho trẻ nhỏ.', '#2c6e49', NULL, '0910000004', 'tuan@example.test', 1, '2026-12-21 20:00:02', '2026-12-21 20:23:27'),
(5, 12, 5, 'BS005', 'Võ Minh Thảo', 'BS.CKI', 8, 230000, 'Chuyên khám nội soi Tai – Mũi – Họng, điều trị viêm xoang mạn tính và rối loạn giấc ngủ.', '#7c4d2b', NULL, '0910000005', 'thao@example.test', 1, '2026-12-21 20:00:02', '2026-12-21 20:00:02');

-- --------------------------------------------------------

--
-- Cấu trúc bảng cho bảng `doctor_reviews`
--

CREATE TABLE `doctor_reviews` (
  `id` bigint(20) NOT NULL,
  `appointment_id` bigint(20) NOT NULL,
  `doctor_id` bigint(20) NOT NULL,
  `patient_id` bigint(20) NOT NULL,
  `rating` tinyint(4) NOT NULL,
  `comment` varchar(500) DEFAULT NULL,
  `created_at` datetime NOT NULL DEFAULT current_timestamp()
) ;

--
-- Đang đổ dữ liệu cho bảng `doctor_reviews`
--

INSERT INTO `doctor_reviews` (`id`, `appointment_id`, `doctor_id`, `patient_id`, `rating`, `comment`, `created_at`) VALUES
(1, 1, 1, 1, 5, 'Bác sĩ Minh tư vấn rất kỹ, giải thích dễ hiểu và đúng giờ hẹn.', '2026-12-21 20:00:04'),
(2, 9, 4, 1, 5, 'Bác sĩ Tuấn khám rất kỹ và tận tình!', '2026-12-21 20:25:07'),
(3, 10, 4, 1, 5, 'Bác sĩ Tuấn khám rất kỹ và tận tình!', '2026-12-21 20:30:34');

-- --------------------------------------------------------

--
-- Cấu trúc bảng cho bảng `doctor_schedules`
--

CREATE TABLE `doctor_schedules` (
  `id` bigint(20) NOT NULL,
  `doctor_id` bigint(20) NOT NULL,
  `room_id` bigint(20) NOT NULL,
  `work_date` date NOT NULL,
  `start_time` time NOT NULL,
  `end_time` time NOT NULL,
  `is_active` tinyint(1) NOT NULL DEFAULT 1,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ;

--
-- Đang đổ dữ liệu cho bảng `doctor_schedules`
--

INSERT INTO `doctor_schedules` (`id`, `doctor_id`, `room_id`, `work_date`, `start_time`, `end_time`, `is_active`, `created_at`, `updated_at`) VALUES
(1, 1, 1, '2026-12-20', '08:00:00', '12:00:00', 1, '2026-12-19 15:00:00', '2026-12-19 15:00:00'),
(2, 2, 2, '2026-12-20', '08:00:00', '12:00:00', 1, '2026-12-19 15:00:00', '2026-12-19 15:00:00'),
(3, 1, 1, '2026-12-21', '08:00:00', '12:00:00', 1, '2026-12-19 15:00:00', '2026-12-19 15:00:00'),
(4, 2, 1, '2026-12-21', '13:00:00', '17:00:00', 1, '2026-12-19 15:00:00', '2026-12-19 15:00:00'),
(5, 3, 3, '2026-12-21', '08:00:00', '12:00:00', 1, '2026-12-19 15:00:00', '2026-12-19 15:00:00'),
(6, 1, 1, '2026-12-22', '08:00:00', '12:00:00', 1, '2026-12-19 15:00:00', '2026-12-19 15:00:00'),
(7, 2, 2, '2026-12-22', '08:00:00', '12:00:00', 1, '2026-12-19 15:00:00', '2026-12-19 15:00:00'),
(8, 3, 3, '2026-12-22', '13:00:00', '17:00:00', 1, '2026-12-19 15:00:00', '2026-12-19 15:00:00'),
(9, 4, 4, '2026-12-21', '08:00:00', '12:00:00', 1, '2026-12-21 20:00:02', '2026-12-21 20:00:02'),
(10, 5, 5, '2026-12-21', '13:00:00', '17:00:00', 1, '2026-12-21 20:00:02', '2026-12-21 20:00:02'),
(11, 4, 4, '2026-12-22', '08:00:00', '12:00:00', 1, '2026-12-21 20:00:02', '2026-12-21 20:00:02'),
(12, 5, 5, '2026-12-22', '08:00:00', '12:00:00', 1, '2026-12-21 20:00:02', '2026-12-21 20:00:02'),
(13, 1, 1, '2026-12-23', '08:00:00', '12:00:00', 1, '2026-12-21 20:00:02', '2026-12-21 20:00:02'),
(14, 2, 2, '2026-12-23', '13:00:00', '17:00:00', 1, '2026-12-21 20:00:02', '2026-12-21 20:00:02'),
(15, 3, 3, '2026-12-24', '08:00:00', '12:00:00', 1, '2026-12-21 20:00:02', '2026-12-21 20:00:02'),
(16, 5, 5, '2026-12-23', '08:00:00', '12:00:00', 1, '2026-12-21 20:21:38', '2026-12-21 20:21:38'),
(17, 5, 5, '2026-12-24', '08:00:00', '12:00:00', 1, '2026-12-21 20:21:38', '2026-12-21 20:21:38'),
(18, 5, 5, '2026-12-25', '08:00:00', '12:00:00', 1, '2026-12-21 20:21:38', '2026-12-21 20:21:38'),
(19, 5, 5, '2026-12-26', '08:00:00', '12:00:00', 1, '2026-12-21 20:21:38', '2026-12-21 20:21:38'),
(20, 5, 5, '2026-12-28', '08:00:00', '12:00:00', 1, '2026-12-21 20:25:07', '2026-12-21 20:25:07'),
(21, 5, 5, '2026-12-29', '08:00:00', '12:00:00', 1, '2026-12-21 20:25:07', '2026-12-21 20:25:07'),
(22, 5, 5, '2026-12-30', '08:00:00', '12:00:00', 1, '2026-12-21 20:25:07', '2026-12-21 20:25:07'),
(23, 5, 5, '2026-12-31', '08:00:00', '12:00:00', 1, '2026-12-21 20:25:07', '2026-12-21 20:25:07');

-- --------------------------------------------------------

--
-- Cấu trúc bảng cho bảng `invoices`
--

CREATE TABLE `invoices` (
  `id` bigint(20) NOT NULL,
  `code` varchar(28) NOT NULL,
  `appointment_id` bigint(20) NOT NULL,
  `patient_id` bigint(20) NOT NULL,
  `consultation_fee` int(11) NOT NULL DEFAULT 0,
  `lab_fee` int(11) NOT NULL DEFAULT 0,
  `medicine_fee` int(11) NOT NULL DEFAULT 0,
  `total_amount` int(11) NOT NULL DEFAULT 0,
  `payment_method` enum('CASH','BANK_QR','CARD','INSURANCE') NOT NULL DEFAULT 'BANK_QR',
  `status` enum('UNPAID','PAID','REFUNDED') NOT NULL DEFAULT 'UNPAID',
  `paid_by` bigint(20) DEFAULT NULL,
  `paid_at` datetime DEFAULT NULL,
  `notes` varchar(500) DEFAULT NULL,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Đang đổ dữ liệu cho bảng `invoices`
--

INSERT INTO `invoices` (`id`, `code`, `appointment_id`, `patient_id`, `consultation_fee`, `lab_fee`, `medicine_fee`, `total_amount`, `payment_method`, `status`, `paid_by`, `paid_at`, `notes`, `created_at`, `updated_at`) VALUES
(1, 'HD-DEMO-001', 1, 1, 250000, 120000, 50000, 420000, 'BANK_QR', 'PAID', 2, '2026-12-20 20:00:04', 'Thanh toán chuyển khoản VietQR tại quầy', '2026-12-21 20:00:04', '2026-12-21 20:00:04'),
(2, 'HD-73B614EE0F', 9, 1, 280000, 120000, 27000, 427000, 'BANK_QR', 'PAID', 2, '2026-12-21 20:25:07', 'Đã nhận chuyển khoản VietQR', '2026-12-21 20:25:07', '2026-12-21 20:25:07'),
(3, 'HD-1A5D20D80F', 10, 1, 280000, 120000, 27000, 427000, 'BANK_QR', 'PAID', 2, '2026-12-21 20:30:34', 'Đã nhận chuyển khoản VietQR', '2026-12-21 20:30:33', '2026-12-21 20:30:34');

-- --------------------------------------------------------

--
-- Cấu trúc bảng cho bảng `lab_orders`
--

CREATE TABLE `lab_orders` (
  `id` bigint(20) NOT NULL,
  `visit_id` bigint(20) NOT NULL,
  `lab_test_id` bigint(20) NOT NULL,
  `assigned_to` bigint(20) DEFAULT NULL,
  `status` enum('PENDING','PROCESSING','COMPLETED','CANCELLED') NOT NULL DEFAULT 'PENDING',
  `instructions` varchar(500) DEFAULT NULL,
  `cancellation_reason` varchar(500) DEFAULT NULL,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ;

--
-- Đang đổ dữ liệu cho bảng `lab_orders`
--

INSERT INTO `lab_orders` (`id`, `visit_id`, `lab_test_id`, `assigned_to`, `status`, `instructions`, `cancellation_reason`, `created_at`, `updated_at`) VALUES
(1, 1, 1, 7, 'COMPLETED', 'Nhập báo cáo giả lập.', NULL, '2026-12-20 08:10:00', '2026-12-20 09:00:00'),
(2, 1, 2, NULL, 'PENDING', 'Yêu cầu đang chờ tiếp nhận.', NULL, '2026-12-20 08:10:00', '2026-12-20 08:10:00'),
(3, 3, 1, 7, 'COMPLETED', 'Công thức máu kiểm tra bạch cầu', NULL, '2026-12-21 20:25:06', '2026-12-21 20:25:07'),
(4, 4, 1, 7, 'COMPLETED', 'Công thức máu kiểm tra bạch cầu', NULL, '2026-12-21 20:30:33', '2026-12-21 20:30:33');

-- --------------------------------------------------------

--
-- Cấu trúc bảng cho bảng `lab_results`
--

CREATE TABLE `lab_results` (
  `id` bigint(20) NOT NULL,
  `lab_order_id` bigint(20) NOT NULL,
  `reported_by` bigint(20) NOT NULL,
  `result_text` text NOT NULL,
  `reported_at` datetime NOT NULL DEFAULT current_timestamp(),
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Đang đổ dữ liệu cho bảng `lab_results`
--

INSERT INTO `lab_results` (`id`, `lab_order_id`, `reported_by`, `result_text`, `reported_at`, `created_at`, `updated_at`) VALUES
(1, 1, 7, 'Kết quả minh họa phục vụ kiểm thử luồng gửi nhận.', '2026-12-20 09:00:00', '2026-12-20 09:00:00', '2026-12-20 09:00:00'),
(2, 3, 7, 'WBC 7.4 G/L, HGB 13.8 g/dL (Trong giới hạn bình thường)', '2026-12-21 20:25:07', '2026-12-21 20:25:07', '2026-12-21 20:25:07'),
(3, 4, 7, 'WBC 7.4 G/L, HGB 13.8 g/dL (Trong giới hạn bình thường)', '2026-12-21 20:30:33', '2026-12-21 20:30:33', '2026-12-21 20:30:33');

-- --------------------------------------------------------

--
-- Cấu trúc bảng cho bảng `lab_tests`
--

CREATE TABLE `lab_tests` (
  `id` bigint(20) NOT NULL,
  `code` varchar(20) NOT NULL,
  `name` varchar(120) NOT NULL,
  `description` varchar(500) DEFAULT NULL,
  `price` int(11) NOT NULL DEFAULT 150000,
  `unit` varchar(40) DEFAULT NULL,
  `reference_range` varchar(120) DEFAULT NULL,
  `is_active` tinyint(1) NOT NULL DEFAULT 1,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ;

--
-- Đang đổ dữ liệu cho bảng `lab_tests`
--

INSERT INTO `lab_tests` (`id`, `code`, `name`, `description`, `price`, `unit`, `reference_range`, `is_active`, `created_at`, `updated_at`) VALUES
(1, 'LAB-MAU', 'Xét nghiệm máu mô phỏng', 'Danh mục minh họa', 120000, 'G/L, g/dL', 'WBC 4.0–10.0; HGB 12.0–16.0', 1, '2026-12-21 19:24:33', '2026-12-21 20:00:02'),
(2, 'LAB-NUOC', 'Xét nghiệm nước tiểu mô phỏng', 'Danh mục minh họa', 80000, 'SG, pH', 'pH 5.0–7.5; Glucose âm tính', 1, '2026-12-21 19:24:33', '2026-12-21 20:00:02'),
(3, 'LAB-SA', 'Siêu âm ổ bụng tổng quát', 'Khảo sát gan, mật, tụy, lách, thận bằng sóng siêu âm', 250000, 'Mô tả hình ảnh', 'Cấu trúc nhu mô đồng nhất', 1, '2026-12-21 20:00:02', '2026-12-21 20:00:02'),
(4, 'LAB-ECG', 'Điện tâm đồ (ECG 12 chuyển đạo)', 'Đánh giá nhịp tim và dẫn truyền điện tim', 180000, 'lần/phút', 'Nhịp xoang đều 60–100 l/p', 1, '2026-12-21 20:00:02', '2026-12-21 20:00:02'),
(5, 'LAB-XQ', 'Chụp X-quang ngực thẳng', 'Kiểm tra hình thái phổi và bóng tim', 200000, 'Mô tả hình ảnh', 'Phổi sáng đều, không tổn thương', 1, '2026-12-21 20:00:02', '2026-12-21 20:00:02'),
(6, 'LAB-MDUONG', 'Đường huyết đói (Glucose)', NULL, 90000, 'mmol/L', '3.9 - 5.6', 1, '2026-12-21 20:21:38', '2026-12-21 20:21:38');

-- --------------------------------------------------------

--
-- Cấu trúc bảng cho bảng `medicines`
--

CREATE TABLE `medicines` (
  `id` bigint(20) NOT NULL,
  `code` varchar(20) NOT NULL,
  `name` varchar(150) NOT NULL,
  `unit` varchar(30) NOT NULL DEFAULT 'Viên',
  `default_dosage` varchar(200) DEFAULT NULL,
  `unit_price` int(11) NOT NULL DEFAULT 0,
  `stock_qty` int(11) NOT NULL DEFAULT 100,
  `is_active` tinyint(1) NOT NULL DEFAULT 1,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Đang đổ dữ liệu cho bảng `medicines`
--

INSERT INTO `medicines` (`id`, `code`, `name`, `unit`, `default_dosage`, `unit_price`, `stock_qty`, `is_active`, `created_at`, `updated_at`) VALUES
(1, 'TH-PARA500', 'Paracetamol 500mg', 'Viên', 'Uống 1 viên x 3 lần/ngày sau ăn khi sốt > 38.5°C', 2000, 490, 1, '2026-12-21 20:00:03', '2026-12-21 21:37:30'),
(2, 'TH-AMOX500', 'Amoxicillin 500mg', 'Viên', 'Uống 1 viên x 3 lần/ngày sau ăn trong 5 ngày', 4500, 300, 1, '2026-12-21 20:00:03', '2026-12-21 20:00:03'),
(3, 'TH-VITC500', 'Vitamin C 500mg', 'Viên', 'Uống 1 viên/ngày vào buổi sáng sau ăn', 3000, 400, 1, '2026-12-21 20:00:03', '2026-12-21 20:00:03'),
(4, 'TH-OMEP20', 'Omeprazole 20mg', 'Viên', 'Uống 1 viên trước ăn sáng 30 phút', 5000, 250, 1, '2026-12-21 20:00:03', '2026-12-21 20:00:03'),
(5, 'TH-CETI10', 'Cetirizine 10mg', 'Viên', 'Uống 1 viên/ngày vào buổi tối', 3500, 350, 1, '2026-12-21 20:00:03', '2026-12-21 20:00:03'),
(6, 'TH-AMLO5', 'Amlodipine 5mg', 'Viên', 'Uống 1 viên/ngày vào buổi sáng theo chỉ định', 6000, 200, 1, '2026-12-21 20:00:03', '2026-12-21 20:00:03'),
(7, 'TH-ORESOL', 'Oresol gói pha uống', 'Gói', 'Pha 1 gói với 200ml nước sôi để nguội, uống từng ngụm', 4000, 300, 1, '2026-12-21 20:00:03', '2026-12-21 20:00:03');

-- --------------------------------------------------------

--
-- Cấu trúc bảng cho bảng `notifications`
--

CREATE TABLE `notifications` (
  `id` bigint(20) NOT NULL,
  `user_id` bigint(20) NOT NULL,
  `event_type` varchar(50) NOT NULL,
  `title` varchar(160) NOT NULL DEFAULT 'Thông báo hệ thống',
  `message` varchar(500) NOT NULL DEFAULT '',
  `payload` longtext CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (json_valid(`payload`)),
  `is_read` tinyint(1) NOT NULL DEFAULT 0,
  `read_at` datetime DEFAULT NULL,
  `created_at` datetime NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Đang đổ dữ liệu cho bảng `notifications`
--

INSERT INTO `notifications` (`id`, `user_id`, `event_type`, `title`, `message`, `payload`, `is_read`, `read_at`, `created_at`) VALUES
(1, 4, 'PATIENT_CHECKED_IN', 'Cập nhật lịch khám', 'Có hoạt động mới liên quan đến phòng khám.', '{\"appointmentId\": 2}', 0, NULL, '2026-12-21 19:24:32'),
(2, 7, 'LAB_ORDER_CREATED', 'Cập nhật lịch khám', 'Có hoạt động mới liên quan đến phòng khám.', '{\"labOrderId\": 2}', 0, NULL, '2026-12-20 08:10:00'),
(3, 4, 'LAB_RESULT_UPDATED', 'Cập nhật lịch khám', 'Có hoạt động mới liên quan đến phòng khám.', '{\"labOrderId\": 1}', 0, NULL, '2026-12-20 09:00:00'),
(4, 8, 'APPOINTMENT_CREATED', 'Cập nhật lịch khám', 'Có hoạt động mới liên quan đến phòng khám.', '{}', 0, NULL, '2026-12-21 19:47:58'),
(5, 2, 'APPOINTMENT_UPDATED', 'Cập nhật lịch khám', 'Có hoạt động mới liên quan đến phòng khám.', '{}', 0, NULL, '2026-12-21 19:47:59'),
(6, 2, 'PATIENT_CHECKED_IN', 'Cập nhật lịch khám', 'Có hoạt động mới liên quan đến phòng khám.', '{}', 0, NULL, '2026-12-21 19:47:59'),
(7, 4, 'QUEUE_UPDATED', 'Cập nhật lịch khám', 'Có hoạt động mới liên quan đến phòng khám.', '{}', 0, NULL, '2026-12-21 19:47:59'),
(8, 4, 'VISIT_STARTED', 'Cập nhật lịch khám', 'Có hoạt động mới liên quan đến phòng khám.', '{}', 0, NULL, '2026-12-21 19:47:59'),
(9, 4, 'QUEUE_UPDATED', 'Cập nhật lịch khám', 'Có hoạt động mới liên quan đến phòng khám.', '{}', 0, NULL, '2026-12-21 19:47:59'),
(10, 4, 'VISIT_COMPLETED', 'Cập nhật lịch khám', 'Có hoạt động mới liên quan đến phòng khám.', '{}', 0, NULL, '2026-12-21 19:48:00'),
(11, 8, 'APPOINTMENT_UPDATED', 'Cập nhật lịch khám', 'Có hoạt động mới liên quan đến phòng khám.', '{}', 0, NULL, '2026-12-21 19:48:01'),
(12, 8, 'APPOINTMENT_CANCELLED', 'Cập nhật lịch khám', 'Có hoạt động mới liên quan đến phòng khám.', '{}', 0, NULL, '2026-12-21 19:48:01'),
(13, 8, 'QUEUE_UPDATED', 'Mời vào phòng khám – Số #1', 'Đến lượt khám của bạn! Vui lòng di chuyển vào phòng khám ngay.', '{}', 0, NULL, '2026-12-21 20:25:06'),
(14, 13, 'QUEUE_UPDATED', 'Mời vào phòng khám – Số #1', 'Đến lượt khám của bạn! Vui lòng di chuyển vào phòng khám ngay.', '{}', 0, NULL, '2026-12-21 20:25:06'),
(15, 7, 'LAB_ORDER_CREATED', 'Yêu cầu xét nghiệm mới #3', 'Bác sĩ vừa tạo chỉ định xét nghiệm mới cần tiếp nhận.', '{}', 0, NULL, '2026-12-21 20:25:06'),
(16, 8, 'LAB_RESULT_UPDATED', 'Đã có kết quả xét nghiệm #3', 'Kỹ thuật viên đã trả kết quả xét nghiệm. Bác sĩ và bệnh nhân có thể xem ngay.', '{}', 0, NULL, '2026-12-21 20:25:07'),
(17, 13, 'LAB_RESULT_UPDATED', 'Đã có kết quả xét nghiệm #3', 'Kỹ thuật viên đã trả kết quả xét nghiệm. Bác sĩ và bệnh nhân có thể xem ngay.', '{}', 0, NULL, '2026-12-21 20:25:07'),
(18, 8, 'VISIT_COMPLETED', 'Đơn thuốc điện tử đã sẵn sàng', 'Bác sĩ đã kê đơn thuốc cho lượt khám của bạn. Bạn có thể xem và in trong mục Lượt khám.', '{}', 0, NULL, '2026-12-21 20:25:07'),
(19, 8, 'VISIT_COMPLETED', 'Lượt khám đã hoàn thành', 'Bác sĩ đã hoàn tất lượt khám. Bạn có thể xem chẩn đoán, đơn thuốc, hóa đơn và gửi đánh giá.', '{}', 0, NULL, '2026-12-21 20:25:07'),
(20, 13, 'VISIT_COMPLETED', 'Lượt khám đã hoàn thành', 'Bác sĩ đã hoàn tất lượt khám. Bạn có thể xem chẩn đoán, đơn thuốc, hóa đơn và gửi đánh giá.', '{}', 0, NULL, '2026-12-21 20:25:07'),
(21, 13, 'REVIEW_CREATED', 'Đánh giá mới (5★)', 'Bác sĩ Tuấn khám rất kỹ và tận tình!', '{}', 0, NULL, '2026-12-21 20:25:07'),
(22, 8, 'INVOICE_PAID', 'Đã thanh toán hóa đơn HD-73B614EE0F', 'Thanh toán 427.000đ thành công.', '{}', 0, NULL, '2026-12-21 20:25:07'),
(23, 13, 'INVOICE_PAID', 'Đã thanh toán hóa đơn HD-73B614EE0F', 'Thanh toán 427.000đ thành công.', '{}', 0, NULL, '2026-12-21 20:25:07'),
(24, 8, 'QUEUE_UPDATED', 'Mời vào phòng khám – Số #2', 'Đến lượt khám của bạn! Vui lòng di chuyển vào phòng khám ngay.', '{}', 0, NULL, '2026-12-21 20:30:33'),
(25, 13, 'QUEUE_UPDATED', 'Mời vào phòng khám – Số #2', 'Đến lượt khám của bạn! Vui lòng di chuyển vào phòng khám ngay.', '{}', 0, NULL, '2026-12-21 20:30:33'),
(26, 7, 'LAB_ORDER_CREATED', 'Yêu cầu xét nghiệm mới #4', 'Bác sĩ vừa tạo chỉ định xét nghiệm mới cần tiếp nhận.', '{}', 0, NULL, '2026-12-21 20:30:33'),
(27, 8, 'LAB_RESULT_UPDATED', 'Đã có kết quả xét nghiệm #4', 'Kỹ thuật viên đã trả kết quả xét nghiệm. Bác sĩ và bệnh nhân có thể xem ngay.', '{}', 0, NULL, '2026-12-21 20:30:33'),
(28, 13, 'LAB_RESULT_UPDATED', 'Đã có kết quả xét nghiệm #4', 'Kỹ thuật viên đã trả kết quả xét nghiệm. Bác sĩ và bệnh nhân có thể xem ngay.', '{}', 0, NULL, '2026-12-21 20:30:33'),
(29, 8, 'VISIT_COMPLETED', 'Đơn thuốc điện tử đã sẵn sàng', 'Bác sĩ đã kê đơn thuốc cho lượt khám của bạn. Bạn có thể xem và in trong mục Lượt khám.', '{}', 0, NULL, '2026-12-21 20:30:33'),
(30, 8, 'VISIT_COMPLETED', 'Lượt khám đã hoàn thành', 'Bác sĩ đã hoàn tất lượt khám. Bạn có thể xem chẩn đoán, đơn thuốc, hóa đơn và gửi đánh giá.', '{}', 0, NULL, '2026-12-21 20:30:33'),
(31, 13, 'VISIT_COMPLETED', 'Lượt khám đã hoàn thành', 'Bác sĩ đã hoàn tất lượt khám. Bạn có thể xem chẩn đoán, đơn thuốc, hóa đơn và gửi đánh giá.', '{}', 0, NULL, '2026-12-21 20:30:33'),
(32, 13, 'REVIEW_CREATED', 'Đánh giá mới (5★)', 'Bác sĩ Tuấn khám rất kỹ và tận tình!', '{}', 0, NULL, '2026-12-21 20:30:34'),
(33, 8, 'INVOICE_PAID', 'Đã thanh toán hóa đơn HD-1A5D20D80F', 'Thanh toán 427.000đ thành công.', '{}', 0, NULL, '2026-12-21 20:30:34'),
(34, 13, 'INVOICE_PAID', 'Đã thanh toán hóa đơn HD-1A5D20D80F', 'Thanh toán 427.000đ thành công.', '{}', 0, NULL, '2026-12-21 20:30:34'),
(35, 15, 'ACCOUNT_WELCOME', 'Chào mừng đến với ClinicBook', 'Tài khoản bệnh nhân của bạn đã sẵn sàng. Hãy chọn chuyên khoa và bác sĩ để đặt lịch khám.', '{}', 1, '2026-12-21 20:40:32', '2026-12-21 20:38:53'),
(36, 1, 'PASSWORD_RESET_REQUESTED', 'Yêu cầu đặt lại mật khẩu: patient2', 'Tài khoản patient2 (SĐT: 0900000002) vừa yêu cầu cấp lại mật khẩu.', '{}', 0, NULL, '2026-12-21 21:32:02'),
(37, 9, 'PASSWORD_RESET_RESOLVED', 'Mật khẩu của bạn đã được đặt lại', 'Quản trị viên đã cấp lại mật khẩu cho tài khoản patient2. Hãy đổi mật khẩu sau khi đăng nhập.', '{}', 0, NULL, '2026-12-21 21:32:02'),
(38, 9, 'VISIT_COMPLETED', 'Đơn thuốc điện tử đã sẵn sàng', 'Bác sĩ đã kê đơn thuốc cho lượt khám của bạn. Bạn có thể xem và in trong mục Lượt khám.', '{}', 0, NULL, '2026-12-21 21:32:04'),
(39, 9, 'VISIT_COMPLETED', 'Đơn thuốc điện tử đã sẵn sàng', 'Bác sĩ đã kê đơn thuốc cho lượt khám của bạn. Bạn có thể xem và in trong mục Lượt khám.', '{}', 0, NULL, '2026-12-21 21:32:04'),
(40, 1, 'PASSWORD_RESET_REQUESTED', 'Yêu cầu đặt lại mật khẩu: patient2', 'Tài khoản patient2 (SĐT: 0900000002) vừa yêu cầu cấp lại mật khẩu.', '{}', 0, NULL, '2026-12-21 21:32:58'),
(41, 9, 'PASSWORD_RESET_RESOLVED', 'Mật khẩu của bạn đã được đặt lại', 'Quản trị viên đã cấp lại mật khẩu cho tài khoản patient2. Hãy đổi mật khẩu sau khi đăng nhập.', '{}', 0, NULL, '2026-12-21 21:32:59'),
(42, 9, 'VISIT_COMPLETED', 'Đơn thuốc điện tử đã sẵn sàng', 'Bác sĩ đã kê đơn thuốc cho lượt khám của bạn. Bạn có thể xem và in trong mục Lượt khám.', '{}', 0, NULL, '2026-12-21 21:33:01'),
(43, 9, 'VISIT_COMPLETED', 'Đơn thuốc điện tử đã sẵn sàng', 'Bác sĩ đã kê đơn thuốc cho lượt khám của bạn. Bạn có thể xem và in trong mục Lượt khám.', '{}', 0, NULL, '2026-12-21 21:33:01'),
(44, 9, 'VISIT_COMPLETED', 'Đơn thuốc điện tử đã sẵn sàng', 'Bác sĩ đã kê đơn thuốc cho lượt khám của bạn. Bạn có thể xem và in trong mục Lượt khám.', '{}', 0, NULL, '2026-12-21 21:33:01'),
(45, 1, 'PASSWORD_RESET_REQUESTED', 'Yêu cầu đặt lại mật khẩu: patient2', 'Tài khoản patient2 (SĐT: 0900000002) vừa yêu cầu cấp lại mật khẩu.', '{}', 0, NULL, '2026-12-21 21:37:28'),
(46, 9, 'PASSWORD_RESET_RESOLVED', 'Mật khẩu của bạn đã được đặt lại', 'Quản trị viên đã cấp lại mật khẩu cho tài khoản patient2. Hãy đổi mật khẩu sau khi đăng nhập.', '{}', 0, NULL, '2026-12-21 21:37:29'),
(47, 9, 'VISIT_COMPLETED', 'Đơn thuốc điện tử đã sẵn sàng', 'Bác sĩ đã kê đơn thuốc cho lượt khám của bạn. Bạn có thể xem và in trong mục Lượt khám.', '{}', 0, NULL, '2026-12-21 21:37:30'),
(48, 9, 'VISIT_COMPLETED', 'Đơn thuốc điện tử đã sẵn sàng', 'Bác sĩ đã kê đơn thuốc cho lượt khám của bạn. Bạn có thể xem và in trong mục Lượt khám.', '{}', 0, NULL, '2026-12-21 21:37:30'),
(49, 9, 'VISIT_COMPLETED', 'Đơn thuốc điện tử đã sẵn sàng', 'Bác sĩ đã kê đơn thuốc cho lượt khám của bạn. Bạn có thể xem và in trong mục Lượt khám.', '{}', 0, NULL, '2026-12-21 21:37:30');

-- --------------------------------------------------------

--
-- Cấu trúc bảng cho bảng `password_reset_requests`
--

CREATE TABLE `password_reset_requests` (
  `id` bigint(20) NOT NULL,
  `user_id` bigint(20) NOT NULL,
  `username` varchar(50) NOT NULL,
  `phone` varchar(25) DEFAULT NULL,
  `reason` varchar(300) DEFAULT NULL,
  `status` enum('PENDING','RESOLVED','REJECTED') NOT NULL DEFAULT 'PENDING',
  `resolved_by` bigint(20) DEFAULT NULL,
  `resolved_at` datetime DEFAULT NULL,
  `created_at` datetime NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Đang đổ dữ liệu cho bảng `password_reset_requests`
--

INSERT INTO `password_reset_requests` (`id`, `user_id`, `username`, `phone`, `reason`, `status`, `resolved_by`, `resolved_at`, `created_at`) VALUES
(1, 9, 'patient2', '0900000002', 'Quên mật khẩu test v3', 'RESOLVED', 1, '2026-12-21 21:32:02', '2026-12-21 21:32:02'),
(2, 9, 'patient2', '0900000002', 'Quên mật khẩu test v3', 'RESOLVED', 1, '2026-12-21 21:32:59', '2026-12-21 21:32:58'),
(3, 9, 'patient2', '0900000002', 'Quên mật khẩu test v3', 'RESOLVED', 1, '2026-12-21 21:37:29', '2026-12-21 21:37:28');

-- --------------------------------------------------------

--
-- Cấu trúc bảng cho bảng `patients`
--

CREATE TABLE `patients` (
  `id` bigint(20) NOT NULL,
  `user_id` bigint(20) DEFAULT NULL,
  `code` varchar(20) NOT NULL,
  `full_name` varchar(120) NOT NULL,
  `date_of_birth` date NOT NULL,
  `gender` enum('FEMALE','MALE','OTHER','UNSPECIFIED') NOT NULL DEFAULT 'UNSPECIFIED',
  `phone` varchar(25) DEFAULT NULL,
  `email` varchar(254) DEFAULT NULL,
  `address` varchar(255) DEFAULT NULL,
  `is_active` tinyint(1) NOT NULL DEFAULT 1,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ;

--
-- Đang đổ dữ liệu cho bảng `patients`
--

INSERT INTO `patients` (`id`, `user_id`, `code`, `full_name`, `date_of_birth`, `gender`, `phone`, `email`, `address`, `is_active`, `created_at`, `updated_at`) VALUES
(1, 8, 'BN001', 'Nguyễn An', '1994-03-12', 'FEMALE', '0900000001', 'an@example.test', 'Địa chỉ mô phỏng 1', 1, '2026-12-21 19:24:32', '2026-12-21 19:24:32'),
(2, 9, 'BN002', 'Trần Bình', '1988-08-07', 'MALE', '0900000002', 'binh@example.test', 'Địa chỉ mô phỏng 2', 1, '2026-12-21 19:24:32', '2026-12-21 19:24:32'),
(3, 10, 'BN003', 'Lê Chi', '2001-05-20', 'FEMALE', '0900000003', 'chi@example.test', 'Địa chỉ mô phỏng 3', 1, '2026-12-21 19:24:32', '2026-12-21 19:24:32'),
(4, NULL, 'BN004', 'Phạm Duy', '1998-11-05', 'MALE', '0900000004', 'duy@example.test', 'Địa chỉ mô phỏng 4', 1, '2026-12-21 19:24:32', '2026-12-21 19:24:32'),
(6, 15, 'BN-C90C34706A', 'Nhân Ngô', '2006-11-05', 'MALE', '0946196907', 'ngotannhan345@gmail.com', NULL, 1, '2026-12-21 20:38:53', '2026-12-21 20:38:53');

-- --------------------------------------------------------

--
-- Cấu trúc bảng cho bảng `patient_relatives`
--

CREATE TABLE `patient_relatives` (
  `id` bigint(20) NOT NULL,
  `patient_id` bigint(20) NOT NULL,
  `full_name` varchar(120) NOT NULL,
  `relationship` varchar(50) NOT NULL,
  `date_of_birth` date NOT NULL,
  `gender` enum('FEMALE','MALE','OTHER','UNSPECIFIED') NOT NULL DEFAULT 'UNSPECIFIED',
  `phone` varchar(25) DEFAULT NULL,
  `notes` varchar(255) DEFAULT NULL,
  `created_at` datetime NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Đang đổ dữ liệu cho bảng `patient_relatives`
--

INSERT INTO `patient_relatives` (`id`, `patient_id`, `full_name`, `relationship`, `date_of_birth`, `gender`, `phone`, `notes`, `created_at`) VALUES
(1, 1, 'Nguyễn Văn Hùng', 'Cha', '1965-04-15', 'MALE', '0900000011', 'Tiền sử tăng huyết áp nhẹ', '2026-12-21 20:00:04'),
(2, 1, 'Nguyễn Thị Mai', 'Mẹ', '1968-09-20', 'FEMALE', '0908887766', 'Không dị ứng', '2026-12-21 20:21:38'),
(3, 1, 'Nguyễn Thị Mai', 'Mẹ', '1968-09-20', 'FEMALE', '0908887766', 'Không dị ứng', '2026-12-21 20:25:07'),
(4, 1, 'Nguyễn Thị Mai', 'Mẹ', '1968-09-20', 'FEMALE', '0908887766', 'Không dị ứng', '2026-12-21 20:30:34');

-- --------------------------------------------------------

--
-- Cấu trúc bảng cho bảng `prescriptions`
--

CREATE TABLE `prescriptions` (
  `id` bigint(20) NOT NULL,
  `visit_id` bigint(20) NOT NULL,
  `doctor_id` bigint(20) NOT NULL,
  `notes` varchar(500) DEFAULT NULL,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Đang đổ dữ liệu cho bảng `prescriptions`
--

INSERT INTO `prescriptions` (`id`, `visit_id`, `doctor_id`, `notes`, `created_at`, `updated_at`) VALUES
(1, 1, 1, 'Uống đủ nước ấm, nghỉ ngơi và tái khám nếu triệu chứng kéo dài trên 5 ngày.', '2026-12-21 20:00:03', '2026-12-21 20:00:03'),
(2, 3, 4, 'Uống thuốc đúng giờ sau ăn', '2026-12-21 20:25:07', '2026-12-21 20:25:07'),
(3, 4, 4, 'Uống thuốc đúng giờ sau ăn', '2026-12-21 20:30:33', '2026-12-21 20:30:33'),
(5, 2, 1, 'Test stock update delta', '2026-12-21 21:32:04', '2026-12-21 21:37:30');

-- --------------------------------------------------------

--
-- Cấu trúc bảng cho bảng `prescription_items`
--

CREATE TABLE `prescription_items` (
  `id` bigint(20) NOT NULL,
  `prescription_id` bigint(20) NOT NULL,
  `medicine_id` bigint(20) DEFAULT NULL,
  `medicine_name` varchar(150) NOT NULL,
  `unit` varchar(30) NOT NULL DEFAULT 'Viên',
  `dosage` varchar(250) NOT NULL,
  `quantity` int(11) NOT NULL DEFAULT 1,
  `unit_price` int(11) NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Đang đổ dữ liệu cho bảng `prescription_items`
--

INSERT INTO `prescription_items` (`id`, `prescription_id`, `medicine_id`, `medicine_name`, `unit`, `dosage`, `quantity`, `unit_price`) VALUES
(1, 1, 1, 'Paracetamol 500mg', 'Viên', 'Uống 1 viên x 2 lần/ngày sau ăn nếu sốt hoặc đau nhức', 10, 2000),
(2, 1, 3, 'Vitamin C 500mg', 'Viên', 'Uống 1 viên buổi sáng sau ăn', 10, 3000),
(3, 2, 1, 'Paracetamol 500mg', 'Viên', '1 viên x 2 lần/ngày', 6, 2000),
(4, 2, 3, 'Vitamin C 500mg', 'Viên', '1 viên sáng', 5, 3000),
(5, 3, 1, 'Paracetamol 500mg', 'Viên', '1 viên x 2 lần/ngày', 6, 2000),
(6, 3, 3, 'Vitamin C 500mg', 'Viên', '1 viên sáng', 5, 3000),
(14, 5, 1, 'Paracetamol 500mg', 'Viên', '1 viên x 2 lần/ngày', 10, 2000);

-- --------------------------------------------------------

--
-- Cấu trúc bảng cho bảng `queue_counters`
--

CREATE TABLE `queue_counters` (
  `room_id` bigint(20) NOT NULL,
  `queue_date` date NOT NULL,
  `last_number` int(11) NOT NULL DEFAULT 0,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ;

--
-- Đang đổ dữ liệu cho bảng `queue_counters`
--

INSERT INTO `queue_counters` (`room_id`, `queue_date`, `last_number`, `created_at`, `updated_at`) VALUES
(1, '2026-12-20', 1, '2026-12-20 07:55:00', '2026-12-20 07:55:00'),
(1, '2026-12-21', 2, '2026-12-21 19:24:32', '2026-12-21 19:24:32'),
(2, '2026-12-20', 1, '2026-12-20 08:20:00', '2026-12-20 08:20:00'),
(4, '2026-12-21', 3, '2026-12-21 20:21:35', '2026-12-21 20:30:32');

-- --------------------------------------------------------

--
-- Cấu trúc bảng cho bảng `queue_tickets`
--

CREATE TABLE `queue_tickets` (
  `id` bigint(20) NOT NULL,
  `appointment_id` bigint(20) NOT NULL,
  `room_id` bigint(20) NOT NULL,
  `queue_date` date NOT NULL,
  `ticket_number` int(11) NOT NULL,
  `status` enum('WAITING','CALLED','IN_PROGRESS','COMPLETED','SKIPPED') NOT NULL DEFAULT 'WAITING',
  `checked_in_by` bigint(20) NOT NULL,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ;

--
-- Đang đổ dữ liệu cho bảng `queue_tickets`
--

INSERT INTO `queue_tickets` (`id`, `appointment_id`, `room_id`, `queue_date`, `ticket_number`, `status`, `checked_in_by`, `created_at`, `updated_at`) VALUES
(1, 1, 1, '2026-12-20', 1, 'COMPLETED', 2, '2026-12-20 07:55:00', '2026-12-20 08:25:00'),
(2, 2, 1, '2026-12-21', 1, 'COMPLETED', 2, '2026-12-21 19:24:32', '2026-12-21 19:48:00'),
(3, 3, 1, '2026-12-21', 2, 'WAITING', 3, '2026-12-21 19:24:32', '2026-12-21 19:24:32'),
(4, 7, 2, '2026-12-20', 1, 'SKIPPED', 2, '2026-12-20 08:20:00', '2026-12-20 08:40:00'),
(5, 9, 4, '2026-12-21', 1, 'COMPLETED', 2, '2026-12-21 20:21:36', '2026-12-21 20:25:07'),
(6, 10, 4, '2026-12-21', 2, 'COMPLETED', 2, '2026-12-21 20:25:05', '2026-12-21 20:30:33'),
(7, 11, 4, '2026-12-21', 3, 'WAITING', 2, '2026-12-21 20:30:32', '2026-12-21 20:30:32');

-- --------------------------------------------------------

--
-- Cấu trúc bảng cho bảng `rooms`
--

CREATE TABLE `rooms` (
  `id` bigint(20) NOT NULL,
  `code` varchar(20) NOT NULL,
  `name` varchar(120) NOT NULL,
  `location` varchar(120) DEFAULT NULL,
  `description` varchar(500) DEFAULT NULL,
  `is_active` tinyint(1) NOT NULL DEFAULT 1,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ;

--
-- Đang đổ dữ liệu cho bảng `rooms`
--

INSERT INTO `rooms` (`id`, `code`, `name`, `location`, `description`, `is_active`, `created_at`, `updated_at`) VALUES
(1, 'P101', 'Phòng khám 101', 'Tầng 1', NULL, 1, '2026-12-21 19:24:32', '2026-12-21 19:24:32'),
(2, 'P102', 'Phòng khám 102', 'Tầng 1', NULL, 1, '2026-12-21 19:24:32', '2026-12-21 19:24:32'),
(3, 'P103', 'Phòng khám 103', 'Tầng 1', NULL, 1, '2026-12-21 19:24:32', '2026-12-21 19:24:32'),
(4, 'P201', 'Phòng khám 201', 'Tầng 2', NULL, 1, '2026-12-21 19:24:32', '2026-12-21 19:24:32'),
(5, 'P202', 'Phòng khám 202', 'Tầng 2', NULL, 1, '2026-12-21 19:24:32', '2026-12-21 19:24:32');

-- --------------------------------------------------------

--
-- Cấu trúc bảng cho bảng `specialties`
--

CREATE TABLE `specialties` (
  `id` bigint(20) NOT NULL,
  `code` varchar(20) NOT NULL,
  `name` varchar(120) NOT NULL,
  `description` varchar(500) DEFAULT NULL,
  `is_active` tinyint(1) NOT NULL DEFAULT 1,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ;

--
-- Đang đổ dữ liệu cho bảng `specialties`
--

INSERT INTO `specialties` (`id`, `code`, `name`, `description`, `is_active`, `created_at`, `updated_at`) VALUES
(1, 'NOI', 'Nội tổng quát', 'Tiếp nhận khám tổng quát', 1, '2026-12-21 19:24:32', '2026-12-21 19:24:32'),
(2, 'TIM', 'Tim mạch', 'Khám chuyên khoa tim mạch', 1, '2026-12-21 19:24:32', '2026-12-21 19:24:32'),
(3, 'DA', 'Da liễu', 'Khám chuyên khoa da liễu', 1, '2026-12-21 19:24:32', '2026-12-21 19:24:32'),
(4, 'NHI', 'Nhi khoa', 'Khám nhi', 1, '2026-12-21 19:24:32', '2026-12-21 19:24:32'),
(5, 'TMH', 'Tai mũi họng', 'Khám tai mũi họng', 1, '2026-12-21 19:24:32', '2026-12-21 19:24:32');

-- --------------------------------------------------------

--
-- Cấu trúc bảng cho bảng `users`
--

CREATE TABLE `users` (
  `id` bigint(20) NOT NULL,
  `username` varchar(50) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
  `display_name` varchar(120) NOT NULL,
  `password_hash` char(60) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `role` enum('ADMIN','RECEPTIONIST','DOCTOR','LAB_TECHNICIAN','PATIENT') NOT NULL,
  `status` enum('ACTIVE','LOCKED') NOT NULL DEFAULT 'ACTIVE',
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ;

--
-- Đang đổ dữ liệu cho bảng `users`
--

INSERT INTO `users` (`id`, `username`, `display_name`, `password_hash`, `role`, `status`, `created_at`, `updated_at`) VALUES
(1, 'admin', 'Quản trị viên', '$2a$12$4NHkdbG9u0z2xVIOlp957eFNGQMH62xX5ch0Tav8za/CpzzMPsVVm', 'ADMIN', 'ACTIVE', '2026-12-21 19:24:32', '2026-12-21 19:24:32'),
(2, 'reception1', 'Lễ tân An', '$2a$12$qXKGYJG8yIOw5SOlCN8UHe59GWoJ6QBwcysrHhWPzfiFgw1btDpta', 'RECEPTIONIST', 'ACTIVE', '2026-12-21 19:24:32', '2026-12-21 19:24:32'),
(3, 'reception2', 'Lễ tân Bình', '$2a$12$kjV/iY649yf9RhDfN0mLXu1/RloBD4QBsehjvkPYb2fHriiFkrBGW', 'RECEPTIONIST', 'ACTIVE', '2026-12-21 19:24:32', '2026-12-21 19:24:32'),
(4, 'doctor1', 'Bác sĩ Minh', '$2a$12$G5WG8H4L5YQZ8QHrLA4io.loNJPIdM1pk.pEUW80hubfNEhljO3Dy', 'DOCTOR', 'ACTIVE', '2026-12-21 19:24:32', '2026-12-21 19:24:32'),
(5, 'doctor2', 'Bác sĩ Hà', '$2a$12$/fDOqhdQctX.3Lqp/FLBr.H1YvPE2Zp9F04A5Ubzb0H2IEQvmDX7q', 'DOCTOR', 'ACTIVE', '2026-12-21 19:24:32', '2026-12-21 19:24:32'),
(6, 'doctor3', 'Bác sĩ Linh', '$2a$12$mwcU7o1/hGmKsXc2s8jw6uLJtRfXDYyZ2UNS1m0wlCkLFyba1Yydi', 'DOCTOR', 'ACTIVE', '2026-12-21 19:24:32', '2026-12-21 19:24:32'),
(7, 'lab1', 'Kỹ thuật viên Nam', '$2a$12$/W7ogFzC8NE.XCYC2HMQXuGg6fs1nW9mOj89/OTf64QPHir/ugHHC', 'LAB_TECHNICIAN', 'ACTIVE', '2026-12-21 19:24:32', '2026-12-21 19:24:32'),
(8, 'patient1', 'Nguyễn An', '$2a$12$txH5PF/ONbRI0xKc0cSPpuhkEdgttDDQxBEPl0yOmohnXJAYEDOEq', 'PATIENT', 'ACTIVE', '2026-12-21 19:24:32', '2026-12-21 20:30:36'),
(9, 'patient2', 'Trần Bình', '$2a$12$PyJAMzzL3vxzlQ8hNi9cC.Wrh2Ns2MempWWiCDrR5GsW/Nhzl4vkm', 'PATIENT', 'ACTIVE', '2026-12-21 19:24:32', '2026-12-21 21:37:30'),
(10, 'patient_locked', 'Lê Chi', '$2a$12$FaiC4fMdxQDdZ/97lQMqx.RBHq4bjfECqXgTECDm1jcAHkxiWTGAi', 'PATIENT', 'LOCKED', '2026-12-21 19:24:32', '2026-12-21 19:24:32'),
(12, 'doctor5', 'Bác sĩ Thảo', '$2a$12$/fDOqhdQctX.3Lqp/FLBr.H1YvPE2Zp9F04A5Ubzb0H2IEQvmDX7q', 'DOCTOR', 'ACTIVE', '2026-12-21 20:00:01', '2026-12-21 20:00:01'),
(13, 'doctor4', 'Bác sĩ Tuấn', '$2a$12$G5WG8H4L5YQZ8QHrLA4io.loNJPIdM1pk.pEUW80hubfNEhljO3Dy', 'DOCTOR', 'ACTIVE', '2026-12-21 20:23:26', '2026-12-21 20:23:26'),
(15, 'ngotannhan', 'Nhân Ngô', '$2a$12$ujLwcGxeP3lzAKJu/k2j9.Lp1DcE6H1WY4a/jgmkr26VZawN1QWye', 'PATIENT', 'ACTIVE', '2026-12-21 20:38:53', '2026-12-21 20:38:53');

-- --------------------------------------------------------

--
-- Cấu trúc bảng cho bảng `visits`
--

CREATE TABLE `visits` (
  `id` bigint(20) NOT NULL,
  `queue_ticket_id` bigint(20) NOT NULL,
  `status` enum('IN_PROGRESS','COMPLETED') NOT NULL DEFAULT 'IN_PROGRESS',
  `examination_content` text DEFAULT NULL,
  `diagnosis` varchar(500) DEFAULT NULL,
  `icd_code` varchar(20) DEFAULT NULL,
  `follow_up_date` date DEFAULT NULL,
  `notes` text DEFAULT NULL,
  `started_at` datetime NOT NULL DEFAULT current_timestamp(),
  `ended_at` datetime DEFAULT NULL,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ;

--
-- Đang đổ dữ liệu cho bảng `visits`
--

INSERT INTO `visits` (`id`, `queue_ticket_id`, `status`, `examination_content`, `diagnosis`, `icd_code`, `follow_up_date`, `notes`, `started_at`, `ended_at`, `created_at`, `updated_at`) VALUES
(1, 1, 'COMPLETED', 'Ghi nhận nội dung khám mô phỏng.', 'Viêm đường hô hấp trên nhẹ', 'J06.9', NULL, 'Dữ liệu minh họa đồ án.', '2026-12-20 08:00:00', '2026-12-20 08:25:00', '2026-12-20 08:00:00', '2026-12-21 20:00:02'),
(2, 2, 'COMPLETED', 'Khám tổng quát: huyết áp bình thường', NULL, NULL, NULL, 'Theo dõi thêm', '2026-12-21 19:47:59', '2026-12-21 19:48:00', '2026-12-21 19:47:59', '2026-12-21 19:48:00'),
(3, 5, 'COMPLETED', 'Phổi thông khí đều, họng hơi đỏ', 'Viêm họng cấp tính', 'J02.9', '2026-12-26', 'Uống nước ấm', '2026-12-21 20:25:06', '2026-12-21 20:25:07', '2026-12-21 20:25:06', '2026-12-21 20:25:07'),
(4, 6, 'COMPLETED', 'Phổi thông khí đều, họng hơi đỏ', 'Viêm họng cấp tính', 'J02.9', '2026-12-26', 'Uống nước ấm', '2026-12-21 20:30:33', '2026-12-21 20:30:33', '2026-12-21 20:30:33', '2026-12-21 20:30:33');

-- --------------------------------------------------------

--
-- Cấu trúc đóng vai cho view `v_appointments_detail`
-- (See below for the actual view)
--
CREATE TABLE `v_appointments_detail` (
`appointment_id` bigint(20)
,`appointment_code` varchar(24)
,`appointment_date` date
,`start_time` time
,`end_time` time
,`status` enum('PENDING','CONFIRMED','CHECKED_IN','IN_PROGRESS','COMPLETED','CANCELLED','NO_SHOW')
,`version` int(11)
,`reason` varchar(500)
,`patient_id` bigint(20)
,`patient_code` varchar(20)
,`patient_name` varchar(120)
,`doctor_id` bigint(20)
,`doctor_name` varchar(120)
,`specialty_id` bigint(20)
,`specialty_name` varchar(120)
,`room_id` bigint(20)
,`room_code` varchar(20)
,`room_name` varchar(120)
);

-- --------------------------------------------------------

--
-- Cấu trúc đóng vai cho view `v_daily_statistics`
-- (See below for the actual view)
--
CREATE TABLE `v_daily_statistics` (
`activity_date` date
,`appointment_count` decimal(42,0)
,`pending_count` decimal(44,0)
,`confirmed_count` decimal(44,0)
,`cancelled_count` decimal(44,0)
,`completed_appointment_count` decimal(44,0)
,`completed_visit_count` decimal(42,0)
,`lab_order_count` decimal(42,0)
);

-- --------------------------------------------------------

--
-- Cấu trúc đóng vai cho view `v_lab_order_summary`
-- (See below for the actual view)
--
CREATE TABLE `v_lab_order_summary` (
`lab_order_id` bigint(20)
,`visit_id` bigint(20)
,`status` enum('PENDING','PROCESSING','COMPLETED','CANCELLED')
,`assigned_to` bigint(20)
,`created_at` datetime
,`updated_at` datetime
,`lab_test_id` bigint(20)
,`lab_test_name` varchar(120)
,`appointment_id` bigint(20)
,`doctor_id` bigint(20)
,`patient_id` bigint(20)
,`patient_name` varchar(120)
,`lab_result_id` bigint(20)
,`reported_at` datetime
);

-- --------------------------------------------------------

--
-- Cấu trúc đóng vai cho view `v_queue_board`
-- (See below for the actual view)
--
CREATE TABLE `v_queue_board` (
`queue_ticket_id` bigint(20)
,`queue_date` date
,`ticket_number` int(11)
,`queue_status` enum('WAITING','CALLED','IN_PROGRESS','COMPLETED','SKIPPED')
,`appointment_id` bigint(20)
,`appointment_code` varchar(24)
,`appointment_status` enum('PENDING','CONFIRMED','CHECKED_IN','IN_PROGRESS','COMPLETED','CANCELLED','NO_SHOW')
,`patient_id` bigint(20)
,`patient_name` varchar(120)
,`doctor_id` bigint(20)
,`doctor_name` varchar(120)
,`room_id` bigint(20)
,`room_code` varchar(20)
,`room_name` varchar(120)
,`checked_in_at` datetime
);

-- --------------------------------------------------------

--
-- Cấu trúc đóng vai cho view `v_revenue_daily`
-- (See below for the actual view)
--
CREATE TABLE `v_revenue_daily` (
`activity_date` date
,`invoice_count` bigint(21)
,`paid_revenue` decimal(32,0)
,`unpaid_amount` decimal(32,0)
);

-- --------------------------------------------------------

--
-- Cấu trúc cho view `v_appointments_detail`
--
DROP TABLE IF EXISTS `v_appointments_detail`;

CREATE ALGORITHM=UNDEFINED DEFINER=`root`@`localhost` SQL SECURITY INVOKER VIEW `v_appointments_detail`  AS SELECT `a`.`id` AS `appointment_id`, `a`.`code` AS `appointment_code`, `a`.`appointment_date` AS `appointment_date`, `a`.`start_time` AS `start_time`, `a`.`end_time` AS `end_time`, `a`.`status` AS `status`, `a`.`version` AS `version`, `a`.`reason` AS `reason`, `p`.`id` AS `patient_id`, `p`.`code` AS `patient_code`, `p`.`full_name` AS `patient_name`, `d`.`id` AS `doctor_id`, `d`.`full_name` AS `doctor_name`, `s`.`id` AS `specialty_id`, `s`.`name` AS `specialty_name`, `r`.`id` AS `room_id`, `r`.`code` AS `room_code`, `r`.`name` AS `room_name` FROM ((((`appointments` `a` join `patients` `p` on(`p`.`id` = `a`.`patient_id`)) join `doctors` `d` on(`d`.`id` = `a`.`doctor_id`)) join `specialties` `s` on(`s`.`id` = `a`.`specialty_id`)) join `rooms` `r` on(`r`.`id` = `a`.`room_id`)) ;

-- --------------------------------------------------------

--
-- Cấu trúc cho view `v_daily_statistics`
--
DROP TABLE IF EXISTS `v_daily_statistics`;

CREATE ALGORITHM=UNDEFINED DEFINER=`root`@`localhost` SQL SECURITY INVOKER VIEW `v_daily_statistics`  AS SELECT `daily_activity`.`activity_date` AS `activity_date`, sum(`daily_activity`.`appointment_count`) AS `appointment_count`, sum(`daily_activity`.`pending_count`) AS `pending_count`, sum(`daily_activity`.`confirmed_count`) AS `confirmed_count`, sum(`daily_activity`.`cancelled_count`) AS `cancelled_count`, sum(`daily_activity`.`completed_appointment_count`) AS `completed_appointment_count`, sum(`daily_activity`.`completed_visit_count`) AS `completed_visit_count`, sum(`daily_activity`.`lab_order_count`) AS `lab_order_count` FROM (select `appointments`.`appointment_date` AS `activity_date`,count(0) AS `appointment_count`,sum(case when `appointments`.`status` = 'PENDING' then 1 else 0 end) AS `pending_count`,sum(case when `appointments`.`status` = 'CONFIRMED' then 1 else 0 end) AS `confirmed_count`,sum(case when `appointments`.`status` = 'CANCELLED' then 1 else 0 end) AS `cancelled_count`,sum(case when `appointments`.`status` = 'COMPLETED' then 1 else 0 end) AS `completed_appointment_count`,0 AS `completed_visit_count`,0 AS `lab_order_count` from `appointments` group by `appointments`.`appointment_date` union all select cast(`visits`.`ended_at` as date) AS `DATE(ended_at)`,0 AS `0`,0 AS `0`,0 AS `0`,0 AS `0`,0 AS `0`,count(0) AS `COUNT(*)`,0 AS `0` from `visits` where `visits`.`status` = 'COMPLETED' group by cast(`visits`.`ended_at` as date) union all select cast(`lab_orders`.`created_at` as date) AS `DATE(created_at)`,0 AS `0`,0 AS `0`,0 AS `0`,0 AS `0`,0 AS `0`,0 AS `0`,count(0) AS `COUNT(*)` from `lab_orders` group by cast(`lab_orders`.`created_at` as date)) AS `daily_activity` GROUP BY `daily_activity`.`activity_date` ;

-- --------------------------------------------------------

--
-- Cấu trúc cho view `v_lab_order_summary`
--
DROP TABLE IF EXISTS `v_lab_order_summary`;

CREATE ALGORITHM=UNDEFINED DEFINER=`root`@`localhost` SQL SECURITY INVOKER VIEW `v_lab_order_summary`  AS SELECT `o`.`id` AS `lab_order_id`, `o`.`visit_id` AS `visit_id`, `o`.`status` AS `status`, `o`.`assigned_to` AS `assigned_to`, `o`.`created_at` AS `created_at`, `o`.`updated_at` AS `updated_at`, `t`.`id` AS `lab_test_id`, `t`.`name` AS `lab_test_name`, `a`.`id` AS `appointment_id`, `a`.`doctor_id` AS `doctor_id`, `p`.`id` AS `patient_id`, `p`.`full_name` AS `patient_name`, `r`.`id` AS `lab_result_id`, `r`.`reported_at` AS `reported_at` FROM ((((((`lab_orders` `o` join `lab_tests` `t` on(`t`.`id` = `o`.`lab_test_id`)) join `visits` `v` on(`v`.`id` = `o`.`visit_id`)) join `queue_tickets` `q` on(`q`.`id` = `v`.`queue_ticket_id`)) join `appointments` `a` on(`a`.`id` = `q`.`appointment_id`)) join `patients` `p` on(`p`.`id` = `a`.`patient_id`)) left join `lab_results` `r` on(`r`.`lab_order_id` = `o`.`id`)) ;

-- --------------------------------------------------------

--
-- Cấu trúc cho view `v_queue_board`
--
DROP TABLE IF EXISTS `v_queue_board`;

CREATE ALGORITHM=UNDEFINED DEFINER=`root`@`localhost` SQL SECURITY INVOKER VIEW `v_queue_board`  AS SELECT `q`.`id` AS `queue_ticket_id`, `q`.`queue_date` AS `queue_date`, `q`.`ticket_number` AS `ticket_number`, `q`.`status` AS `queue_status`, `a`.`appointment_id` AS `appointment_id`, `a`.`appointment_code` AS `appointment_code`, `a`.`status` AS `appointment_status`, `a`.`patient_id` AS `patient_id`, `a`.`patient_name` AS `patient_name`, `a`.`doctor_id` AS `doctor_id`, `a`.`doctor_name` AS `doctor_name`, `q`.`room_id` AS `room_id`, `a`.`room_code` AS `room_code`, `a`.`room_name` AS `room_name`, `q`.`created_at` AS `checked_in_at` FROM (`queue_tickets` `q` join `v_appointments_detail` `a` on(`a`.`appointment_id` = `q`.`appointment_id`)) ;

-- --------------------------------------------------------

--
-- Cấu trúc cho view `v_revenue_daily`
--
DROP TABLE IF EXISTS `v_revenue_daily`;

CREATE ALGORITHM=UNDEFINED DEFINER=`root`@`localhost` SQL SECURITY INVOKER VIEW `v_revenue_daily`  AS SELECT cast(coalesce(`invoices`.`paid_at`,`invoices`.`created_at`) as date) AS `activity_date`, count(0) AS `invoice_count`, sum(case when `invoices`.`status` = 'PAID' then `invoices`.`total_amount` else 0 end) AS `paid_revenue`, sum(case when `invoices`.`status` = 'UNPAID' then `invoices`.`total_amount` else 0 end) AS `unpaid_amount` FROM `invoices` GROUP BY cast(coalesce(`invoices`.`paid_at`,`invoices`.`created_at`) as date) ;

--
-- Chỉ mục cho các bảng đã đổ
--

--
-- Chỉ mục cho bảng `appointments`
--
ALTER TABLE `appointments`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `code` (`code`),
  ADD UNIQUE KEY `uq_appointments_room_date` (`id`,`room_id`,`appointment_date`),
  ADD KEY `fk_appointments_specialty` (`specialty_id`),
  ADD KEY `fk_appointments_creator` (`created_by`),
  ADD KEY `ix_appointments_doctor_date` (`doctor_id`,`appointment_date`,`start_time`,`end_time`,`status`),
  ADD KEY `ix_appointments_room_date` (`room_id`,`appointment_date`,`start_time`,`end_time`,`status`),
  ADD KEY `ix_appointments_patient_date` (`patient_id`,`appointment_date`,`start_time`),
  ADD KEY `ix_appointments_date_status` (`appointment_date`,`status`);

--
-- Chỉ mục cho bảng `appointment_intakes`
--
ALTER TABLE `appointment_intakes`
  ADD PRIMARY KEY (`appointment_id`);

--
-- Chỉ mục cho bảng `appointment_logs`
--
ALTER TABLE `appointment_logs`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_appointment_logs_actor` (`actor_user_id`),
  ADD KEY `ix_appointment_logs_history` (`appointment_id`,`created_at`,`id`);

--
-- Chỉ mục cho bảng `audit_logs`
--
ALTER TABLE `audit_logs`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_audit_logs_actor` (`actor_user_id`),
  ADD KEY `ix_audit_logs_recent` (`created_at`,`id`);

--
-- Chỉ mục cho bảng `clinic_settings`
--
ALTER TABLE `clinic_settings`
  ADD PRIMARY KEY (`setting_key`),
  ADD KEY `fk_settings_user` (`updated_by`);

--
-- Chỉ mục cho bảng `doctors`
--
ALTER TABLE `doctors`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `code` (`code`),
  ADD UNIQUE KEY `user_id` (`user_id`),
  ADD KEY `fk_doctors_specialty` (`specialty_id`),
  ADD KEY `ix_doctors_name` (`full_name`);

--
-- Chỉ mục cho bảng `doctor_reviews`
--
ALTER TABLE `doctor_reviews`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `appointment_id` (`appointment_id`),
  ADD KEY `fk_reviews_doctor` (`doctor_id`),
  ADD KEY `fk_reviews_patient` (`patient_id`);

--
-- Chỉ mục cho bảng `doctor_schedules`
--
ALTER TABLE `doctor_schedules`
  ADD PRIMARY KEY (`id`),
  ADD KEY `ix_schedules_doctor_date` (`doctor_id`,`work_date`,`start_time`,`end_time`),
  ADD KEY `ix_schedules_room_date` (`room_id`,`work_date`,`start_time`,`end_time`);

--
-- Chỉ mục cho bảng `invoices`
--
ALTER TABLE `invoices`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `code` (`code`),
  ADD UNIQUE KEY `appointment_id` (`appointment_id`),
  ADD KEY `fk_invoices_patient` (`patient_id`),
  ADD KEY `fk_invoices_paid_by` (`paid_by`);

--
-- Chỉ mục cho bảng `lab_orders`
--
ALTER TABLE `lab_orders`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_lab_orders_visit` (`visit_id`),
  ADD KEY `fk_lab_orders_test` (`lab_test_id`),
  ADD KEY `fk_lab_orders_technician` (`assigned_to`),
  ADD KEY `ix_lab_orders_status_created` (`status`,`created_at`);

--
-- Chỉ mục cho bảng `lab_results`
--
ALTER TABLE `lab_results`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `lab_order_id` (`lab_order_id`),
  ADD KEY `fk_lab_results_reporter` (`reported_by`);

--
-- Chỉ mục cho bảng `lab_tests`
--
ALTER TABLE `lab_tests`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `code` (`code`);

--
-- Chỉ mục cho bảng `medicines`
--
ALTER TABLE `medicines`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `code` (`code`);

--
-- Chỉ mục cho bảng `notifications`
--
ALTER TABLE `notifications`
  ADD PRIMARY KEY (`id`),
  ADD KEY `ix_notifications_feed` (`user_id`,`id`);

--
-- Chỉ mục cho bảng `password_reset_requests`
--
ALTER TABLE `password_reset_requests`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_prr_status_created` (`status`,`created_at`),
  ADD KEY `idx_prr_user` (`user_id`),
  ADD KEY `fk_prr_resolver` (`resolved_by`);

--
-- Chỉ mục cho bảng `patients`
--
ALTER TABLE `patients`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `code` (`code`),
  ADD UNIQUE KEY `user_id` (`user_id`),
  ADD KEY `ix_patients_name` (`full_name`),
  ADD KEY `ix_patients_phone` (`phone`);

--
-- Chỉ mục cho bảng `patient_relatives`
--
ALTER TABLE `patient_relatives`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_relatives_patient` (`patient_id`);

--
-- Chỉ mục cho bảng `prescriptions`
--
ALTER TABLE `prescriptions`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `visit_id` (`visit_id`),
  ADD KEY `fk_prescriptions_doctor` (`doctor_id`);

--
-- Chỉ mục cho bảng `prescription_items`
--
ALTER TABLE `prescription_items`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_pitems_prescription` (`prescription_id`),
  ADD KEY `fk_pitems_medicine` (`medicine_id`);

--
-- Chỉ mục cho bảng `queue_counters`
--
ALTER TABLE `queue_counters`
  ADD PRIMARY KEY (`room_id`,`queue_date`);

--
-- Chỉ mục cho bảng `queue_tickets`
--
ALTER TABLE `queue_tickets`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `appointment_id` (`appointment_id`),
  ADD UNIQUE KEY `uq_queue_tickets_number` (`room_id`,`queue_date`,`ticket_number`),
  ADD KEY `fk_queue_tickets_appointment` (`appointment_id`,`room_id`,`queue_date`),
  ADD KEY `fk_queue_tickets_user` (`checked_in_by`),
  ADD KEY `ix_queue_tickets_call_order` (`room_id`,`queue_date`,`status`,`ticket_number`);

--
-- Chỉ mục cho bảng `rooms`
--
ALTER TABLE `rooms`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `code` (`code`),
  ADD KEY `ix_rooms_name` (`name`);

--
-- Chỉ mục cho bảng `specialties`
--
ALTER TABLE `specialties`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `code` (`code`),
  ADD KEY `ix_specialties_name` (`name`);

--
-- Chỉ mục cho bảng `users`
--
ALTER TABLE `users`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `username` (`username`),
  ADD KEY `ix_users_role_status` (`role`,`status`);

--
-- Chỉ mục cho bảng `visits`
--
ALTER TABLE `visits`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `queue_ticket_id` (`queue_ticket_id`),
  ADD KEY `ix_visits_started` (`started_at`,`status`);

--
-- AUTO_INCREMENT cho các bảng đã đổ
--

--
-- AUTO_INCREMENT cho bảng `appointments`
--
ALTER TABLE `appointments`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT cho bảng `appointment_logs`
--
ALTER TABLE `appointment_logs`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=37;

--
-- AUTO_INCREMENT cho bảng `audit_logs`
--
ALTER TABLE `audit_logs`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=90;

--
-- AUTO_INCREMENT cho bảng `doctors`
--
ALTER TABLE `doctors`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT cho bảng `doctor_reviews`
--
ALTER TABLE `doctor_reviews`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT cho bảng `doctor_schedules`
--
ALTER TABLE `doctor_schedules`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT cho bảng `invoices`
--
ALTER TABLE `invoices`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=4;

--
-- AUTO_INCREMENT cho bảng `lab_orders`
--
ALTER TABLE `lab_orders`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT cho bảng `lab_results`
--
ALTER TABLE `lab_results`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=4;

--
-- AUTO_INCREMENT cho bảng `lab_tests`
--
ALTER TABLE `lab_tests`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT cho bảng `medicines`
--
ALTER TABLE `medicines`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=19;

--
-- AUTO_INCREMENT cho bảng `notifications`
--
ALTER TABLE `notifications`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=50;

--
-- AUTO_INCREMENT cho bảng `password_reset_requests`
--
ALTER TABLE `password_reset_requests`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=4;

--
-- AUTO_INCREMENT cho bảng `patients`
--
ALTER TABLE `patients`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT cho bảng `patient_relatives`
--
ALTER TABLE `patient_relatives`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=5;

--
-- AUTO_INCREMENT cho bảng `prescriptions`
--
ALTER TABLE `prescriptions`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=6;

--
-- AUTO_INCREMENT cho bảng `prescription_items`
--
ALTER TABLE `prescription_items`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=15;

--
-- AUTO_INCREMENT cho bảng `queue_tickets`
--
ALTER TABLE `queue_tickets`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT cho bảng `rooms`
--
ALTER TABLE `rooms`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT cho bảng `specialties`
--
ALTER TABLE `specialties`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT cho bảng `users`
--
ALTER TABLE `users`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT cho bảng `visits`
--
ALTER TABLE `visits`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT;

--
-- Các ràng buộc cho các bảng đã đổ
--

--
-- Các ràng buộc cho bảng `appointments`
--
ALTER TABLE `appointments`
  ADD CONSTRAINT `fk_appointments_creator` FOREIGN KEY (`created_by`) REFERENCES `users` (`id`),
  ADD CONSTRAINT `fk_appointments_doctor` FOREIGN KEY (`doctor_id`) REFERENCES `doctors` (`id`),
  ADD CONSTRAINT `fk_appointments_patient` FOREIGN KEY (`patient_id`) REFERENCES `patients` (`id`),
  ADD CONSTRAINT `fk_appointments_room` FOREIGN KEY (`room_id`) REFERENCES `rooms` (`id`),
  ADD CONSTRAINT `fk_appointments_specialty` FOREIGN KEY (`specialty_id`) REFERENCES `specialties` (`id`);

--
-- Các ràng buộc cho bảng `appointment_intakes`
--
ALTER TABLE `appointment_intakes`
  ADD CONSTRAINT `fk_intake_appointment` FOREIGN KEY (`appointment_id`) REFERENCES `appointments` (`id`);

--
-- Các ràng buộc cho bảng `appointment_logs`
--
ALTER TABLE `appointment_logs`
  ADD CONSTRAINT `fk_appointment_logs_actor` FOREIGN KEY (`actor_user_id`) REFERENCES `users` (`id`),
  ADD CONSTRAINT `fk_appointment_logs_appointment` FOREIGN KEY (`appointment_id`) REFERENCES `appointments` (`id`);

--
-- Các ràng buộc cho bảng `audit_logs`
--
ALTER TABLE `audit_logs`
  ADD CONSTRAINT `fk_audit_logs_actor` FOREIGN KEY (`actor_user_id`) REFERENCES `users` (`id`);

--
-- Các ràng buộc cho bảng `clinic_settings`
--
ALTER TABLE `clinic_settings`
  ADD CONSTRAINT `fk_settings_user` FOREIGN KEY (`updated_by`) REFERENCES `users` (`id`);

--
-- Các ràng buộc cho bảng `doctors`
--
ALTER TABLE `doctors`
  ADD CONSTRAINT `fk_doctors_specialty` FOREIGN KEY (`specialty_id`) REFERENCES `specialties` (`id`),
  ADD CONSTRAINT `fk_doctors_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`);

--
-- Các ràng buộc cho bảng `doctor_reviews`
--
ALTER TABLE `doctor_reviews`
  ADD CONSTRAINT `fk_reviews_appointment` FOREIGN KEY (`appointment_id`) REFERENCES `appointments` (`id`),
  ADD CONSTRAINT `fk_reviews_doctor` FOREIGN KEY (`doctor_id`) REFERENCES `doctors` (`id`),
  ADD CONSTRAINT `fk_reviews_patient` FOREIGN KEY (`patient_id`) REFERENCES `patients` (`id`);

--
-- Các ràng buộc cho bảng `doctor_schedules`
--
ALTER TABLE `doctor_schedules`
  ADD CONSTRAINT `fk_schedules_doctor` FOREIGN KEY (`doctor_id`) REFERENCES `doctors` (`id`),
  ADD CONSTRAINT `fk_schedules_room` FOREIGN KEY (`room_id`) REFERENCES `rooms` (`id`);

--
-- Các ràng buộc cho bảng `invoices`
--
ALTER TABLE `invoices`
  ADD CONSTRAINT `fk_invoices_appointment` FOREIGN KEY (`appointment_id`) REFERENCES `appointments` (`id`),
  ADD CONSTRAINT `fk_invoices_paid_by` FOREIGN KEY (`paid_by`) REFERENCES `users` (`id`),
  ADD CONSTRAINT `fk_invoices_patient` FOREIGN KEY (`patient_id`) REFERENCES `patients` (`id`);

--
-- Các ràng buộc cho bảng `lab_orders`
--
ALTER TABLE `lab_orders`
  ADD CONSTRAINT `fk_lab_orders_technician` FOREIGN KEY (`assigned_to`) REFERENCES `users` (`id`),
  ADD CONSTRAINT `fk_lab_orders_test` FOREIGN KEY (`lab_test_id`) REFERENCES `lab_tests` (`id`),
  ADD CONSTRAINT `fk_lab_orders_visit` FOREIGN KEY (`visit_id`) REFERENCES `visits` (`id`);

--
-- Các ràng buộc cho bảng `lab_results`
--
ALTER TABLE `lab_results`
  ADD CONSTRAINT `fk_lab_results_order` FOREIGN KEY (`lab_order_id`) REFERENCES `lab_orders` (`id`),
  ADD CONSTRAINT `fk_lab_results_reporter` FOREIGN KEY (`reported_by`) REFERENCES `users` (`id`);

--
-- Các ràng buộc cho bảng `notifications`
--
ALTER TABLE `notifications`
  ADD CONSTRAINT `fk_notifications_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`);

--
-- Các ràng buộc cho bảng `password_reset_requests`
--
ALTER TABLE `password_reset_requests`
  ADD CONSTRAINT `fk_prr_resolver` FOREIGN KEY (`resolved_by`) REFERENCES `users` (`id`) ON DELETE SET NULL,
  ADD CONSTRAINT `fk_prr_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE;

--
-- Các ràng buộc cho bảng `patients`
--
ALTER TABLE `patients`
  ADD CONSTRAINT `fk_patients_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`);

--
-- Các ràng buộc cho bảng `patient_relatives`
--
ALTER TABLE `patient_relatives`
  ADD CONSTRAINT `fk_relatives_patient` FOREIGN KEY (`patient_id`) REFERENCES `patients` (`id`) ON DELETE CASCADE;

--
-- Các ràng buộc cho bảng `prescriptions`
--
ALTER TABLE `prescriptions`
  ADD CONSTRAINT `fk_prescriptions_doctor` FOREIGN KEY (`doctor_id`) REFERENCES `doctors` (`id`),
  ADD CONSTRAINT `fk_prescriptions_visit` FOREIGN KEY (`visit_id`) REFERENCES `visits` (`id`);

--
-- Các ràng buộc cho bảng `prescription_items`
--
ALTER TABLE `prescription_items`
  ADD CONSTRAINT `fk_pitems_medicine` FOREIGN KEY (`medicine_id`) REFERENCES `medicines` (`id`),
  ADD CONSTRAINT `fk_pitems_prescription` FOREIGN KEY (`prescription_id`) REFERENCES `prescriptions` (`id`) ON DELETE CASCADE;

--
-- Các ràng buộc cho bảng `queue_counters`
--
ALTER TABLE `queue_counters`
  ADD CONSTRAINT `fk_queue_counters_room` FOREIGN KEY (`room_id`) REFERENCES `rooms` (`id`);

--
-- Các ràng buộc cho bảng `queue_tickets`
--
ALTER TABLE `queue_tickets`
  ADD CONSTRAINT `fk_queue_tickets_appointment` FOREIGN KEY (`appointment_id`,`room_id`,`queue_date`) REFERENCES `appointments` (`id`, `room_id`, `appointment_date`),
  ADD CONSTRAINT `fk_queue_tickets_counter` FOREIGN KEY (`room_id`,`queue_date`) REFERENCES `queue_counters` (`room_id`, `queue_date`),
  ADD CONSTRAINT `fk_queue_tickets_user` FOREIGN KEY (`checked_in_by`) REFERENCES `users` (`id`);

--
-- Các ràng buộc cho bảng `visits`
--
ALTER TABLE `visits`
  ADD CONSTRAINT `fk_visits_queue_ticket` FOREIGN KEY (`queue_ticket_id`) REFERENCES `queue_tickets` (`id`);
COMMIT;

/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
