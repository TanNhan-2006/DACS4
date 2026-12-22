-- phpMyAdmin SQL Dump
-- version 5.2.1
-- https://www.phpmyadmin.net/
--
-- Máy chủ: 127.0.0.1
-- Thời gian đã tạo: Th12 22, 2026 lúc 09:40 PM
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
  `relative_id` bigint(20) DEFAULT NULL,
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

INSERT INTO `appointments` (`id`, `code`, `patient_id`, `relative_id`, `doctor_id`, `specialty_id`, `room_id`, `appointment_date`, `start_time`, `end_time`, `reason`, `status`, `version`, `created_by`, `created_at`, `updated_at`) VALUES
(1, 'LH-DEMO-001', 1, NULL, 1, 1, 1, '2026-12-20', '08:00:00', '08:30:00', 'Lượt khám đã hoàn thành', 'COMPLETED', 4, 8, '2026-12-19 15:00:00', '2026-12-20 08:25:00'),
(2, 'LH-DEMO-002', 2, NULL, 1, 1, 1, '2026-12-21', '08:00:00', '08:30:00', 'Lịch đã check-in tại quầy', 'COMPLETED', 4, 2, '2026-12-19 15:00:00', '2026-12-21 19:48:00'),
(3, 'LH-DEMO-003', 4, NULL, 1, 1, 1, '2026-12-21', '08:30:00', '09:00:00', 'Lịch đã check-in tại quầy', 'CHECKED_IN', 2, 3, '2026-12-19 15:00:00', '2026-12-21 19:24:32'),
(4, 'LH-DEMO-004', 2, NULL, 1, 1, 1, '2026-12-22', '08:00:00', '08:30:00', 'Lịch chờ xác nhận', 'PENDING', 0, 9, '2026-12-19 15:00:00', '2026-12-19 15:00:00'),
(5, 'LH-DEMO-005', 3, NULL, 2, 2, 2, '2026-12-22', '09:00:00', '09:30:00', 'Lịch đã xác nhận', 'CONFIRMED', 1, 2, '2026-12-19 15:00:00', '2026-12-21 19:24:32'),
(6, 'LH-DEMO-006', 4, NULL, 1, 1, 1, '2026-12-22', '08:00:00', '08:30:00', 'Lịch đã hủy trước giờ khám', 'CANCELLED', 1, 2, '2026-12-19 15:00:00', '2026-12-21 19:24:32'),
(7, 'LH-DEMO-007', 3, NULL, 2, 2, 2, '2026-12-20', '08:30:00', '09:00:00', 'Bệnh nhân vắng khi được gọi', 'NO_SHOW', 3, 2, '2026-12-19 15:00:00', '2026-12-20 08:40:00'),
(8, 'LH-E37E5B7ED7B843B', 1, NULL, 1, 1, 1, '2026-12-22', '09:30:00', '10:00:00', 'Đổi giờ kiểm thử', 'CANCELLED', 3, 8, '2026-12-21 19:47:58', '2026-12-21 19:48:01'),
(16, 'LH-609039824A', 1, NULL, 1, 1, 1, '2026-12-27', '10:00:00', '10:30:00', 'Admin đổi sang 10:00', 'CANCELLED', 3, 8, '2026-12-23 00:19:33', '2026-12-23 00:19:46'),
(17, 'WL-A6CE168F9E', 1, NULL, 1, 1, 1, '2026-12-23', '08:00:00', '08:15:00', 'Vòng khám đầy đủ thực tế v4', 'COMPLETED', 5, 2, '2026-12-23 00:19:46', '2026-12-23 00:19:46'),
(18, 'WL-C67D1EE539', 2, NULL, 1, 1, 1, '2026-12-23', '08:15:00', '08:30:00', 'Bệnh nhân bỏ về trước khi khám', 'CANCELLED', 3, 2, '2026-12-23 00:19:46', '2026-12-23 00:19:46'),
(23, 'LH-E64883F367', 1, NULL, 1, 1, 1, '2026-12-27', '10:00:00', '10:30:00', 'Admin đổi sang 10:00', 'CANCELLED', 3, 8, '2026-12-23 01:45:20', '2026-12-23 01:45:29'),
(24, 'WL-530E34B530', 1, NULL, 1, 1, 1, '2026-12-23', '08:15:00', '08:30:00', 'Vòng khám đầy đủ thực tế v4', 'COMPLETED', 5, 2, '2026-12-23 01:45:29', '2026-12-23 01:45:29'),
(25, 'WL-B7C2E094C9', 2, NULL, 1, 1, 1, '2026-12-23', '08:30:00', '08:45:00', 'Bệnh nhân bỏ về trước khi khám', 'CANCELLED', 3, 2, '2026-12-23 01:45:29', '2026-12-23 01:45:29'),
(26, 'LH-F3740A3C74', 6, NULL, 3, 3, 3, '2026-12-23', '08:00:00', '08:30:00', 'Nổi mụn', 'PENDING', 0, 15, '2026-12-23 03:07:30', '2026-12-23 03:07:30');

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
(8, 'Ho khan nhẹ 2 ngày', 'Hôm kia', 'Không', 'Không', 1, 1, '2026-12-21 12:47:58'),
(16, 'Bé bị ho nhẹ kèm sổ mũi từ sáng hôm qua', 'Sáng hôm qua', 'Chưa dùng thuốc', 'Không', 1, 1, '2026-12-22 17:19:33'),
(23, 'Bé bị ho nhẹ kèm sổ mũi từ sáng hôm qua', 'Sáng hôm qua', 'Chưa dùng thuốc', 'Không', 1, 1, '2026-12-22 18:45:20');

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
(47, 16, 8, 'CREATED', NULL, '{\"doctorId\": 1, \"specialtyId\": 1, \"roomId\": 1, \"appointmentDate\": \"2026-12-27\", \"startTime\": \"09:00:00\", \"endTime\": \"09:30:00\", \"status\": \"PENDING\"}', '2026-12-23 00:19:33'),
(48, 16, 1, 'CONFIRMED', '{\"status\":\"PENDING\"}', '{\"status\":\"CONFIRMED\"}', '2026-12-23 00:19:33'),
(49, 16, 1, 'RESCHEDULED', '{\"doctorId\": 1, \"specialtyId\": 1, \"roomId\": 1, \"appointmentDate\": \"2026-12-27\", \"startTime\": \"09:00:00\", \"endTime\": \"09:30:00\", \"status\": \"CONFIRMED\"}', '{\"doctorId\": 1, \"specialtyId\": 1, \"roomId\": 1, \"appointmentDate\": \"2026-12-27\", \"startTime\": \"10:00:00\", \"endTime\": \"10:30:00\", \"status\": \"CONFIRMED\"}', '2026-12-23 00:19:33'),
(50, 16, 1, 'CANCELLED', '{\"status\":\"CONFIRMED\"}', '{\"status\":\"CANCELLED\"}', '2026-12-23 00:19:46'),
(51, 17, 2, 'CREATED', NULL, '{\"status\":\"CONFIRMED\",\"walkIn\":true}', '2026-12-23 00:19:46'),
(52, 17, 2, 'CHECKED_IN', '{\"status\":\"CONFIRMED\"}', '{\"status\":\"CHECKED_IN\"}', '2026-12-23 00:19:46'),
(53, 18, 2, 'CREATED', NULL, '{\"status\":\"CONFIRMED\",\"walkIn\":true}', '2026-12-23 00:19:46'),
(54, 18, 2, 'CHECKED_IN', '{\"status\":\"CONFIRMED\"}', '{\"status\":\"CHECKED_IN\"}', '2026-12-23 00:19:46'),
(55, 18, 1, 'CANCELLED', '{\"status\":\"CHECKED_IN\"}', '{\"status\":\"CANCELLED\"}', '2026-12-23 00:19:46'),
(56, 17, 4, 'CHECKED_IN', '{\"status\":\"CHECKED_IN\"}', '{\"status\":\"CHECKED_IN\"}', '2026-12-23 00:19:46'),
(57, 17, 4, 'VISIT_STARTED', '{\"status\":\"CHECKED_IN\"}', '{\"status\":\"IN_PROGRESS\"}', '2026-12-23 00:19:46'),
(58, 17, 4, 'VISIT_COMPLETED', '{\"status\":\"IN_PROGRESS\"}', '{\"status\":\"COMPLETED\"}', '2026-12-23 00:19:46'),
(73, 23, 8, 'CREATED', NULL, '{\"doctorId\": 1, \"specialtyId\": 1, \"roomId\": 1, \"appointmentDate\": \"2026-12-27\", \"startTime\": \"09:00:00\", \"endTime\": \"09:30:00\", \"status\": \"PENDING\"}', '2026-12-23 01:45:20'),
(74, 23, 1, 'CONFIRMED', '{\"status\":\"PENDING\"}', '{\"status\":\"CONFIRMED\"}', '2026-12-23 01:45:20'),
(75, 23, 1, 'RESCHEDULED', '{\"doctorId\": 1, \"specialtyId\": 1, \"roomId\": 1, \"appointmentDate\": \"2026-12-27\", \"startTime\": \"09:00:00\", \"endTime\": \"09:30:00\", \"status\": \"CONFIRMED\"}', '{\"doctorId\": 1, \"specialtyId\": 1, \"roomId\": 1, \"appointmentDate\": \"2026-12-27\", \"startTime\": \"10:00:00\", \"endTime\": \"10:30:00\", \"status\": \"CONFIRMED\"}', '2026-12-23 01:45:20'),
(76, 23, 1, 'CANCELLED', '{\"status\":\"CONFIRMED\"}', '{\"status\":\"CANCELLED\"}', '2026-12-23 01:45:29'),
(77, 24, 2, 'CREATED', NULL, '{\"walkIn\":true,\"status\":\"CONFIRMED\"}', '2026-12-23 01:45:29'),
(78, 24, 2, 'CHECKED_IN', '{\"status\":\"CONFIRMED\"}', '{\"status\":\"CHECKED_IN\"}', '2026-12-23 01:45:29'),
(79, 25, 2, 'CREATED', NULL, '{\"walkIn\":true,\"status\":\"CONFIRMED\"}', '2026-12-23 01:45:29'),
(80, 25, 2, 'CHECKED_IN', '{\"status\":\"CONFIRMED\"}', '{\"status\":\"CHECKED_IN\"}', '2026-12-23 01:45:29'),
(81, 25, 1, 'CANCELLED', '{\"status\":\"CHECKED_IN\"}', '{\"status\":\"CANCELLED\"}', '2026-12-23 01:45:29'),
(82, 24, 4, 'CHECKED_IN', '{\"status\":\"CHECKED_IN\"}', '{\"status\":\"CHECKED_IN\"}', '2026-12-23 01:45:29'),
(83, 24, 4, 'VISIT_STARTED', '{\"status\":\"CHECKED_IN\"}', '{\"status\":\"IN_PROGRESS\"}', '2026-12-23 01:45:29'),
(84, 24, 4, 'VISIT_COMPLETED', '{\"status\":\"IN_PROGRESS\"}', '{\"status\":\"COMPLETED\"}', '2026-12-23 01:45:29'),
(85, 26, 15, 'CREATED', NULL, '{\"doctorId\": 3, \"specialtyId\": 3, \"roomId\": 3, \"appointmentDate\": \"2026-12-23\", \"startTime\": \"08:00:00\", \"endTime\": \"08:30:00\", \"status\": \"PENDING\"}', '2026-12-23 03:07:30');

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
(89, 1, 'DOCTOR_SAVE', 'DOCTOR', 1, '0ba81fc4-3402-4f2a-8292-454c89302e05', NULL, '2026-12-21 21:37:30'),
(90, 1, 'SETTINGS_SAVE', 'SETTINGS', 1, '0285a797-470f-4501-9493-3b3b65e42443', NULL, '2026-12-21 21:52:00'),
(91, 1, 'SETTINGS_SAVE', 'SETTINGS', 1, '19cbdf5d-b1c1-4a46-86e7-57b5a3f6af85', NULL, '2026-12-21 21:52:10'),
(92, 1, 'SETTINGS_SAVE', 'SETTINGS', 1, '01f3eda7-df87-4779-93cd-3017e07e5af8', NULL, '2026-12-21 21:55:04'),
(93, 1, 'SETTINGS_SAVE', 'SETTINGS', 1, 'e1aa42cb-f6d3-4245-8bc2-ec2709eefcfe', NULL, '2026-12-21 22:22:44'),
(94, 1, 'SCHEDULE_SAVE', 'SCHEDULE', 24, '9ed54335-a814-465f-94e9-48ef3af89160', NULL, '2026-12-22 11:12:54'),
(95, 8, 'APPOINTMENT_CREATE', 'APPOINTMENT', 12, 'd3f9b907-bb8c-4e0b-b1eb-983f6bdd118f', NULL, '2026-12-22 11:12:54'),
(96, 1, 'APPOINTMENT_CANCEL', 'APPOINTMENT', 12, 'ea6fa4d2-c75c-4c3d-850f-6064625e2f86', NULL, '2026-12-22 11:12:54'),
(97, 1, 'SCHEDULE_DISABLE', 'SCHEDULE', 24, '4f874896-71a6-4b2d-8581-e8abecd279ef', NULL, '2026-12-22 11:12:54'),
(98, 1, 'SCHEDULE_SAVE', 'SCHEDULE', 25, 'a671c043-7c38-458c-ac96-4141770e6817', NULL, '2026-12-22 23:41:46'),
(99, 1, 'SCHEDULE_SAVE', 'SCHEDULE', 26, '4c42fbae-b48b-4514-a3bc-72711754a253', NULL, '2026-12-22 23:41:46'),
(100, 8, 'APPOINTMENT_CREATE', 'APPOINTMENT', 13, '9f9ac8d2-1b87-41f7-a9d5-69814b825bcb', NULL, '2026-12-22 23:41:46'),
(101, 8, 'APPOINTMENT_CREATE', 'APPOINTMENT', 14, '8f3feb4a-ca11-4ea5-8b0c-ad9e9c5b0b39', NULL, '2026-12-22 23:41:46'),
(102, 2, 'WALKIN_CREATE', 'WALKIN', 8, 'b5ba8c74-4f64-40be-83a0-84dde9400cf4', NULL, '2026-12-22 23:41:47'),
(103, 4, 'QUEUE_CALL', 'QUEUE', 8, 'b7c7a546-d307-4529-99a9-88a1c36c1c4f', NULL, '2026-12-22 23:41:47'),
(104, 4, 'VISIT_START', 'VISIT', 5, 'fe7e42cb-2a2c-4e84-8ed0-d2e544bc6e30', NULL, '2026-12-22 23:41:47'),
(105, 4, 'LAB_CREATE', 'LAB', 5, '31a19670-fe3d-4648-b884-92d09f8c0163', NULL, '2026-12-22 23:41:47'),
(106, 2, 'INVOICE_GENERATE', 'INVOICE', 4, 'a967c85a-d686-429f-bc7e-74268bf97ec0', NULL, '2026-12-22 23:41:47'),
(107, 4, 'VISIT_COMPLETE', 'VISIT', 5, '17b58538-4be6-4286-865b-07a5c19e0e1d', NULL, '2026-12-22 23:41:47'),
(108, 4, 'PRESCRIPTION_SAVE', 'PRESCRIPTION', 6, 'e462addf-4020-43cb-acb5-956a8c4e51f8', NULL, '2026-12-22 23:41:47'),
(109, 4, 'LAB_CANCEL', 'LAB', 5, 'ed12fc6f-f7c1-4aec-a3aa-8e757757ef7e', NULL, '2026-12-22 23:41:47'),
(110, 8, 'INTAKE_SAVE', 'INTAKE', 13, 'a8ed7e46-6dcb-42fd-bb1e-201b5484e5ad', NULL, '2026-12-22 23:41:47'),
(111, 1, 'APPOINTMENT_CANCEL', 'APPOINTMENT', 13, 'e8843991-25e5-4c50-b909-7069c55411ad', NULL, '2026-12-22 23:41:47'),
(112, 1, 'APPOINTMENT_CANCEL', 'APPOINTMENT', 14, 'd8c57b3a-0651-42a9-86bf-d023be260a62', NULL, '2026-12-22 23:41:47'),
(113, 1, 'SCHEDULE_DISABLE', 'SCHEDULE', 25, '695be243-f425-44fd-8a11-147491f8a365', NULL, '2026-12-22 23:41:47'),
(114, 1, 'SCHEDULE_DISABLE', 'SCHEDULE', 26, 'd167161b-7b16-400c-a216-543ea267616b', NULL, '2026-12-22 23:41:47'),
(115, 8, 'RELATIVE_SAVE', 'RELATIVE', 5, '16b0f601-edfa-4d5d-a749-d932f89d16fc', NULL, '2026-12-23 00:19:32'),
(116, 8, 'APPOINTMENT_CREATE', 'APPOINTMENT', 16, '4d274941-cc6a-4126-8bd6-314f51fdd003', NULL, '2026-12-23 00:19:33'),
(117, 1, 'APPOINTMENT_CONFIRM', 'APPOINTMENT', 16, 'e49d00ef-9c1c-455d-8e6f-2f95cbdcf072', NULL, '2026-12-23 00:19:33'),
(118, 1, 'APPOINTMENT_RESCHEDULE', 'APPOINTMENT', 16, 'cf86a646-ff3e-45df-a2ec-44b35d17df6b', NULL, '2026-12-23 00:19:33'),
(119, 8, 'INTAKE_SAVE', 'INTAKE', 16, 'ae0cae3d-b28d-4d00-b636-d5a44c0bc8cb', NULL, '2026-12-23 00:19:33'),
(120, 1, 'APPOINTMENT_CANCEL', 'APPOINTMENT', 16, '5ee19159-04b7-49ac-a874-21896dfb33d4', NULL, '2026-12-23 00:19:46'),
(121, 8, 'RELATIVE_DELETE', 'RELATIVE', 5, 'e792de17-51fc-410e-91b5-9a97db3a2b0a', NULL, '2026-12-23 00:19:46'),
(122, 2, 'WALKIN_CREATE', 'WALKIN', 9, 'a6354c6f-5f1d-440a-84e1-7b79cedb3b1a', NULL, '2026-12-23 00:19:46'),
(123, 2, 'WALKIN_CREATE', 'WALKIN', 10, 'c0027825-5a90-4818-9e8f-b3af2a513e40', NULL, '2026-12-23 00:19:46'),
(124, 1, 'QUEUE_CANCEL', 'QUEUE', 10, 'd48895ec-e0af-4a2a-b485-0539c44033c1', NULL, '2026-12-23 00:19:46'),
(125, 4, 'QUEUE_CALL', 'QUEUE', 9, 'e14903e1-5e1c-46ee-81d2-26686801e368', NULL, '2026-12-23 00:19:46'),
(126, 4, 'QUEUE_REQUEUE', 'QUEUE', 9, 'aba44b3e-95ec-47f0-a925-ec5e59d43cbf', NULL, '2026-12-23 00:19:46'),
(127, 4, 'QUEUE_CALL', 'QUEUE', 9, '42f45858-7c25-445a-b8c0-e4bea2ebef77', NULL, '2026-12-23 00:19:46'),
(128, 4, 'VISIT_START', 'VISIT', 6, '13c9ee2b-5d9c-4225-8b90-5c507d0f8df2', NULL, '2026-12-23 00:19:46'),
(129, 4, 'VISIT_SAVE', 'VISIT', 6, '6504fb1f-537b-4405-82f7-ab49fa3e480c', NULL, '2026-12-23 00:19:46'),
(130, 4, 'LAB_CREATE', 'LAB', 6, '8ecfd0f0-0236-4209-b2a8-82bc7c881b92', NULL, '2026-12-23 00:19:46'),
(131, 4, 'LAB_CREATE', 'LAB', 7, '6900d088-e851-4934-ae2b-07049fa064e8', NULL, '2026-12-23 00:19:46'),
(132, 1, 'LAB_CANCEL', 'LAB', 7, '03610986-3b14-4326-a7cc-1ee77a40660e', NULL, '2026-12-23 00:19:46'),
(133, 7, 'LAB_ACCEPT', 'LAB', 6, '32963d09-24ff-42fa-8036-1a6eef678ea5', NULL, '2026-12-23 00:19:46'),
(134, 7, 'LAB_COMPLETE', 'LAB', 6, '78078f73-4e82-45af-94f3-20086a026a78', NULL, '2026-12-23 00:19:46'),
(135, 4, 'VISIT_COMPLETE', 'VISIT', 6, 'd1a61925-2420-49c3-b516-40df1d4dbf90', NULL, '2026-12-23 00:19:46'),
(136, 4, 'PRESCRIPTION_SAVE', 'PRESCRIPTION', 7, '3f62e791-d3e9-4cb0-b6ea-e9ee9308bcda', NULL, '2026-12-23 00:19:46'),
(137, 2, 'INVOICE_PAY', 'INVOICE', 5, 'a9f991ca-076c-49a0-8002-97b8cd698606', NULL, '2026-12-23 00:19:46'),
(138, 8, 'REVIEW_CREATE', 'REVIEW', 4, '269d997c-645d-4d60-9077-e9bfa3087d98', NULL, '2026-12-23 00:19:46'),
(142, 1, 'QUEUE_CHECK_IN', 'QUEUE', 11, 'c566a107-68cd-4daf-a3c7-620c738ecebb', NULL, '2026-12-23 00:26:33'),
(146, 1, 'QUEUE_CHECK_IN', 'QUEUE', 12, '2d7b8d10-4840-4382-bcad-713b3f50acd8', NULL, '2026-12-23 00:26:58'),
(147, 4, 'QUEUE_CALL', 'QUEUE', 12, 'bb4aada0-4243-4b18-b4a2-af6fc59053c1', NULL, '2026-12-23 00:26:58'),
(148, 4, 'VISIT_START', 'VISIT', 7, 'b1b0507f-6059-4f67-9f7b-039fcfaf5d3a', NULL, '2026-12-23 00:26:58'),
(149, 4, 'LAB_CREATE', 'LAB', 8, 'd7279685-98de-4ec1-aa6d-e481a538ce3b', NULL, '2026-12-23 00:26:58'),
(150, 7, 'LAB_ACCEPT', 'LAB', 8, 'b1e24428-be4f-4dd9-a5a4-56e8c9362717', NULL, '2026-12-23 00:26:58'),
(151, 7, 'LAB_COMPLETE', 'LAB', 8, '883af6d5-9049-4470-8047-f38f1e1ed2d9', NULL, '2026-12-23 00:26:58'),
(152, 4, 'VISIT_SAVE', 'VISIT', 7, 'b60bed87-093b-41b9-bd7d-7fe0e34b2962', NULL, '2026-12-23 00:26:58'),
(153, 4, 'VISIT_COMPLETE', 'VISIT', 7, '1845adef-8f08-4bc8-b696-8aaf8ecbb54d', NULL, '2026-12-23 00:26:58'),
(154, 4, 'PRESCRIPTION_SAVE', 'PRESCRIPTION', 8, 'c20df110-1dbf-410b-bd06-fe0814f439ff', NULL, '2026-12-23 00:26:58'),
(155, 2, 'INVOICE_PAY', 'INVOICE', 6, '3abca792-5923-444e-bb75-87ddd6400d0f', NULL, '2026-12-23 00:26:58'),
(156, 1, 'INVOICE_REFUND', 'INVOICE', 6, '96177866-c39c-40be-9ee9-985347689888', NULL, '2026-12-23 00:26:58'),
(160, 1, 'QUEUE_CHECK_IN', 'QUEUE', 13, 'dbdcf835-c9f0-49bc-9e04-9df69f17c048', NULL, '2026-12-23 00:28:08'),
(161, 4, 'QUEUE_CALL', 'QUEUE', 13, 'e92b6562-2add-4c57-b8de-ba303a454551', NULL, '2026-12-23 00:28:08'),
(162, 4, 'VISIT_START', 'VISIT', 8, '278cfa8a-3a37-4286-bba9-3d48ec0e6f14', NULL, '2026-12-23 00:28:08'),
(163, 4, 'LAB_CREATE', 'LAB', 9, 'b37ead2f-b2a9-4647-8a7e-146132fbcbfd', NULL, '2026-12-23 00:28:08'),
(164, 7, 'LAB_ACCEPT', 'LAB', 9, '3ab965b7-4b6b-4071-b556-ef17ddc0cfe5', NULL, '2026-12-23 00:28:08'),
(165, 7, 'LAB_COMPLETE', 'LAB', 9, '940fb172-44b6-4394-8558-a0bf9473c366', NULL, '2026-12-23 00:28:08'),
(166, 4, 'VISIT_SAVE', 'VISIT', 8, '63e14bf1-a89f-4e3d-bf96-25be61e477a7', NULL, '2026-12-23 00:28:08'),
(167, 4, 'VISIT_COMPLETE', 'VISIT', 8, '278056a0-b3d2-4ca5-aeee-0f7013f0fed6', NULL, '2026-12-23 00:28:08'),
(168, 4, 'PRESCRIPTION_SAVE', 'PRESCRIPTION', 9, '872a4c10-794c-4bd7-aa39-502baf531092', NULL, '2026-12-23 00:28:08'),
(169, 2, 'INVOICE_PAY', 'INVOICE', 7, '615ca4f3-02b8-4bcc-a118-e5a6a6d387d9', NULL, '2026-12-23 00:28:08'),
(170, 1, 'INVOICE_REFUND', 'INVOICE', 7, '3f201b0c-7c90-42fa-b27b-b5e520271734', NULL, '2026-12-23 00:28:08'),
(174, 1, 'QUEUE_CHECK_IN', 'QUEUE', 14, '85ef885a-3aef-4ece-88a5-e701521564aa', NULL, '2026-12-23 00:31:38'),
(175, 4, 'QUEUE_CALL', 'QUEUE', 14, '8e9c02a2-a570-4fe1-8749-230828d0e249', NULL, '2026-12-23 00:31:38'),
(176, 4, 'VISIT_START', 'VISIT', 9, '459116e4-43ff-452d-8819-00c73a4d8c9b', NULL, '2026-12-23 00:31:38'),
(177, 4, 'LAB_CREATE', 'LAB', 10, 'b217c964-0188-42af-b904-a7edd6181108', NULL, '2026-12-23 00:31:38'),
(178, 7, 'LAB_ACCEPT', 'LAB', 10, 'a09d549c-1fe9-4ff3-b8f7-3990eb75f486', NULL, '2026-12-23 00:31:38'),
(179, 7, 'LAB_COMPLETE', 'LAB', 10, 'd8f9a18e-32cb-404c-822a-fb5c927e65d7', NULL, '2026-12-23 00:31:38'),
(180, 4, 'VISIT_SAVE', 'VISIT', 9, 'b99fc134-a841-4232-9f14-5b90a250a0ef', NULL, '2026-12-23 00:31:38'),
(181, 4, 'VISIT_COMPLETE', 'VISIT', 9, 'f3b5f4a4-4f51-42d9-97de-fd79ad628491', NULL, '2026-12-23 00:31:38'),
(182, 4, 'PRESCRIPTION_SAVE', 'PRESCRIPTION', 10, 'abb0aaba-e30c-4fec-a7ef-9425b4c7c567', NULL, '2026-12-23 00:31:38'),
(183, 2, 'INVOICE_PAY', 'INVOICE', 8, 'cddb4f15-c49e-486e-a999-e2719b5303dd', NULL, '2026-12-23 00:31:38'),
(184, 1, 'INVOICE_REFUND', 'INVOICE', 8, '5adcaa8e-a222-46ab-bef8-91ea732ee47e', NULL, '2026-12-23 00:31:38'),
(185, 8, 'RELATIVE_SAVE', 'RELATIVE', 10, '25b4d30e-16a0-45ea-9d93-8c37ba7ad4be', NULL, '2026-12-23 01:45:20'),
(186, 8, 'APPOINTMENT_CREATE', 'APPOINTMENT', 23, 'e8560eb3-91c8-45d6-92b2-533cf8275943', NULL, '2026-12-23 01:45:20'),
(187, 1, 'APPOINTMENT_CONFIRM', 'APPOINTMENT', 23, '63ca05cb-e7f1-4c45-8615-8648dfd40b81', NULL, '2026-12-23 01:45:20'),
(188, 1, 'APPOINTMENT_RESCHEDULE', 'APPOINTMENT', 23, '4acccf8a-e96e-47f4-a8a7-e8d358582921', NULL, '2026-12-23 01:45:20'),
(189, 8, 'INTAKE_SAVE', 'INTAKE', 23, '0e393464-dde1-4fd0-9dfe-914c0b3bd06f', NULL, '2026-12-23 01:45:20'),
(190, 1, 'APPOINTMENT_CANCEL', 'APPOINTMENT', 23, '6190a9e4-675e-44ec-b620-24c9e5004e5a', NULL, '2026-12-23 01:45:29'),
(191, 8, 'RELATIVE_DELETE', 'RELATIVE', 10, 'f58704e5-c2f2-4f7b-9166-88d9b28bca46', NULL, '2026-12-23 01:45:29'),
(192, 2, 'WALKIN_CREATE', 'WALKIN', 15, '52335139-a471-48f9-ad2e-72d5e4ff0dd8', NULL, '2026-12-23 01:45:29'),
(193, 2, 'WALKIN_CREATE', 'WALKIN', 16, 'fc789247-4451-4e4b-bdf8-c1fb95f7a1ae', NULL, '2026-12-23 01:45:29'),
(194, 1, 'QUEUE_CANCEL', 'QUEUE', 16, '0ec7b38b-e091-48f1-9166-5d9589f1f435', NULL, '2026-12-23 01:45:29'),
(195, 4, 'QUEUE_CALL', 'QUEUE', 15, '5f377201-fbd1-440c-b8ad-8801e537012e', NULL, '2026-12-23 01:45:29'),
(196, 4, 'QUEUE_REQUEUE', 'QUEUE', 15, 'fe39ffc4-c3ad-43d7-9e4b-8ebc37427a16', NULL, '2026-12-23 01:45:29'),
(197, 4, 'QUEUE_CALL', 'QUEUE', 15, '4a41f589-a04f-4128-bd6f-c382de015177', NULL, '2026-12-23 01:45:29'),
(198, 4, 'VISIT_START', 'VISIT', 10, '334f2123-41d4-4a7b-9892-4c7faedd7ef5', NULL, '2026-12-23 01:45:29'),
(199, 4, 'VISIT_SAVE', 'VISIT', 10, 'bb65fd6b-3dce-4fc0-b0a9-c95c89f353fc', NULL, '2026-12-23 01:45:29'),
(200, 4, 'LAB_CREATE', 'LAB', 11, '561cfb18-6e75-44a0-add1-016168a233eb', NULL, '2026-12-23 01:45:29'),
(201, 4, 'LAB_CREATE', 'LAB', 12, 'a3ab9c40-85b8-451a-bcf0-c3696785ffc6', NULL, '2026-12-23 01:45:29'),
(202, 1, 'LAB_CANCEL', 'LAB', 12, '261bd064-197e-46b8-bb01-09a1cceec5df', NULL, '2026-12-23 01:45:29'),
(203, 7, 'LAB_ACCEPT', 'LAB', 11, '71f7027a-b117-47bc-9b09-9c7ea6156305', NULL, '2026-12-23 01:45:29'),
(204, 7, 'LAB_COMPLETE', 'LAB', 11, '6803a493-c94b-4d43-be0b-480c37649485', NULL, '2026-12-23 01:45:29'),
(205, 4, 'VISIT_COMPLETE', 'VISIT', 10, 'd8115546-a3cd-4165-9e4f-913213e3ce24', NULL, '2026-12-23 01:45:29'),
(206, 4, 'PRESCRIPTION_SAVE', 'PRESCRIPTION', 11, '911c98f9-32be-4545-a216-3eb642dac76a', NULL, '2026-12-23 01:45:29'),
(207, 2, 'INVOICE_PAY', 'INVOICE', 9, 'e9eaa707-e3f3-40eb-b18b-86ea9b6c68af', NULL, '2026-12-23 01:45:29'),
(208, 8, 'REVIEW_CREATE', 'REVIEW', 5, '91bcfc04-e194-433c-a20e-558af3071bd1', NULL, '2026-12-23 01:45:29'),
(209, 15, 'APPOINTMENT_CREATE', 'APPOINTMENT', 26, '0ed0332e-e568-42f1-a606-ba75fd8bd8b8', NULL, '2026-12-23 03:07:30'),
(210, 8, 'RELATIVE_SAVE', 'RELATIVE', 11, '0ef6652f-b370-4b71-847b-80ded5ae1159', NULL, '2026-12-23 03:37:42'),
(211, 8, 'APPOINTMENT_CREATE', 'APPOINTMENT', 27, 'cfe4848d-cdb7-45bd-b6c9-a4f56534fe83', NULL, '2026-12-23 03:37:43'),
(212, 2, 'QUEUE_CHECK_IN', 'QUEUE', 17, '1c07a6c6-6199-483b-a125-796ec72676b9', NULL, '2026-12-23 03:37:43'),
(213, 4, 'QUEUE_CALL', 'QUEUE', 17, 'f12bac2b-81c1-4985-b28d-606967612d17', NULL, '2026-12-23 03:37:43'),
(214, 4, 'VISIT_START', 'VISIT', 11, 'bc9cf3aa-acbc-4823-a350-f7d014cec9ae', NULL, '2026-12-23 03:37:43'),
(215, 4, 'VISIT_SAVE', 'VISIT', 11, '776bd0d4-1891-436f-b05c-8fc0330cef88', NULL, '2026-12-23 03:37:43'),
(216, 4, 'VISIT_COMPLETE', 'VISIT', 11, 'efb9bcc5-1ea1-42e4-8fb2-f1c45d7e7f18', NULL, '2026-12-23 03:37:43'),
(217, 8, 'RELATIVE_DELETE', 'RELATIVE', 11, '6c698049-3f61-4ae0-b223-30142534bceb', NULL, '2026-12-23 03:37:43');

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
('ai_model', 'gemini-3.5-flash-lite', 'Mô hình AI Chat (VD: gemini-2.5-flash hoặc gpt-4.1-mini)', 1, '2026-12-21 22:22:43'),
('ai_provider', 'auto', 'Nhà cung cấp AI Chat (auto / gemini / openai)', NULL, '2026-12-21 21:19:34'),
('bank_account', '0123456789', 'Số tài khoản nhận viện phí', 1, '2026-12-21 20:00:05'),
('bank_code', 'VCB', 'Mã ngân hàng VietQR (VD: VCB, MB, TCB, BIDV)', 1, '2026-12-21 20:00:05'),
('bank_owner', 'PHONG KHAM DA KHOA CLINICBOOK', 'Chủ tài khoản ngân hàng', 1, '2026-12-21 20:00:05'),
('clinic_address', '123 Nguyễn Văn Cừ, Quận 5, TP. Hồ Chí Minh', 'Địa chỉ phòng khám', 1, '2026-12-21 20:00:05'),
('clinic_name', 'Phòng khám Đa khoa ClinicBook', 'Tên phòng khám', 1, '2026-12-21 20:00:05'),
('clinic_phone', '1900 6868', 'Hotline hỗ trợ', 1, '2026-12-21 20:00:05'),
('gemini_api_key', '', 'Google Gemini API Key (bắt đầu bằng AIza... - nhập để bật Chat AI)', 1, '2026-12-21 21:52:00'),
('openai_api_key', '', 'OpenAI API Key (bắt đầu bằng sk-... - tùy chọn thay thế Gemini)', 1, '2026-12-21 21:52:10'),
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
(4, 17, 1, 1, 5, 'Quy trình khám rất logic và nhanh chóng!', '2026-12-23 00:19:46'),
(5, 24, 1, 1, 5, 'Quy trình khám rất logic và nhanh chóng!', '2026-12-23 01:45:29');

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
(23, 5, 5, '2026-12-31', '08:00:00', '12:00:00', 1, '2026-12-21 20:25:07', '2026-12-21 20:25:07'),
(24, 1, 1, '2026-12-28', '08:00:00', '12:00:00', 0, '2026-12-22 11:12:54', '2026-12-22 11:12:54'),
(25, 1, 1, '2026-12-29', '08:00:00', '12:00:00', 0, '2026-12-22 23:41:46', '2026-12-22 23:41:47'),
(26, 2, 2, '2026-12-29', '08:00:00', '12:00:00', 0, '2026-12-22 23:41:46', '2026-12-22 23:41:47'),
(27, 2, 2, '2026-12-23', '08:00:00', '12:00:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(28, 3, 3, '2026-12-23', '08:00:00', '12:00:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(29, 4, 4, '2026-12-23', '08:00:00', '12:00:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(30, 1, 1, '2026-12-23', '13:30:00', '17:30:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(31, 2, 2, '2026-12-23', '13:30:00', '17:30:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(32, 3, 3, '2026-12-23', '13:30:00', '17:30:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(33, 4, 4, '2026-12-23', '13:30:00', '17:30:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(34, 5, 5, '2026-12-23', '13:30:00', '17:30:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(35, 1, 1, '2026-12-24', '08:00:00', '12:00:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(36, 2, 2, '2026-12-24', '08:00:00', '12:00:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(37, 4, 4, '2026-12-24', '08:00:00', '12:00:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(38, 1, 1, '2026-12-24', '13:30:00', '17:30:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(39, 2, 2, '2026-12-24', '13:30:00', '17:30:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(40, 3, 3, '2026-12-24', '13:30:00', '17:30:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(41, 4, 4, '2026-12-24', '13:30:00', '17:30:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(42, 5, 5, '2026-12-24', '13:30:00', '17:30:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(43, 1, 1, '2026-12-25', '08:00:00', '12:00:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(44, 2, 2, '2026-12-25', '08:00:00', '12:00:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(45, 3, 3, '2026-12-25', '08:00:00', '12:00:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(46, 4, 4, '2026-12-25', '08:00:00', '12:00:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(47, 1, 1, '2026-12-25', '13:30:00', '17:30:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(48, 2, 2, '2026-12-25', '13:30:00', '17:30:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(49, 3, 3, '2026-12-25', '13:30:00', '17:30:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(50, 4, 4, '2026-12-25', '13:30:00', '17:30:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(51, 5, 5, '2026-12-25', '13:30:00', '17:30:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(52, 1, 1, '2026-12-26', '08:00:00', '12:00:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(53, 2, 2, '2026-12-26', '08:00:00', '12:00:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(54, 3, 3, '2026-12-26', '08:00:00', '12:00:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(55, 4, 4, '2026-12-26', '08:00:00', '12:00:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(56, 1, 1, '2026-12-27', '08:00:00', '12:00:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(57, 2, 2, '2026-12-27', '08:00:00', '12:00:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(58, 3, 3, '2026-12-27', '08:00:00', '12:00:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(59, 4, 4, '2026-12-27', '08:00:00', '12:00:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(60, 5, 5, '2026-12-27', '08:00:00', '12:00:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(61, 2, 2, '2026-12-28', '08:00:00', '12:00:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(62, 3, 3, '2026-12-28', '08:00:00', '12:00:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42'),
(63, 4, 4, '2026-12-28', '08:00:00', '12:00:00', 1, '2026-12-23 00:10:42', '2026-12-23 00:10:42');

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
(5, 'HD-5B6A35EE6A', 17, 1, 250000, 120000, 12000, 382000, 'BANK_QR', 'PAID', 2, '2026-12-23 00:19:46', 'Thu đủ qua VietQR', '2026-12-23 00:19:46', '2026-12-23 00:19:46'),
(9, 'HD-3225369C2B', 24, 1, 250000, 120000, 12000, 382000, 'BANK_QR', 'PAID', 2, '2026-12-23 01:45:29', 'Thu đủ qua VietQR', '2026-12-23 01:45:29', '2026-12-23 01:45:29');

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
(6, 6, 1, 7, 'COMPLETED', 'Tổng phân tích tế bào máu', NULL, '2026-12-23 00:19:46', '2026-12-23 00:19:46'),
(7, 6, 2, NULL, 'CANCELLED', 'XN hủy bởi Admin', 'Admin hủy phiếu dư', '2026-12-23 00:19:46', '2026-12-23 00:19:46'),
(11, 10, 1, 7, 'COMPLETED', 'Tổng phân tích tế bào máu', NULL, '2026-12-23 01:45:29', '2026-12-23 01:45:29'),
(12, 10, 2, NULL, 'CANCELLED', 'XN hủy bởi Admin', 'Admin hủy phiếu dư', '2026-12-23 01:45:29', '2026-12-23 01:45:29');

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
(4, 6, 7, 'WBC 7.4 G/L; HGB 13.8 g/dL (Bình thường)', '2026-12-23 00:19:46', '2026-12-23 00:19:46', '2026-12-23 00:19:46'),
(8, 11, 7, 'WBC 7.4 G/L; HGB 13.8 g/dL (Bình thường)', '2026-12-23 01:45:29', '2026-12-23 01:45:29', '2026-12-23 01:45:29');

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
(1, 'TH-PARA500', 'Paracetamol 500mg', 'Viên', 'Uống 1 viên x 3 lần/ngày sau ăn khi sốt > 38.5°C', 2000, 500, 1, '2026-12-21 20:00:03', '2026-12-23 01:52:07'),
(2, 'TH-AMOX500', 'Amoxicillin 500mg', 'Viên', 'Uống 1 viên x 3 lần/ngày sau ăn trong 5 ngày', 4500, 300, 1, '2026-12-21 20:00:03', '2026-12-21 20:00:03'),
(3, 'TH-VITC500', 'Vitamin C 500mg', 'Viên', 'Uống 1 viên/ngày vào buổi sáng sau ăn', 3000, 400, 1, '2026-12-21 20:00:03', '2026-12-21 20:00:03'),
(4, 'TH-OMEP20', 'Omeprazole 20mg', 'Viên', 'Uống 1 viên trước ăn sáng 30 phút', 5000, 250, 1, '2026-12-21 20:00:03', '2026-12-21 20:00:03'),
(5, 'TH-CETI10', 'Cetirizine 10mg', 'Viên', 'Uống 1 viên/ngày vào buổi tối', 3500, 350, 1, '2026-12-21 20:00:03', '2026-12-21 20:00:03'),
(6, 'TH-AMLO5', 'Amlodipine 5mg', 'Viên', 'Uống 1 viên/ngày vào buổi sáng theo chỉ định', 6000, 200, 1, '2026-12-21 20:00:03', '2026-12-23 00:10:41'),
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
(49, 9, 'VISIT_COMPLETED', 'Đơn thuốc điện tử đã sẵn sàng', 'Bác sĩ đã kê đơn thuốc cho lượt khám của bạn. Bạn có thể xem và in trong mục Lượt khám.', '{}', 0, NULL, '2026-12-21 21:37:30'),
(50, 2, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-96A53271B7', 'Có lịch đặt khám ngày 2026-12-28 lúc 08:00.', '{}', 0, NULL, '2026-12-22 11:12:54'),
(51, 3, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-96A53271B7', 'Có lịch đặt khám ngày 2026-12-28 lúc 08:00.', '{}', 0, NULL, '2026-12-22 11:12:54'),
(52, 4, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-96A53271B7', 'Có lịch đặt khám ngày 2026-12-28 lúc 08:00.', '{}', 0, NULL, '2026-12-22 11:12:54'),
(53, 8, 'APPOINTMENT_CANCELLED', 'Lịch khám đã hủy', 'Lịch khám của bạn đã được chuyển sang trạng thái Đã hủy.', '{}', 0, NULL, '2026-12-22 11:12:54'),
(54, 4, 'APPOINTMENT_CANCELLED', 'Lịch khám đã hủy', 'Lịch khám của bạn đã được chuyển sang trạng thái Đã hủy.', '{}', 0, NULL, '2026-12-22 11:12:54'),
(55, 2, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-CA2CF5B3F8', 'Có lịch đặt khám ngày 2026-12-29 lúc 09:00.', '{}', 0, NULL, '2026-12-22 23:41:46'),
(56, 3, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-CA2CF5B3F8', 'Có lịch đặt khám ngày 2026-12-29 lúc 09:00.', '{}', 0, NULL, '2026-12-22 23:41:46'),
(57, 4, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-CA2CF5B3F8', 'Có lịch đặt khám ngày 2026-12-29 lúc 09:00.', '{}', 0, NULL, '2026-12-22 23:41:46'),
(58, 2, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-7D0BC63513', 'Có lịch đặt khám ngày 2026-12-29 lúc 09:00.', '{}', 0, NULL, '2026-12-22 23:41:46'),
(59, 3, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-7D0BC63513', 'Có lịch đặt khám ngày 2026-12-29 lúc 09:00.', '{}', 0, NULL, '2026-12-22 23:41:46'),
(60, 5, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-7D0BC63513', 'Có lịch đặt khám ngày 2026-12-29 lúc 09:00.', '{}', 0, NULL, '2026-12-22 23:41:46'),
(61, 9, 'QUEUE_UPDATED', 'Mời vào phòng khám – Số #1', 'Đến lượt khám của bạn! Vui lòng di chuyển vào phòng khám ngay.', '{}', 0, NULL, '2026-12-22 23:41:47'),
(62, 4, 'QUEUE_UPDATED', 'Mời vào phòng khám – Số #1', 'Đến lượt khám của bạn! Vui lòng di chuyển vào phòng khám ngay.', '{}', 0, NULL, '2026-12-22 23:41:47'),
(63, 7, 'LAB_ORDER_CREATED', 'Yêu cầu xét nghiệm mới #5', 'Bác sĩ vừa tạo chỉ định xét nghiệm mới cần tiếp nhận.', '{}', 0, NULL, '2026-12-22 23:41:47'),
(64, 9, 'VISIT_COMPLETED', 'Lượt khám đã hoàn thành', 'Bác sĩ đã hoàn tất lượt khám. Bạn có thể xem chẩn đoán, đơn thuốc, hóa đơn và gửi đánh giá.', '{}', 0, NULL, '2026-12-22 23:41:47'),
(65, 4, 'VISIT_COMPLETED', 'Lượt khám đã hoàn thành', 'Bác sĩ đã hoàn tất lượt khám. Bạn có thể xem chẩn đoán, đơn thuốc, hóa đơn và gửi đánh giá.', '{}', 0, NULL, '2026-12-22 23:41:47'),
(66, 9, 'VISIT_COMPLETED', 'Đơn thuốc điện tử đã sẵn sàng', 'Bác sĩ đã kê đơn thuốc cho lượt khám của bạn. Bạn có thể xem và in trong mục Lượt khám.', '{}', 0, NULL, '2026-12-22 23:41:47'),
(67, 8, 'APPOINTMENT_CANCELLED', 'Lịch khám đã hủy', 'Lịch khám của bạn đã được chuyển sang trạng thái Đã hủy.', '{}', 0, NULL, '2026-12-22 23:41:47'),
(68, 4, 'APPOINTMENT_CANCELLED', 'Lịch khám đã hủy', 'Lịch khám của bạn đã được chuyển sang trạng thái Đã hủy.', '{}', 0, NULL, '2026-12-22 23:41:47'),
(69, 8, 'APPOINTMENT_CANCELLED', 'Lịch khám đã hủy', 'Lịch khám của bạn đã được chuyển sang trạng thái Đã hủy.', '{}', 0, NULL, '2026-12-22 23:41:47'),
(70, 5, 'APPOINTMENT_CANCELLED', 'Lịch khám đã hủy', 'Lịch khám của bạn đã được chuyển sang trạng thái Đã hủy.', '{}', 0, NULL, '2026-12-22 23:41:47'),
(71, 1, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-609039824A', 'Có lịch đặt khám ngày 2026-12-27 lúc 09:00.', '{}', 0, NULL, '2026-12-23 00:19:33'),
(72, 2, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-609039824A', 'Có lịch đặt khám ngày 2026-12-27 lúc 09:00.', '{}', 0, NULL, '2026-12-23 00:19:33'),
(73, 3, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-609039824A', 'Có lịch đặt khám ngày 2026-12-27 lúc 09:00.', '{}', 0, NULL, '2026-12-23 00:19:33'),
(74, 4, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-609039824A', 'Có lịch đặt khám ngày 2026-12-27 lúc 09:00.', '{}', 0, NULL, '2026-12-23 00:19:33'),
(75, 8, 'APPOINTMENT_UPDATED', 'Lịch khám đã được xác nhận', 'Lịch khám của bạn đã được lễ tân xác nhận. Vui lòng đến đúng giờ hẹn.', '{}', 0, NULL, '2026-12-23 00:19:33'),
(76, 4, 'APPOINTMENT_UPDATED', 'Lịch khám đã được xác nhận', 'Lịch khám của bạn đã được lễ tân xác nhận. Vui lòng đến đúng giờ hẹn.', '{}', 0, NULL, '2026-12-23 00:19:33'),
(77, 8, 'APPOINTMENT_UPDATED', 'Lịch khám đã được đổi giờ', 'Lịch khám đã chuyển sang 2026-12-27 lúc 10:00 (đã xác nhận).', '{}', 0, NULL, '2026-12-23 00:19:33'),
(78, 4, 'APPOINTMENT_UPDATED', 'Lịch khám đã được đổi giờ', 'Lịch khám đã chuyển sang 2026-12-27 lúc 10:00 (đã xác nhận).', '{}', 0, NULL, '2026-12-23 00:19:33'),
(79, 8, 'APPOINTMENT_CANCELLED', 'Lịch khám đã hủy', 'Lịch khám của bạn đã được chuyển sang trạng thái Đã hủy.', '{}', 0, NULL, '2026-12-23 00:19:46'),
(80, 4, 'APPOINTMENT_CANCELLED', 'Lịch khám đã hủy', 'Lịch khám của bạn đã được chuyển sang trạng thái Đã hủy.', '{}', 0, NULL, '2026-12-23 00:19:46'),
(81, 8, 'PATIENT_CHECKED_IN', 'Tiếp đón Walk-in · Số #1', 'Bạn đã được cấp số thứ tự #1. Vui lòng chờ gọi tên tại phòng khám.', '{}', 0, NULL, '2026-12-23 00:19:46'),
(82, 4, 'PATIENT_CHECKED_IN', 'Tiếp đón Walk-in · Số #1', 'Bạn đã được cấp số thứ tự #1. Vui lòng chờ gọi tên tại phòng khám.', '{}', 0, NULL, '2026-12-23 00:19:46'),
(83, 9, 'PATIENT_CHECKED_IN', 'Tiếp đón Walk-in · Số #2', 'Bạn đã được cấp số thứ tự #2. Vui lòng chờ gọi tên tại phòng khám.', '{}', 0, NULL, '2026-12-23 00:19:46'),
(84, 4, 'PATIENT_CHECKED_IN', 'Tiếp đón Walk-in · Số #2', 'Bạn đã được cấp số thứ tự #2. Vui lòng chờ gọi tên tại phòng khám.', '{}', 0, NULL, '2026-12-23 00:19:46'),
(85, 9, 'APPOINTMENT_CANCELLED', 'Đã hủy phiếu chờ', 'Phiếu thứ tự chờ khám của bạn đã được hủy theo yêu cầu tại quầy.', '{}', 0, NULL, '2026-12-23 00:19:46'),
(86, 4, 'APPOINTMENT_CANCELLED', 'Đã hủy phiếu chờ', 'Phiếu thứ tự chờ khám của bạn đã được hủy theo yêu cầu tại quầy.', '{}', 0, NULL, '2026-12-23 00:19:46'),
(87, 8, 'QUEUE_UPDATED', 'Mời vào phòng khám – Số #1', 'Đến lượt khám của bạn! Vui lòng di chuyển vào phòng khám ngay.', '{}', 0, NULL, '2026-12-23 00:19:46'),
(88, 4, 'QUEUE_UPDATED', 'Mời vào phòng khám – Số #1', 'Đến lượt khám của bạn! Vui lòng di chuyển vào phòng khám ngay.', '{}', 0, NULL, '2026-12-23 00:19:46'),
(89, 8, 'QUEUE_UPDATED', 'Đưa lại vào hàng đợi · Số #3', 'Bạn đã được cấp lại số #3 cuối hàng đợi. Vui lòng chú ý khi được gọi tên.', '{}', 0, NULL, '2026-12-23 00:19:46'),
(90, 4, 'QUEUE_UPDATED', 'Đưa lại vào hàng đợi · Số #3', 'Bạn đã được cấp lại số #3 cuối hàng đợi. Vui lòng chú ý khi được gọi tên.', '{}', 0, NULL, '2026-12-23 00:19:46'),
(91, 8, 'QUEUE_UPDATED', 'Mời vào phòng khám – Số #3', 'Đến lượt khám của bạn! Vui lòng di chuyển vào phòng khám ngay.', '{}', 0, NULL, '2026-12-23 00:19:46'),
(92, 4, 'QUEUE_UPDATED', 'Mời vào phòng khám – Số #3', 'Đến lượt khám của bạn! Vui lòng di chuyển vào phòng khám ngay.', '{}', 0, NULL, '2026-12-23 00:19:46'),
(93, 7, 'LAB_ORDER_CREATED', 'Yêu cầu xét nghiệm mới #6', 'Bác sĩ vừa tạo chỉ định xét nghiệm mới cần tiếp nhận.', '{}', 0, NULL, '2026-12-23 00:19:46'),
(94, 7, 'LAB_ORDER_CREATED', 'Yêu cầu xét nghiệm mới #7', 'Bác sĩ vừa tạo chỉ định xét nghiệm mới cần tiếp nhận.', '{}', 0, NULL, '2026-12-23 00:19:46'),
(95, 8, 'LAB_RESULT_UPDATED', 'Đã có kết quả xét nghiệm #6', 'Kỹ thuật viên đã trả kết quả xét nghiệm. Bác sĩ và bệnh nhân có thể xem ngay.', '{}', 0, NULL, '2026-12-23 00:19:46'),
(96, 4, 'LAB_RESULT_UPDATED', 'Đã có kết quả xét nghiệm #6', 'Kỹ thuật viên đã trả kết quả xét nghiệm. Bác sĩ và bệnh nhân có thể xem ngay.', '{}', 0, NULL, '2026-12-23 00:19:46'),
(97, 8, 'VISIT_COMPLETED', 'Lượt khám đã hoàn thành', 'Bác sĩ đã hoàn tất lượt khám. Bạn có thể xem chẩn đoán, đơn thuốc, thanh toán hóa đơn và gửi đánh giá.', '{}', 0, NULL, '2026-12-23 00:19:46'),
(98, 4, 'VISIT_COMPLETED', 'Lượt khám đã hoàn thành', 'Bác sĩ đã hoàn tất lượt khám. Bạn có thể xem chẩn đoán, đơn thuốc, thanh toán hóa đơn và gửi đánh giá.', '{}', 0, NULL, '2026-12-23 00:19:46'),
(99, 1, 'INVOICE_UPDATED', 'Có hóa đơn mới cần thu phí', 'Bác sĩ vừa hoàn thành lượt khám #6. Hóa đơn viện phí đã sẵn sàng tại quầy thu ngân.', '{}', 0, NULL, '2026-12-23 00:19:46'),
(100, 2, 'INVOICE_UPDATED', 'Có hóa đơn mới cần thu phí', 'Bác sĩ vừa hoàn thành lượt khám #6. Hóa đơn viện phí đã sẵn sàng tại quầy thu ngân.', '{}', 0, NULL, '2026-12-23 00:19:46'),
(101, 3, 'INVOICE_UPDATED', 'Có hóa đơn mới cần thu phí', 'Bác sĩ vừa hoàn thành lượt khám #6. Hóa đơn viện phí đã sẵn sàng tại quầy thu ngân.', '{}', 0, NULL, '2026-12-23 00:19:46'),
(102, 8, 'VISIT_COMPLETED', 'Đơn thuốc điện tử đã sẵn sàng', 'Bác sĩ đã kê đơn thuốc cho lượt khám của bạn. Bạn có thể xem và in trong mục Lượt khám.', '{}', 0, NULL, '2026-12-23 00:19:46'),
(103, 8, 'INVOICE_PAID', 'Đã thanh toán hóa đơn HD-5B6A35EE6A', 'Thanh toán 382.000đ thành công.', '{}', 0, NULL, '2026-12-23 00:19:46'),
(104, 4, 'INVOICE_PAID', 'Đã thanh toán hóa đơn HD-5B6A35EE6A', 'Thanh toán 382.000đ thành công.', '{}', 0, NULL, '2026-12-23 00:19:46'),
(105, 4, 'REVIEW_CREATED', 'Đánh giá mới (5★)', 'Quy trình khám rất logic và nhanh chóng!', '{}', 0, NULL, '2026-12-23 00:19:46'),
(107, 1, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-7B0D93F01F', 'Có lịch đặt khám ngày 2026-12-23 lúc 08:00.', '{}', 0, NULL, '2026-12-23 00:26:33'),
(108, 2, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-7B0D93F01F', 'Có lịch đặt khám ngày 2026-12-23 lúc 08:00.', '{}', 0, NULL, '2026-12-23 00:26:33'),
(109, 3, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-7B0D93F01F', 'Có lịch đặt khám ngày 2026-12-23 lúc 08:00.', '{}', 0, NULL, '2026-12-23 00:26:33'),
(110, 13, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-7B0D93F01F', 'Có lịch đặt khám ngày 2026-12-23 lúc 08:00.', '{}', 0, NULL, '2026-12-23 00:26:33'),
(112, 13, 'PATIENT_CHECKED_IN', 'Đã Check-in · Số thứ tự #1', 'Bạn đã được cấp số thứ tự #1. Vui lòng chờ gọi tên tại sảnh.', '{}', 0, NULL, '2026-12-23 00:26:33'),
(114, 1, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-1844E365C4', 'Có lịch đặt khám ngày 2026-12-23 lúc 08:30.', '{}', 0, NULL, '2026-12-23 00:26:57'),
(115, 2, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-1844E365C4', 'Có lịch đặt khám ngày 2026-12-23 lúc 08:30.', '{}', 0, NULL, '2026-12-23 00:26:57'),
(116, 3, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-1844E365C4', 'Có lịch đặt khám ngày 2026-12-23 lúc 08:30.', '{}', 0, NULL, '2026-12-23 00:26:57'),
(117, 4, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-1844E365C4', 'Có lịch đặt khám ngày 2026-12-23 lúc 08:30.', '{}', 0, NULL, '2026-12-23 00:26:57'),
(119, 4, 'PATIENT_CHECKED_IN', 'Đã Check-in · Số thứ tự #4', 'Bạn đã được cấp số thứ tự #4. Vui lòng chờ gọi tên tại sảnh.', '{}', 0, NULL, '2026-12-23 00:26:58'),
(121, 4, 'QUEUE_UPDATED', 'Mời vào phòng khám – Số #4', 'Đến lượt khám của bạn! Vui lòng di chuyển vào phòng khám ngay.', '{}', 0, NULL, '2026-12-23 00:26:58'),
(122, 7, 'LAB_ORDER_CREATED', 'Yêu cầu xét nghiệm mới #8', 'Bác sĩ vừa tạo chỉ định xét nghiệm mới cần tiếp nhận.', '{}', 0, NULL, '2026-12-23 00:26:58'),
(124, 4, 'LAB_RESULT_UPDATED', 'Đã có kết quả xét nghiệm #8', 'Kỹ thuật viên đã trả kết quả xét nghiệm. Bác sĩ và bệnh nhân có thể xem ngay.', '{}', 0, NULL, '2026-12-23 00:26:58'),
(126, 4, 'VISIT_COMPLETED', 'Lượt khám đã hoàn thành', 'Bác sĩ đã hoàn tất lượt khám. Bạn có thể xem chẩn đoán, đơn thuốc, thanh toán hóa đơn và gửi đánh giá.', '{}', 0, NULL, '2026-12-23 00:26:58'),
(127, 1, 'INVOICE_UPDATED', 'Có hóa đơn mới cần thu phí', 'Bác sĩ vừa hoàn thành lượt khám #7. Hóa đơn viện phí đã sẵn sàng tại quầy thu ngân.', '{}', 0, NULL, '2026-12-23 00:26:58'),
(128, 2, 'INVOICE_UPDATED', 'Có hóa đơn mới cần thu phí', 'Bác sĩ vừa hoàn thành lượt khám #7. Hóa đơn viện phí đã sẵn sàng tại quầy thu ngân.', '{}', 0, NULL, '2026-12-23 00:26:58'),
(129, 3, 'INVOICE_UPDATED', 'Có hóa đơn mới cần thu phí', 'Bác sĩ vừa hoàn thành lượt khám #7. Hóa đơn viện phí đã sẵn sàng tại quầy thu ngân.', '{}', 0, NULL, '2026-12-23 00:26:58'),
(132, 4, 'INVOICE_PAID', 'Đã thanh toán hóa đơn HD-5201A53039', 'Thanh toán 378.000đ thành công.', '{}', 0, NULL, '2026-12-23 00:26:58'),
(134, 4, 'INVOICE_REFUNDED', 'Đã hoàn tiền hóa đơn HD-5201A53039', 'Hóa đơn của bạn đã được hoàn tiền. Lý do: Hoàn tiền kiểm thử R2', '{}', 0, NULL, '2026-12-23 00:26:58'),
(136, 1, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-862C5D936D', 'Có lịch đặt khám ngày 2026-12-23 lúc 09:00.', '{}', 0, NULL, '2026-12-23 00:28:08'),
(137, 2, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-862C5D936D', 'Có lịch đặt khám ngày 2026-12-23 lúc 09:00.', '{}', 0, NULL, '2026-12-23 00:28:08'),
(138, 3, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-862C5D936D', 'Có lịch đặt khám ngày 2026-12-23 lúc 09:00.', '{}', 0, NULL, '2026-12-23 00:28:08'),
(139, 4, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-862C5D936D', 'Có lịch đặt khám ngày 2026-12-23 lúc 09:00.', '{}', 0, NULL, '2026-12-23 00:28:08'),
(141, 4, 'PATIENT_CHECKED_IN', 'Đã Check-in · Số thứ tự #5', 'Bạn đã được cấp số thứ tự #5. Vui lòng chờ gọi tên tại sảnh.', '{}', 0, NULL, '2026-12-23 00:28:08'),
(143, 4, 'QUEUE_UPDATED', 'Mời vào phòng khám – Số #5', 'Đến lượt khám của bạn! Vui lòng di chuyển vào phòng khám ngay.', '{}', 0, NULL, '2026-12-23 00:28:08'),
(144, 7, 'LAB_ORDER_CREATED', 'Yêu cầu xét nghiệm mới #9', 'Bác sĩ vừa tạo chỉ định xét nghiệm mới cần tiếp nhận.', '{}', 0, NULL, '2026-12-23 00:28:08'),
(146, 4, 'LAB_RESULT_UPDATED', 'Đã có kết quả xét nghiệm #9', 'Kỹ thuật viên đã trả kết quả xét nghiệm. Bác sĩ và bệnh nhân có thể xem ngay.', '{}', 0, NULL, '2026-12-23 00:28:08'),
(148, 4, 'VISIT_COMPLETED', 'Lượt khám đã hoàn thành', 'Bác sĩ đã hoàn tất lượt khám. Bạn có thể xem chẩn đoán, đơn thuốc, thanh toán hóa đơn và gửi đánh giá.', '{}', 0, NULL, '2026-12-23 00:28:08'),
(149, 1, 'INVOICE_UPDATED', 'Có hóa đơn mới cần thu phí', 'Bác sĩ vừa hoàn thành lượt khám #8. Hóa đơn viện phí đã sẵn sàng tại quầy thu ngân.', '{}', 0, NULL, '2026-12-23 00:28:08'),
(150, 2, 'INVOICE_UPDATED', 'Có hóa đơn mới cần thu phí', 'Bác sĩ vừa hoàn thành lượt khám #8. Hóa đơn viện phí đã sẵn sàng tại quầy thu ngân.', '{}', 0, NULL, '2026-12-23 00:28:08'),
(151, 3, 'INVOICE_UPDATED', 'Có hóa đơn mới cần thu phí', 'Bác sĩ vừa hoàn thành lượt khám #8. Hóa đơn viện phí đã sẵn sàng tại quầy thu ngân.', '{}', 0, NULL, '2026-12-23 00:28:08'),
(154, 4, 'INVOICE_PAID', 'Đã thanh toán hóa đơn HD-E61A896438', 'Thanh toán 378.000đ thành công.', '{}', 0, NULL, '2026-12-23 00:28:08'),
(156, 4, 'INVOICE_REFUNDED', 'Đã hoàn tiền hóa đơn HD-E61A896438', 'Hóa đơn của bạn đã được hoàn tiền. Lý do: Hoàn tiền kiểm thử R2', '{}', 0, NULL, '2026-12-23 00:28:08'),
(158, 1, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-B596886633', 'Có lịch đặt khám ngày 2026-12-23 lúc 09:30.', '{}', 0, NULL, '2026-12-23 00:31:37'),
(159, 2, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-B596886633', 'Có lịch đặt khám ngày 2026-12-23 lúc 09:30.', '{}', 0, NULL, '2026-12-23 00:31:37'),
(160, 3, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-B596886633', 'Có lịch đặt khám ngày 2026-12-23 lúc 09:30.', '{}', 0, NULL, '2026-12-23 00:31:37'),
(161, 4, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-B596886633', 'Có lịch đặt khám ngày 2026-12-23 lúc 09:30.', '{}', 0, NULL, '2026-12-23 00:31:37'),
(163, 4, 'PATIENT_CHECKED_IN', 'Đã Check-in · Số thứ tự #6', 'Bạn đã được cấp số thứ tự #6. Vui lòng chờ gọi tên tại sảnh.', '{}', 0, NULL, '2026-12-23 00:31:38'),
(165, 4, 'QUEUE_UPDATED', 'Mời vào phòng khám – Số #6', 'Đến lượt khám của bạn! Vui lòng di chuyển vào phòng khám ngay.', '{}', 0, NULL, '2026-12-23 00:31:38'),
(166, 7, 'LAB_ORDER_CREATED', 'Yêu cầu xét nghiệm mới #10', 'Bác sĩ vừa tạo chỉ định xét nghiệm mới cần tiếp nhận.', '{}', 0, NULL, '2026-12-23 00:31:38'),
(168, 4, 'LAB_RESULT_UPDATED', 'Đã có kết quả xét nghiệm #10', 'Kỹ thuật viên đã trả kết quả xét nghiệm. Bác sĩ và bệnh nhân có thể xem ngay.', '{}', 0, NULL, '2026-12-23 00:31:38'),
(170, 4, 'VISIT_COMPLETED', 'Lượt khám đã hoàn thành', 'Bác sĩ đã hoàn tất lượt khám. Bạn có thể xem chẩn đoán, đơn thuốc, thanh toán hóa đơn và gửi đánh giá.', '{}', 0, NULL, '2026-12-23 00:31:38'),
(171, 1, 'INVOICE_UPDATED', 'Có hóa đơn mới cần thu phí', 'Bác sĩ vừa hoàn thành lượt khám #9. Hóa đơn viện phí đã sẵn sàng tại quầy thu ngân.', '{}', 0, NULL, '2026-12-23 00:31:38'),
(172, 2, 'INVOICE_UPDATED', 'Có hóa đơn mới cần thu phí', 'Bác sĩ vừa hoàn thành lượt khám #9. Hóa đơn viện phí đã sẵn sàng tại quầy thu ngân.', '{}', 0, NULL, '2026-12-23 00:31:38'),
(173, 3, 'INVOICE_UPDATED', 'Có hóa đơn mới cần thu phí', 'Bác sĩ vừa hoàn thành lượt khám #9. Hóa đơn viện phí đã sẵn sàng tại quầy thu ngân.', '{}', 0, NULL, '2026-12-23 00:31:38'),
(176, 4, 'INVOICE_PAID', 'Đã thanh toán hóa đơn HD-9B26DBE2C0', 'Thanh toán 378.000đ thành công.', '{}', 0, NULL, '2026-12-23 00:31:38'),
(178, 4, 'INVOICE_REFUNDED', 'Đã hoàn tiền hóa đơn HD-9B26DBE2C0', 'Hóa đơn của bạn đã được hoàn tiền. Lý do: Hoàn tiền kiểm thử R2', '{}', 0, NULL, '2026-12-23 00:31:38'),
(179, 1, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-E64883F367', 'Có lịch đặt khám ngày 2026-12-27 lúc 09:00.', '{}', 0, NULL, '2026-12-23 01:45:20'),
(180, 2, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-E64883F367', 'Có lịch đặt khám ngày 2026-12-27 lúc 09:00.', '{}', 0, NULL, '2026-12-23 01:45:20'),
(181, 3, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-E64883F367', 'Có lịch đặt khám ngày 2026-12-27 lúc 09:00.', '{}', 0, NULL, '2026-12-23 01:45:20'),
(182, 4, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-E64883F367', 'Có lịch đặt khám ngày 2026-12-27 lúc 09:00.', '{}', 0, NULL, '2026-12-23 01:45:20'),
(183, 8, 'APPOINTMENT_UPDATED', 'Lịch khám đã được xác nhận', 'Lịch khám của bạn đã được lễ tân xác nhận. Vui lòng đến đúng giờ hẹn.', '{}', 0, NULL, '2026-12-23 01:45:20'),
(184, 4, 'APPOINTMENT_UPDATED', 'Lịch khám đã được xác nhận', 'Lịch khám của bạn đã được lễ tân xác nhận. Vui lòng đến đúng giờ hẹn.', '{}', 0, NULL, '2026-12-23 01:45:20'),
(185, 8, 'APPOINTMENT_UPDATED', 'Lịch khám đã được đổi giờ', 'Lịch khám đã chuyển sang 2026-12-27 lúc 10:00 (đã xác nhận).', '{}', 0, NULL, '2026-12-23 01:45:20'),
(186, 4, 'APPOINTMENT_UPDATED', 'Lịch khám đã được đổi giờ', 'Lịch khám đã chuyển sang 2026-12-27 lúc 10:00 (đã xác nhận).', '{}', 0, NULL, '2026-12-23 01:45:20'),
(187, 8, 'APPOINTMENT_CANCELLED', 'Lịch khám đã hủy', 'Lịch khám của bạn đã được chuyển sang trạng thái Đã hủy.', '{}', 0, NULL, '2026-12-23 01:45:29'),
(188, 4, 'APPOINTMENT_CANCELLED', 'Lịch khám đã hủy', 'Lịch khám của bạn đã được chuyển sang trạng thái Đã hủy.', '{}', 0, NULL, '2026-12-23 01:45:29'),
(189, 8, 'PATIENT_CHECKED_IN', 'Tiếp đón Walk-in · Số #7', 'Bạn đã được cấp số thứ tự #7. Vui lòng chờ gọi tên tại phòng khám.', '{}', 0, NULL, '2026-12-23 01:45:29'),
(190, 4, 'PATIENT_CHECKED_IN', 'Tiếp đón Walk-in · Số #7', 'Bạn đã được cấp số thứ tự #7. Vui lòng chờ gọi tên tại phòng khám.', '{}', 0, NULL, '2026-12-23 01:45:29'),
(191, 9, 'PATIENT_CHECKED_IN', 'Tiếp đón Walk-in · Số #8', 'Bạn đã được cấp số thứ tự #8. Vui lòng chờ gọi tên tại phòng khám.', '{}', 0, NULL, '2026-12-23 01:45:29'),
(192, 4, 'PATIENT_CHECKED_IN', 'Tiếp đón Walk-in · Số #8', 'Bạn đã được cấp số thứ tự #8. Vui lòng chờ gọi tên tại phòng khám.', '{}', 0, NULL, '2026-12-23 01:45:29'),
(193, 9, 'APPOINTMENT_CANCELLED', 'Đã hủy phiếu chờ', 'Phiếu thứ tự chờ khám của bạn đã được hủy theo yêu cầu tại quầy.', '{}', 0, NULL, '2026-12-23 01:45:29'),
(194, 4, 'APPOINTMENT_CANCELLED', 'Đã hủy phiếu chờ', 'Phiếu thứ tự chờ khám của bạn đã được hủy theo yêu cầu tại quầy.', '{}', 0, NULL, '2026-12-23 01:45:29'),
(195, 8, 'QUEUE_UPDATED', 'Mời vào phòng khám – Số #7', 'Đến lượt khám của bạn! Vui lòng di chuyển vào phòng khám ngay.', '{}', 0, NULL, '2026-12-23 01:45:29'),
(196, 4, 'QUEUE_UPDATED', 'Mời vào phòng khám – Số #7', 'Đến lượt khám của bạn! Vui lòng di chuyển vào phòng khám ngay.', '{}', 0, NULL, '2026-12-23 01:45:29'),
(197, 8, 'QUEUE_UPDATED', 'Đưa lại vào hàng đợi · Số #9', 'Bạn đã được cấp lại số #9 cuối hàng đợi. Vui lòng chú ý khi được gọi tên.', '{}', 0, NULL, '2026-12-23 01:45:29'),
(198, 4, 'QUEUE_UPDATED', 'Đưa lại vào hàng đợi · Số #9', 'Bạn đã được cấp lại số #9 cuối hàng đợi. Vui lòng chú ý khi được gọi tên.', '{}', 0, NULL, '2026-12-23 01:45:29'),
(199, 8, 'QUEUE_UPDATED', 'Mời vào phòng khám – Số #9', 'Đến lượt khám của bạn! Vui lòng di chuyển vào phòng khám ngay.', '{}', 0, NULL, '2026-12-23 01:45:29'),
(200, 4, 'QUEUE_UPDATED', 'Mời vào phòng khám – Số #9', 'Đến lượt khám của bạn! Vui lòng di chuyển vào phòng khám ngay.', '{}', 0, NULL, '2026-12-23 01:45:29'),
(201, 7, 'LAB_ORDER_CREATED', 'Yêu cầu xét nghiệm mới #11', 'Bác sĩ vừa tạo chỉ định xét nghiệm mới cần tiếp nhận.', '{}', 0, NULL, '2026-12-23 01:45:29'),
(202, 7, 'LAB_ORDER_CREATED', 'Yêu cầu xét nghiệm mới #12', 'Bác sĩ vừa tạo chỉ định xét nghiệm mới cần tiếp nhận.', '{}', 0, NULL, '2026-12-23 01:45:29'),
(203, 8, 'LAB_RESULT_UPDATED', 'Đã có kết quả xét nghiệm #11', 'Kỹ thuật viên đã trả kết quả xét nghiệm. Bác sĩ và bệnh nhân có thể xem ngay.', '{}', 0, NULL, '2026-12-23 01:45:29'),
(204, 4, 'LAB_RESULT_UPDATED', 'Đã có kết quả xét nghiệm #11', 'Kỹ thuật viên đã trả kết quả xét nghiệm. Bác sĩ và bệnh nhân có thể xem ngay.', '{}', 0, NULL, '2026-12-23 01:45:29'),
(205, 8, 'VISIT_COMPLETED', 'Lượt khám đã hoàn thành', 'Bác sĩ đã hoàn tất lượt khám. Bạn có thể xem chẩn đoán, đơn thuốc, thanh toán hóa đơn và gửi đánh giá.', '{}', 0, NULL, '2026-12-23 01:45:29'),
(206, 4, 'VISIT_COMPLETED', 'Lượt khám đã hoàn thành', 'Bác sĩ đã hoàn tất lượt khám. Bạn có thể xem chẩn đoán, đơn thuốc, thanh toán hóa đơn và gửi đánh giá.', '{}', 0, NULL, '2026-12-23 01:45:29'),
(207, 1, 'INVOICE_UPDATED', 'Có hóa đơn mới cần thu phí', 'Bác sĩ vừa hoàn thành lượt khám #10. Hóa đơn viện phí đã sẵn sàng tại quầy thu ngân.', '{}', 0, NULL, '2026-12-23 01:45:29'),
(208, 2, 'INVOICE_UPDATED', 'Có hóa đơn mới cần thu phí', 'Bác sĩ vừa hoàn thành lượt khám #10. Hóa đơn viện phí đã sẵn sàng tại quầy thu ngân.', '{}', 0, NULL, '2026-12-23 01:45:29'),
(209, 3, 'INVOICE_UPDATED', 'Có hóa đơn mới cần thu phí', 'Bác sĩ vừa hoàn thành lượt khám #10. Hóa đơn viện phí đã sẵn sàng tại quầy thu ngân.', '{}', 0, NULL, '2026-12-23 01:45:29'),
(210, 8, 'VISIT_COMPLETED', 'Đơn thuốc điện tử đã sẵn sàng', 'Bác sĩ đã kê đơn thuốc cho lượt khám của bạn. Bạn có thể xem và in trong mục Lượt khám.', '{}', 0, NULL, '2026-12-23 01:45:29'),
(211, 8, 'INVOICE_PAID', 'Đã thanh toán hóa đơn HD-3225369C2B', 'Thanh toán 382.000đ thành công.', '{}', 0, NULL, '2026-12-23 01:45:29'),
(212, 4, 'INVOICE_PAID', 'Đã thanh toán hóa đơn HD-3225369C2B', 'Thanh toán 382.000đ thành công.', '{}', 0, NULL, '2026-12-23 01:45:29'),
(213, 4, 'REVIEW_CREATED', 'Đánh giá mới (5★)', 'Quy trình khám rất logic và nhanh chóng!', '{}', 0, NULL, '2026-12-23 01:45:29'),
(214, 1, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-F3740A3C74', 'Có lịch đặt khám ngày 2026-12-23 lúc 08:00.', '{}', 0, NULL, '2026-12-23 03:07:30'),
(215, 2, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-F3740A3C74', 'Có lịch đặt khám ngày 2026-12-23 lúc 08:00.', '{}', 0, NULL, '2026-12-23 03:07:30'),
(216, 3, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-F3740A3C74', 'Có lịch đặt khám ngày 2026-12-23 lúc 08:00.', '{}', 0, NULL, '2026-12-23 03:07:30'),
(217, 6, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-F3740A3C74', 'Có lịch đặt khám ngày 2026-12-23 lúc 08:00.', '{}', 0, NULL, '2026-12-23 03:07:30'),
(218, 1, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-7DF4831842', 'Có lịch đặt khám ngày 2026-12-23 lúc 08:30.', '{}', 0, NULL, '2026-12-23 03:37:43'),
(219, 2, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-7DF4831842', 'Có lịch đặt khám ngày 2026-12-23 lúc 08:30.', '{}', 0, NULL, '2026-12-23 03:37:43'),
(220, 3, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-7DF4831842', 'Có lịch đặt khám ngày 2026-12-23 lúc 08:30.', '{}', 0, NULL, '2026-12-23 03:37:43'),
(221, 4, 'APPOINTMENT_CREATED', 'Lịch khám mới LH-7DF4831842', 'Có lịch đặt khám ngày 2026-12-23 lúc 08:30.', '{}', 0, NULL, '2026-12-23 03:37:43'),
(222, 8, 'PATIENT_CHECKED_IN', 'Đã Check-in · Số thứ tự #10', 'Bạn đã được cấp số thứ tự #10. Vui lòng chờ gọi tên tại sảnh.', '{}', 0, NULL, '2026-12-23 03:37:43'),
(223, 4, 'PATIENT_CHECKED_IN', 'Đã Check-in · Số thứ tự #10', 'Bạn đã được cấp số thứ tự #10. Vui lòng chờ gọi tên tại sảnh.', '{}', 0, NULL, '2026-12-23 03:37:43'),
(224, 8, 'QUEUE_UPDATED', 'Mời vào phòng khám – Số #10', 'Đến lượt khám của bạn! Vui lòng di chuyển vào phòng khám ngay.', '{}', 0, NULL, '2026-12-23 03:37:43'),
(225, 4, 'QUEUE_UPDATED', 'Mời vào phòng khám – Số #10', 'Đến lượt khám của bạn! Vui lòng di chuyển vào phòng khám ngay.', '{}', 0, NULL, '2026-12-23 03:37:43'),
(226, 8, 'VISIT_COMPLETED', 'Lượt khám đã hoàn thành', 'Bác sĩ đã hoàn tất lượt khám. Bạn có thể xem chẩn đoán, đơn thuốc, thanh toán hóa đơn và gửi đánh giá.', '{}', 0, NULL, '2026-12-23 03:37:43'),
(227, 4, 'VISIT_COMPLETED', 'Lượt khám đã hoàn thành', 'Bác sĩ đã hoàn tất lượt khám. Bạn có thể xem chẩn đoán, đơn thuốc, thanh toán hóa đơn và gửi đánh giá.', '{}', 0, NULL, '2026-12-23 03:37:43'),
(228, 1, 'INVOICE_UPDATED', 'Có hóa đơn mới cần thu phí', 'Bác sĩ vừa hoàn thành lượt khám #11. Hóa đơn viện phí đã sẵn sàng tại quầy thu ngân.', '{}', 0, NULL, '2026-12-23 03:37:43'),
(229, 2, 'INVOICE_UPDATED', 'Có hóa đơn mới cần thu phí', 'Bác sĩ vừa hoàn thành lượt khám #11. Hóa đơn viện phí đã sẵn sàng tại quầy thu ngân.', '{}', 0, NULL, '2026-12-23 03:37:43'),
(230, 3, 'INVOICE_UPDATED', 'Có hóa đơn mới cần thu phí', 'Bác sĩ vừa hoàn thành lượt khám #11. Hóa đơn viện phí đã sẵn sàng tại quầy thu ngân.', '{}', 0, NULL, '2026-12-23 03:37:43');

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
(5, 2, 1, 'Test stock update delta', '2026-12-21 21:32:04', '2026-12-21 21:37:30'),
(7, 6, 1, 'Uống sau ăn', '2026-12-23 00:19:46', '2026-12-23 00:19:46'),
(11, 10, 1, 'Uống sau ăn', '2026-12-23 01:45:29', '2026-12-23 01:45:29');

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
(14, 5, 1, 'Paracetamol 500mg', 'Viên', '1 viên x 2 lần/ngày', 10, 2000),
(16, 7, 1, 'Paracetamol 500mg', 'Viên', '1 viên x 3 lần/ngày', 6, 2000),
(20, 11, 1, 'Paracetamol 500mg', 'Viên', '1 viên x 3 lần/ngày', 6, 2000);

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
(1, '2026-12-22', 1, '2026-12-22 23:41:47', '2026-12-22 23:41:47'),
(1, '2026-12-23', 10, '2026-12-23 00:19:46', '2026-12-23 03:37:43'),
(2, '2026-12-20', 1, '2026-12-20 08:20:00', '2026-12-20 08:20:00'),
(4, '2026-12-21', 3, '2026-12-21 20:21:35', '2026-12-21 20:30:32'),
(4, '2026-12-23', 1, '2026-12-23 00:26:33', '2026-12-23 00:26:33');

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
(9, 17, 1, '2026-12-23', 3, 'COMPLETED', 2, '2026-12-23 00:19:46', '2026-12-23 00:19:46'),
(10, 18, 1, '2026-12-23', 2, 'SKIPPED', 2, '2026-12-23 00:19:46', '2026-12-23 00:19:46'),
(15, 24, 1, '2026-12-23', 9, 'COMPLETED', 2, '2026-12-23 01:45:29', '2026-12-23 01:45:29'),
(16, 25, 1, '2026-12-23', 8, 'SKIPPED', 2, '2026-12-23 01:45:29', '2026-12-23 01:45:29');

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
(6, 9, 'COMPLETED', 'Họng sung huyết nhẹ, phổi trong, nhịp tim đều 78 l/p', 'Viêm họng cấp', 'J02.9', NULL, 'Uống nhiều nước ấm', '2026-12-23 00:19:46', '2026-12-23 00:19:46', '2026-12-23 00:19:46', '2026-12-23 00:19:46'),
(10, 15, 'COMPLETED', 'Họng sung huyết nhẹ, phổi trong, nhịp tim đều 78 l/p', 'Viêm họng cấp', 'J02.9', NULL, 'Uống nhiều nước ấm', '2026-12-23 01:45:29', '2026-12-23 01:45:29', '2026-12-23 01:45:29', '2026-12-23 01:45:29');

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
  ADD KEY `ix_appointments_date_status` (`appointment_date`,`status`),
  ADD KEY `idx_appointments_relative` (`relative_id`);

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
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=90;

--
-- AUTO_INCREMENT cho bảng `audit_logs`
--
ALTER TABLE `audit_logs`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=218;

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
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=11;

--
-- AUTO_INCREMENT cho bảng `lab_orders`
--
ALTER TABLE `lab_orders`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT cho bảng `lab_results`
--
ALTER TABLE `lab_results`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=9;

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
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=231;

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
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=12;

--
-- AUTO_INCREMENT cho bảng `prescriptions`
--
ALTER TABLE `prescriptions`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=13;

--
-- AUTO_INCREMENT cho bảng `prescription_items`
--
ALTER TABLE `prescription_items`
  MODIFY `id` bigint(20) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=22;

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
  ADD CONSTRAINT `fk_appointments_relative` FOREIGN KEY (`relative_id`) REFERENCES `patient_relatives` (`id`) ON DELETE SET NULL,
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
