export const roleLabels = {
  ADMIN: 'Quản trị viên', RECEPTIONIST: 'Lễ tân', DOCTOR: 'Bác sĩ',
  LAB_TECHNICIAN: 'Kỹ thuật viên xét nghiệm', PATIENT: 'Bệnh nhân'
};
export const statusLabels = {
  PENDING: 'Chờ xác nhận', CONFIRMED: 'Đã xác nhận', CHECKED_IN: 'Đã check-in',
  CANCELLED: 'Đã hủy', WAITING: 'Đang chờ', CALLED: 'Đã gọi', IN_PROGRESS: 'Đang khám',
  COMPLETED: 'Hoàn thành', NO_SHOW: 'Vắng mặt', SKIPPED: 'Vắng mặt', PROCESSING: 'Đang xử lý',
  ACTIVE: 'Hoạt động', LOCKED: 'Đã khóa', UNPAID: 'Chưa thanh toán', PAID: 'Đã thanh toán', REFUNDED: 'Đã hoàn tiền',
  RESOLVED: 'Đã cấp lại MK', REJECTED: 'Đã từ chối'
};
export const paymentLabels = {
  CASH: 'Tiền mặt', BANK_QR: 'Chuyển khoản VietQR', CARD: 'Thẻ POS', INSURANCE: 'BHYT / Bảo hiểm'
};
export const today = () => new Intl.DateTimeFormat('sv-SE', { timeZone: 'Asia/Ho_Chi_Minh' }).format(new Date());
const all = ['ADMIN', 'RECEPTIONIST', 'DOCTOR', 'PATIENT'];
const desk = ['ADMIN', 'RECEPTIONIST', 'PATIENT'];
const staffDesk = ['ADMIN', 'RECEPTIONIST'];
const genders = { FEMALE: 'Nữ', MALE: 'Nam', OTHER: 'Khác', UNSPECIFIED: 'Chưa xác định' };
const f = (name, label, type = 'text', extra = {}) => ({ name, label, type, ...extra });
const must = (name, label, type = 'text', extra = {}) => f(name, label, type, { required: true, ...extra });
const opts = object => Object.entries(object).map(([value, label]) => ({ value, label }));
const by = (name, label, source, required = false) => f(name, label, 'select', { source, required });
const statusOptions = keys => opts(Object.fromEntries(keys.map(key => [key, statusLabels[key]])));
const col = (key, label, type) => ({ key, label, type });
const q = f('q', 'Tìm kiếm', 'search');
const date = f('date', 'Ngày', 'date');
const doctor = by('doctorId', 'Bác sĩ', 'doctors');
const room = by('roomId', 'Phòng', 'rooms');
const status = (keys, label = 'Trạng thái') => f('status', label, 'select', { options: statusOptions(keys) });
const active = col('is_active', 'Trạng thái', 'active');
const longText = (name, label, max = 500) => f(name, label, 'textarea', { max, wide: true });
const contact = [f('phone', 'Điện thoại', 'tel', { max: 25 }), f('email', 'Email', 'email', { max: 254 }), longText('address', 'Địa chỉ', 255)];
const patientFields = [must('fullName', 'Họ và tên', 'text', { max: 120 }), must('dateOfBirth', 'Ngày sinh', 'date'),
  must('gender', 'Giới tính', 'select', { options: opts(genders) }), ...contact];
const doctorFields = [
  must('fullName', 'Họ và tên', 'text', { max: 120 }),
  by('specialtyId', 'Chuyên khoa', 'specialties', true),
  f('degree', 'Học hàm / Học vị', 'text', { max: 80 }),
  f('experienceYears', 'Số năm kinh nghiệm', 'number', { min: 0, max: 60 }),
  f('consultationFee', 'Giá khám (VNĐ)', 'number', { min: 0, max: 50000000 }),
  f('avatarColor', 'Màu đại diện (#hex)', 'text', { max: 16 }),
  f('avatarUrl', 'URL ảnh đại diện (https://... tùy chọn)', 'url', { max: 500, wide: true }),
  ...contact.slice(0, 2),
  longText('bio', 'Giới thiệu chuyên môn', 600)
];
const baseCatalog = [must('code', 'Mã', 'text', { max: 20 }), must('name', 'Tên', 'text', { max: 120 })];
const shiftFields = [by('doctorId', 'Bác sĩ', 'doctors', true), by('roomId', 'Phòng', 'rooms', true), must('date', 'Ngày', 'date'),
  must('startTime', 'Bắt đầu', 'time'), must('endTime', 'Kết thúc', 'time')];
const bulkShiftFields = [
  by('doctorId', 'Bác sĩ', 'doctors', true), by('roomId', 'Phòng', 'rooms', true),
  must('fromDate', 'Từ ngày', 'date'), must('toDate', 'Đến ngày', 'date'),
  must('startTime', 'Giờ bắt đầu', 'time'), must('endTime', 'Giờ kết thúc', 'time'),
  f('weekdays', 'Các thứ trong tuần (1=T2..7=CN, cách nhau bởi dấu phẩy)', 'text', { max: 40, wide: true })
];
const appointmentFields = [
  by('specialtyId', 'Chuyên khoa', 'specialties', true),
  { ...by('doctorId', 'Bác sĩ', 'doctors', true), doctorFilter: true },
  must('date', 'Ngày khám', 'date'),
  f('roomId', 'Phòng', 'hidden', { required: true }),
  f('startTime', 'Bắt đầu', 'hidden', { required: true }),
  f('endTime', 'Kết thúc', 'hidden', { required: true }),
  { ...longText('reason', 'Lý do khám'), required: true }
];
const relativeSelect = f('relativeId', 'Người được khám', 'select', { source: 'relatives', emptyLabel: 'Bản thân (mặc định)', wide: true });
const walkInFields = [
  by('patientId', 'Bệnh nhân', 'patients', true),
  by('specialtyId', 'Chuyên khoa', 'specialties', true),
  { ...by('doctorId', 'Bác sĩ', 'doctors', true), doctorFilter: true },
  f('roomId', 'Phòng khám (tùy chọn)', 'select', { source: 'rooms', emptyLabel: 'Tự động theo ca trực bác sĩ hôm nay' }),
  longText('reason', 'Triệu chứng / Lý do khám')
];
const labTestFields = [
  ...baseCatalog,
  must('price', 'Đơn giá (VNĐ)', 'number', { min: 0, max: 50000000 }),
  f('unit', 'Đơn vị đo', 'text', { max: 40 }),
  f('referenceRange', 'Khoảng tham chiếu bình thường', 'text', { max: 120, wide: true }),
  longText('description', 'Mô tả xét nghiệm')
];
const medicineFields = [
  must('code', 'Mã thuốc', 'text', { max: 20 }),
  must('name', 'Tên thuốc & hàm lượng', 'text', { max: 150 }),
  must('unit', 'Đơn vị (Viên/Gói/Lọ)', 'text', { max: 30 }),
  must('unitPrice', 'Đơn giá (VNĐ)', 'number', { min: 0, max: 50000000 }),
  must('stockQty', 'Tồn kho', 'number', { min: 0, max: 1000000 }),
  f('defaultDosage', 'Liều dùng mặc định', 'text', { max: 200, wide: true })
];
const relativeFields = [
  must('fullName', 'Họ và tên người thân', 'text', { max: 120 }),
  must('relationship', 'Quan hệ (Cha/Mẹ/Con/Vợ/Chồng…)', 'text', { max: 50 }),
  must('dateOfBirth', 'Ngày sinh', 'date'),
  must('gender', 'Giới tính', 'select', { options: opts(genders) }),
  f('phone', 'Số điện thoại', 'tel', { max: 25 }),
  longText('notes', 'Tiền sử bệnh / Dị ứng cần lưu ý', 255)
];

const edit = (label, action, fields, values = {}, fixed = {}) => ({ label, action, fields, values, fixed });
const confirm = (label, action, fixed, prompt, danger = false) => ({ label, action, fixed, prompt, danger });
const identified = row => ({ id: row.id });
const appointmentId = row => ({ id: row.id, version: row.version });
const fromPatient = row => ({ fullName: row.full_name, dateOfBirth: row.date_of_birth, gender: row.gender, phone: row.phone, email: row.email, address: row.address });
const fromDoctor = row => ({
  fullName: row.full_name, specialtyId: row.specialty_id, degree: row.degree,
  experienceYears: row.experience_years, consultationFee: row.consultation_fee,
  avatarColor: row.avatar_color, avatarUrl: row.avatar_url, phone: row.phone, email: row.email, bio: row.bio
});
const fromSlot = row => ({ doctorId: row.doctor_id, roomId: row.room_id, date: row.appointment_date || row.work_date, startTime: row.start_time?.slice(0, 5), endTime: row.end_time?.slice(0, 5) });
const admin = ctx => ctx.user.role === 'ADMIN';
const adminOnly = actions => (row, ctx) => admin(ctx) ? actions(row, ctx) : [];
const adminTop = action => ctx => admin(ctx) ? [action] : [];
const detail = (label, items) => ({ label, detail: items });
const slot = [col('start_time', 'Bắt đầu', 'time'), col('end_time', 'Kết thúc', 'time')];
const state = col('status', 'Trạng thái', 'status');
const appointmentStatus = status(['PENDING', 'CONFIRMED', 'CHECKED_IN', 'IN_PROGRESS', 'COMPLETED', 'CANCELLED', 'NO_SHOW']);
const labStatus = status(['PENDING', 'PROCESSING', 'COMPLETED', 'CANCELLED']);
const invoiceStatus = status(['UNPAID', 'PAID', 'REFUNDED']);

export const screens = {
  dashboard: {
    title: 'Tổng quan', icon: 'dashboard', group: 'work', roles: ['ADMIN'],
    description: 'Chỉ số vận hành, doanh thu, lịch hẹn và hiệu suất chuyên khoa.',
    action: 'STATISTICS',
    filters: [must('from', 'Từ ngày', 'date'), must('to', 'Đến ngày', 'date')],
    initial: () => ({ from: today().slice(0, 8) + '01', to: today() }),
    top: () => [{ label: 'Xuất báo cáo CSV', exportCsv: true }],
    columns: [
      col('activity_date', 'Ngày', 'date'), col('appointment_count', 'Tổng lịch'),
      col('pending_count', 'Chờ XN'), col('confirmed_count', 'Đã XN'),
      col('cancelled_count', 'Đã hủy'), col('completed_appointment_count', 'Hoàn thành'),
      col('lab_order_count', 'Xét nghiệm'), col('paid_revenue', 'Doanh thu', 'money')
    ]
  },
  appointments: {
    title: 'Lịch khám', icon: 'calendar', group: 'work', roles: all,
    description: 'Đặt lịch theo khung giờ trống 30 phút, cấp phiếu QR check-in và theo dõi trạng thái.',
    action: 'APPOINTMENT_LIST',
    filters: ctx => [q, date, ...(ctx.user.role === 'DOCTOR' ? [] : [doctor]), appointmentStatus],
    columns: [
      col('code', 'Mã lịch'), col('appointment_date', 'Ngày', 'date'), ...slot,
      col('patient_name', 'Bệnh nhân'), col('doctor_name', 'Bác sĩ'), col('room_name', 'Phòng'), state
    ],
    top: ctx => {
      const list = [];
      if (desk.includes(ctx.user.role)) {
        const extra = staffDesk.includes(ctx.user.role)
          ? [by('patientId', 'Bệnh nhân', 'patients', true)]
          : [relativeSelect];
        list.push(edit('Đặt lịch mới', 'APPOINTMENT_CREATE',
          [...extra, ...appointmentFields],
          { date: ctx.filters.date || today() }));
      }
      if (staffDesk.includes(ctx.user.role)) {
        list.push(edit('Tiếp đón Walk-in', 'WALKIN_CREATE', walkInFields, {}));
      }
      return list;
    },
    actions: (row, ctx) => {
      const result = [];
      const activeAppt = !['CANCELLED', 'NO_SHOW'].includes(row.status);
      if (activeAppt) result.push({ label: 'Phiếu QR', qrAppointment: row });
      const who = ctx.user.role;
      if (activeAppt && ['PATIENT', 'DOCTOR'].includes(who)) result.push({ label: 'Phiếu trước khám', intakeId: row.id });
      const now = new Intl.DateTimeFormat('sv-SE', { timeZone: 'Asia/Ho_Chi_Minh', dateStyle: 'short', timeStyle: 'medium', hourCycle: 'h23' }).format(new Date()).replace(' ', 'T');
      const isFuture = row.appointment_date + 'T' + row.start_time > now;
      if (desk.includes(who) && ['PENDING', 'CONFIRMED'].includes(row.status) && isFuture) {
        const reschedFields = who === 'PATIENT' ? [relativeSelect, ...appointmentFields] : appointmentFields;
        result.push(
          edit('Đổi lịch', 'APPOINTMENT_RESCHEDULE', reschedFields,
            { ...fromSlot(row), reason: row.reason, specialtyId: row.specialty_id, relativeId: row.relative_id || '' },
            appointmentId(row)),
          confirm('Hủy lịch', 'APPOINTMENT_CANCEL', appointmentId(row), 'Hủy lịch khám này?', true)
        );
      } else if (desk.includes(who) && row.status === 'CHECKED_IN') {
        result.push(confirm('Hủy lịch', 'APPOINTMENT_CANCEL', appointmentId(row), 'Hủy lịch khám và hủy số thứ tự chờ hiện tại?', true));
      } else if (staffDesk.includes(who) && ['PENDING', 'CONFIRMED'].includes(row.status)) {
        result.push(confirm('Hủy lịch', 'APPOINTMENT_CANCEL', appointmentId(row), 'Hủy lịch khám này?', true));
      }
      if (staffDesk.includes(who) && row.status === 'PENDING' && row.appointment_date >= today()) {
        result.push(confirm('Xác nhận', 'APPOINTMENT_CONFIRM', appointmentId(row), 'Xác nhận lịch khám này?'));
      }
      if (staffDesk.includes(who) && ['PENDING', 'CONFIRMED'].includes(row.status) && row.appointment_date === today()) {
        result.push(confirm('Check-in', 'QUEUE_CHECK_IN', { appointmentId: row.id }, 'Check-in và cấp số thứ tự cho bệnh nhân?'));
      }
      if (staffDesk.includes(who) && row.status === 'COMPLETED' && !row.invoice_id) {
        result.push(confirm('Tạo hóa đơn', 'INVOICE_GENERATE', { appointmentId: row.id }, 'Tính viện phí và tạo hóa đơn cho lịch khám này?'));
      }
      if (row.invoice_id && desk.includes(who)) {
        result.push({ label: row.invoice_status === 'PAID' ? 'Xem hóa đơn' : 'Thanh toán', invoiceId: row.invoice_id });
      }
      if (who === 'PATIENT' && row.status === 'COMPLETED' && !row.review_id) {
        result.push({ label: 'Đánh giá', reviewAppointment: row });
      }
      return result;
    }
  },
  queue: {
    title: 'Hàng đợi', icon: 'queue', group: 'work', roles: ['ADMIN', 'RECEPTIONIST', 'DOCTOR'],
    description: 'Theo dõi số thứ tự theo phòng khám và điều phối gọi bệnh nhân.',
    action: 'QUEUE_LIST',
    filters: ctx => [date, room, ...(ctx.user.role === 'DOCTOR' ? [] : [doctor])],
    initial: () => ({ date: today() }),
    columns: [col('ticket_number', 'STT'), col('patient_name', 'Bệnh nhân'), col('doctor_name', 'Bác sĩ'), col('room_name', 'Phòng'), state],
    top: ctx => {
      const list = [{ label: 'Mở Bảng chờ TV', openTv: true }];
      if (ctx.user.role === 'DOCTOR') {
        list.unshift(confirm('Gọi bệnh nhân tiếp', 'QUEUE_CALL', {}, 'Gọi bệnh nhân đang chờ tiếp theo vào phòng khám của bạn?'));
      }
      return list;
    },
    actions: (row, ctx) => {
      const out = [];
      const who = ctx.user.role;
      if (who === 'DOCTOR' && row.status === 'CALLED') {
        out.push(
          confirm('Bắt đầu khám', 'VISIT_START', { ticketId: row.id }, 'Bắt đầu lượt khám cho bệnh nhân này?'),
          confirm('Đưa lại hàng đợi', 'QUEUE_REQUEUE', { ticketId: row.id }, 'Chuyển bệnh nhân xuống cuối hàng đợi để gọi lại sau?'),
          confirm('Vắng mặt', 'QUEUE_SKIP', { ticketId: row.id }, 'Đánh dấu bệnh nhân vắng mặt?', true)
        );
      }
      if (staffDesk.includes(who) && ['WAITING', 'CALLED'].includes(row.status)) {
        out.push(confirm('Hủy chờ', 'QUEUE_CANCEL', { ticketId: row.id }, 'Hủy số thứ tự và hủy lịch khám do bệnh nhân rời đi?', true));
      }
      if (['DOCTOR', 'RECEPTIONIST', 'ADMIN'].includes(who) && row.status === 'SKIPPED') {
        out.push(confirm('Gọi lại', 'QUEUE_REQUEUE', { ticketId: row.id }, 'Cấp lại số cuối hàng đợi cho bệnh nhân quay lại?'));
      }
      return out;
    }
  },
  visits: {
    title: 'Lượt khám & Bệnh án', icon: 'stethoscope', group: 'work', roles: ['ADMIN', 'DOCTOR', 'PATIENT'],
    description: 'Nội dung khám, chẩn đoán ICD-10, đơn thuốc điện tử và lịch sử khám bệnh.',
    action: 'VISIT_LIST',
    filters: ctx => [date, ...(ctx.user.role === 'ADMIN' ? [doctor] : [])],
    columns: [
      col('appointment_code', 'Mã lịch'), col('patient_name', 'Bệnh nhân'),
      col('doctor_name', 'Bác sĩ'), col('diagnosis', 'Chẩn đoán'),
      col('started_at', 'Bắt đầu', 'datetime'), state
    ],
    actions: (row, ctx) => {
      const actions = [
        detail('Hồ sơ lượt khám', [
          ['Chuyên khoa', row.specialty_name], ['Bác sĩ', row.doctor_name],
          ['Nội dung khám', row.examination_content], ['Chẩn đoán', row.diagnosis],
          ['Mã ICD-10', row.icd_code], ['Ngày tái khám', row.follow_up_date], ['Ghi chú', row.notes]
        ])
      ];
      if (row.prescription_id || (ctx.user.role === 'DOCTOR' && !['PAID', 'REFUNDED'].includes(row.invoice_status))) {
        const canEdit = ctx.user.role === 'DOCTOR' && !['PAID', 'REFUNDED'].includes(row.invoice_status);
        actions.push({
          label: canEdit ? (row.prescription_id ? 'Sửa / In đơn thuốc' : 'Kê đơn thuốc') : 'Xem / In đơn thuốc',
          prescriptionVisit: row
        });
      }
      if (ctx.user.role === 'DOCTOR' || ctx.user.role === 'ADMIN') {
        actions.push({ label: 'Bệnh sử BN', historyPatientId: row.patient_id });
        actions.push({ label: 'Phiếu trước khám', intakeId: row.appointment_id });
      }
      if (ctx.user.role === 'DOCTOR' && row.status === 'IN_PROGRESS') {
        actions.push(
          edit('Ghi khám & Chẩn đoán', 'VISIT_SAVE', [
            longText('content', 'Nội dung khám lâm sàng', 2000),
            f('diagnosis', 'Chẩn đoán bệnh', 'text', { max: 500, wide: true }),
            f('icdCode', 'Mã ICD-10 (VD: J06.9)', 'text', { max: 20 }),
            f('followUpDate', 'Ngày hẹn tái khám', 'date', { min: today() }),
            longText('notes', 'Dặn dò & Ghi chú', 2000)
          ], {
            content: row.examination_content, diagnosis: row.diagnosis,
            icdCode: row.icd_code, followUpDate: row.follow_up_date, notes: row.notes
          }, { ticketId: row.queue_ticket_id }),
          edit('Chỉ định XN', 'LAB_CREATE', [by('labTestId', 'Loại xét nghiệm', 'labTests', true), longText('instructions', 'Hướng dẫn / Ghi chú')], {}, { visitId: row.id }),
          confirm('Hoàn thành khám', 'VISIT_COMPLETE', { ticketId: row.queue_ticket_id }, 'Hoàn thành lượt khám và tự động lập hóa đơn viện phí?')
        );
      }
      return actions;
    }
  },
  lab: {
    title: 'Xét nghiệm', icon: 'flask', group: 'work', roles: ['ADMIN', 'DOCTOR', 'LAB_TECHNICIAN', 'PATIENT'],
    description: 'Quản lý chỉ định cận lâm sàng, tiếp nhận mẫu và trả kết quả xét nghiệm.',
    action: 'LAB_LIST',
    filters: () => [date, { ...labStatus, options: labStatus.options.map(o => o.value === 'PENDING' ? { ...o, label: 'Chờ tiếp nhận' } : o) }],
    columns: [
      col('patient_name', 'Bệnh nhân'), col('lab_test_name', 'Xét nghiệm'),
      col('created_at', 'Yêu cầu lúc', 'datetime'), { ...state, type: 'lab-status' },
      col('reported_at', 'Trả kết quả', 'datetime')
    ],
    actions: (row, ctx) => {
      const result = [
        detail('Chi tiết XN', [
          ['Bác sĩ chỉ định', row.doctor_name], ['Đơn giá', row.price ? Number(row.price).toLocaleString('vi-VN') + 'đ' : '—'],
          ['Đơn vị', row.unit], ['Khoảng tham chiếu', row.reference_range],
          ['Ghi chú chỉ định', row.instructions], ['Kết quả', row.result_text], ['Lý do hủy', row.cancellation_reason]
        ])
      ];
      if (row.status === 'COMPLETED') {
        result.push({ label: 'In kết quả', printLab: row });
      }
      const isLab = ctx.user.role === 'LAB_TECHNICIAN', isDoc = ctx.user.role === 'DOCTOR';
      const own = row.assigned_to === ctx.user.userId;
      if (row.status === 'PENDING' && isLab) {
        result.push(confirm('Tiếp nhận', 'LAB_ACCEPT', identified(row), 'Tiếp nhận yêu cầu xét nghiệm này?'));
      }
      if (row.status === 'PROCESSING' && isLab && own) {
        result.push(edit('Nhập kết quả', 'LAB_COMPLETE', [
          { ...longText('result', `Kết quả xét nghiệm (Tham chiếu: ${row.reference_range || 'Theo tiêu chuẩn'})`, 2000), required: true }
        ], {}, identified(row)));
      }
      if ((isDoc && row.status === 'PENDING') || (isLab && own && row.status === 'PROCESSING')
          || (admin(ctx) && ['PENDING', 'PROCESSING'].includes(row.status))) {
        result.push(edit('Hủy yêu cầu', 'LAB_CANCEL', [{ ...longText('reason', 'Lý do hủy'), required: true }], {}, identified(row)));
      }
      return result;
    }
  },
  invoices: {
    title: 'Hóa đơn & Thu phí', icon: 'receipt', group: 'work', roles: ['ADMIN', 'RECEPTIONIST', 'PATIENT'],
    description: 'Quản lý viện phí, thanh toán tiền mặt / VietQR và in biên lai điện tử.',
    action: 'INVOICE_LIST',
    filters: () => [q, date, invoiceStatus],
    columns: [
      col('code', 'Mã HĐ'), col('appointment_code', 'Mã lịch'), col('patient_name', 'Bệnh nhân'),
      col('consultation_fee', 'Phí khám', 'money'), col('lab_fee', 'Xét nghiệm', 'money'),
      col('medicine_fee', 'Thuốc', 'money'), col('total_amount', 'Tổng cộng', 'money'), state
    ],
    actions: (row, ctx) => {
      const list = [{ label: row.status === 'UNPAID' ? 'Thanh toán / VietQR' : 'Xem & In HĐ', invoiceId: row.id }];
      if (admin(ctx) && row.status === 'PAID') {
        list.push(edit('Hoàn tiền', 'INVOICE_REFUND', [{ ...longText('notes', 'Lý do hoàn tiền'), required: true }], {}, identified(row)));
      }
      return list;
    }
  },
  gemini: {
    title: 'Trợ lý AI', icon: 'sparkles', group: 'work', roles: ['PATIENT', 'DOCTOR', 'ADMIN'],
    description: 'Hỏi đáp trực tiếp với Trợ lý AI phòng khám về bác sĩ, chuyên khoa, giá khám, xét nghiệm và gợi ý chuyên khoa.'
  },
  patients: {
    title: 'Bệnh nhân', icon: 'users', group: 'manage', roles: desk,
    label: ctx => ctx.user.role === 'PATIENT' ? 'Hồ sơ của tôi' : 'Bệnh nhân',
    description: 'Quản lý hồ sơ bệnh nhân, thông tin liên hệ và lịch sử khám.',
    action: 'PATIENT_LIST',
    filters: ctx => staffDesk.includes(ctx.user.role) ? [q] : [],
    columns: [col('code', 'Mã BN'), col('full_name', 'Họ và tên'), col('date_of_birth', 'Ngày sinh', 'date'), col('phone', 'Điện thoại'), col('email', 'Email'), active],
    top: ctx => staffDesk.includes(ctx.user.role) ? [edit('Thêm bệnh nhân', 'PATIENT_SAVE', patientFields, { gender: 'UNSPECIFIED' })] : [],
    actions: (row, ctx) => ctx.user.role === 'PATIENT'
      ? [edit('Sửa liên hệ', 'PATIENT_SAVE', contact, fromPatient(row))]
      : [
          detail('Chi tiết', [['Địa chỉ', row.address], ['Giới tính', genders[row.gender]], ['Tạo ngày', row.created_at]]),
          edit('Sửa', 'PATIENT_SAVE', patientFields, fromPatient(row), identified(row)),
          { label: 'Lịch sử', navigate: 'appointments', query: { patientId: row.id } },
          ...(row.is_active
            ? [confirm('Ngừng hoạt động', 'PATIENT_SAVE', { id: row.id, operation: 'DISABLE' }, 'Ngừng hoạt động hồ sơ này?', true)]
            : [confirm('Kích hoạt lại', 'PATIENT_SAVE', { id: row.id, operation: 'ENABLE' }, 'Kích hoạt lại hồ sơ bệnh nhân này?')])
        ]
  },
  relatives: {
    title: 'Hồ sơ người thân', icon: 'heart', group: 'manage', roles: ['PATIENT', 'RECEPTIONIST', 'ADMIN'],
    description: 'Lưu thông tin thành viên gia đình để hỗ trợ đặt lịch và theo dõi sức khỏe.',
    action: 'RELATIVE_LIST',
    columns: [col('full_name', 'Họ và tên'), col('relationship', 'Quan hệ'), col('date_of_birth', 'Ngày sinh', 'date'), col('phone', 'Điện thoại'), col('notes', 'Lưu ý sức khỏe')],
    top: ctx => ctx.user.role === 'PATIENT' ? [edit('Thêm người thân', 'RELATIVE_SAVE', relativeFields, { gender: 'UNSPECIFIED' })] : [],
    actions: (row, ctx) => [
      edit('Sửa', 'RELATIVE_SAVE', relativeFields, {
        fullName: row.full_name, relationship: row.relationship, dateOfBirth: row.date_of_birth,
        gender: row.gender, phone: row.phone, notes: row.notes
      }, { id: row.id, ...(ctx.user.role === 'PATIENT' ? {} : { patientId: row.patient_id }) }),
      confirm('Xóa', 'RELATIVE_DELETE', identified(row), 'Xóa hồ sơ người thân này?', true)
    ]
  },
  doctors: {
    title: 'Bác sĩ', icon: 'doctor', group: 'manage', roles: ['ADMIN', 'RECEPTIONIST', 'PATIENT'],
    description: 'Danh sách bác sĩ chuyên khoa, học vị, chi phí khám và đánh giá.',
    action: 'DOCTOR_LIST',
    filters: [q],
    columns: [
      col('code', 'Mã BS'), col('full_name', 'Họ và tên'), col('degree', 'Học vị'),
      col('specialty_name', 'Chuyên khoa'), col('consultation_fee', 'Phí khám', 'money'),
      col('avg_rating', 'Đánh giá', 'rating'), active
    ],
    top: adminTop(edit('Thêm bác sĩ', 'DOCTOR_SAVE', doctorFields, { degree: 'Bác sĩ chuyên khoa', experienceYears: 5, consultationFee: 250000, avatarColor: '#284d36' })),
    actions: (row, ctx) => [
      detail('Hồ sơ BS', [['Học vị', row.degree], ['Kinh nghiệm', (row.experience_years || 0) + ' năm'], ['Giá khám', Number(row.consultation_fee || 0).toLocaleString('vi-VN') + 'đ'], ['Giới thiệu', row.bio]]),
      { label: 'Lịch làm', navigate: 'schedules', query: { doctorId: row.id } },
      ...(admin(ctx) ? [
        edit('Sửa', 'DOCTOR_SAVE', doctorFields, fromDoctor(row), identified(row)),
        { label: 'Lịch khám', navigate: 'appointments', query: { doctorId: row.id } },
        ...(row.is_active
          ? [confirm('Ngừng hoạt động', 'CATALOG_DISABLE', { id: row.id, kind: 'doctor' }, 'Ngừng hoạt động bác sĩ này?', true)]
          : [confirm('Kích hoạt lại', 'CATALOG_ENABLE', { id: row.id, kind: 'doctor' }, 'Kích hoạt lại bác sĩ này?')])
      ] : [])
    ]
  },
  schedules: {
    title: 'Lịch làm việc', icon: 'clock', group: 'manage', roles: all,
    description: 'Phân công ca làm theo bác sĩ, phòng và tạo ca hàng loạt theo tuần.',
    action: 'SCHEDULE_LIST',
    filters: ctx => [date, ...(ctx.user.role === 'DOCTOR' ? [] : [doctor])],
    initial: () => ({}),
    columns: [col('doctor_name', 'Bác sĩ'), col('work_date', 'Ngày', 'date'), ...slot, col('room_name', 'Phòng'), active],
    top: ctx => admin(ctx) ? [
      edit('Thêm ca làm', 'SCHEDULE_SAVE', shiftFields, { date: ctx.filters.date || today(), startTime: '08:00', endTime: '12:00' }),
      edit('Tạo ca theo tuần', 'SCHEDULE_BULK_CREATE', bulkShiftFields, { fromDate: today(), toDate: today(), startTime: '08:00', endTime: '12:00', weekdays: '1,2,3,4,5,6' })
    ] : [],
    actions: adminOnly(row => [
      edit('Sửa', 'SCHEDULE_SAVE', shiftFields, fromSlot(row), identified(row)),
      ...(row.is_active
        ? [confirm('Ngừng ca', 'SCHEDULE_DISABLE', identified(row), 'Ngừng sử dụng ca làm này?', true)]
        : [confirm('Kích hoạt lại', 'SCHEDULE_ENABLE', identified(row), 'Kích hoạt lại ca làm này?')])
    ])
  },
  specialties: catalog('Chuyên khoa', 'tag', 'SPECIALTY', 'specialty', ['ADMIN', 'RECEPTIONIST', 'PATIENT']),
  rooms: catalog('Phòng khám', 'door', 'ROOM', 'room', ['ADMIN']),
  lab_tests: {
    title: 'Danh mục Xét nghiệm', icon: 'flask', group: 'manage', roles: ['ADMIN'],
    description: 'Quản lý danh mục dịch vụ xét nghiệm, đơn giá và khoảng tham chiếu.',
    action: 'LAB_TEST_LIST',
    filters: [q],
    columns: [col('code', 'Mã XN'), col('name', 'Tên xét nghiệm'), col('price', 'Đơn giá', 'money'), col('unit', 'Đơn vị'), col('reference_range', 'Tham chiếu'), active],
    top: adminTop(edit('Thêm loại XN', 'LAB_TEST_SAVE', labTestFields, { price: 150000 })),
    actions: adminOnly(row => [
      edit('Sửa', 'LAB_TEST_SAVE', labTestFields, { code: row.code, name: row.name, price: row.price, unit: row.unit, referenceRange: row.reference_range, description: row.description }, identified(row)),
      ...(row.is_active
        ? [confirm('Ngừng hoạt động', 'CATALOG_DISABLE', { id: row.id, kind: 'lab_test' }, 'Ngừng sử dụng loại xét nghiệm này?', true)]
        : [confirm('Kích hoạt lại', 'CATALOG_ENABLE', { id: row.id, kind: 'lab_test' }, 'Kích hoạt lại loại xét nghiệm này?')])
    ])
  },
  medicines: {
    title: 'Kho thuốc', icon: 'pill', group: 'manage', roles: ['ADMIN', 'DOCTOR'],
    description: 'Danh mục thuốc, đơn giá, tồn kho và liều dùng mặc định khi kê đơn.',
    action: 'MEDICINE_LIST',
    filters: [q],
    columns: [col('code', 'Mã thuốc'), col('name', 'Tên thuốc'), col('unit', 'ĐVT'), col('unit_price', 'Đơn giá', 'money'), col('stock_qty', 'Tồn kho'), col('default_dosage', 'Liều mẫu'), active],
    top: adminTop(edit('Thêm thuốc', 'MEDICINE_SAVE', medicineFields, { unit: 'Viên', unitPrice: 3000, stockQty: 100 })),
    actions: adminOnly(row => [
      edit('Sửa', 'MEDICINE_SAVE', medicineFields, { code: row.code, name: row.name, unit: row.unit, unitPrice: row.unit_price, stockQty: row.stock_qty, defaultDosage: row.default_dosage }, identified(row)),
      ...(row.is_active
        ? [confirm('Ngừng hoạt động', 'CATALOG_DISABLE', { id: row.id, kind: 'medicine' }, 'Ngừng sử dụng thuốc này?', true)]
        : [confirm('Kích hoạt lại', 'CATALOG_ENABLE', { id: row.id, kind: 'medicine' }, 'Kích hoạt lại thuốc này?')])
    ])
  },
  reviews: {
    title: 'Đánh giá Bác sĩ', icon: 'star', group: 'manage', roles: ['ADMIN', 'DOCTOR', 'PATIENT'],
    description: 'Phản hồi và xếp hạng sao từ bệnh nhân sau mỗi lượt khám.',
    action: 'REVIEW_LIST',
    filters: ctx => ctx.user.role === 'ADMIN' ? [doctor] : [],
    columns: [col('appointment_code', 'Mã lịch'), col('doctor_name', 'Bác sĩ'), col('patient_name', 'Bệnh nhân'), col('rating', 'Xếp hạng', 'rating'), col('comment', 'Nhận xét'), col('created_at', 'Ngày gửi', 'datetime')]
  },
  users: {
    title: 'Tài khoản & Phân quyền', icon: 'shield', group: 'manage', roles: ['ADMIN'],
    description: 'Quản lý tài khoản nhân viên, bệnh nhân, khóa tài khoản và đặt lại mật khẩu.',
    action: 'USER_LIST',
    filters: [q],
    columns: [col('username', 'Tên đăng nhập'), col('display_name', 'Tên hiển thị'), col('role', 'Vai trò', 'role'), state, col('created_at', 'Ngày tạo', 'datetime')],
    top: () => [edit('Tạo tài khoản', 'USER_SAVE', userFields(true), { role: 'RECEPTIONIST', status: 'ACTIVE' })],
    actions: row => [
      edit('Sửa', 'USER_SAVE', userFields(false), {
        username: row.username, displayName: row.display_name, role: row.role, status: row.status, profileId: row.doctor_id ?? row.patient_id
      }, identified(row)),
      edit('Đặt lại MK', 'USER_RESET_PASSWORD', [must('password', 'Mật khẩu mới (ít nhất 8 ký tự)', 'password', { min: 8, max: 72, wide: true })], {}, identified(row))
    ]
  },
  reset_requests: {
    title: 'Yêu cầu đặt lại MK', icon: 'reset', group: 'manage', roles: ['ADMIN'],
    description: 'Tiếp nhận yêu cầu quên mật khẩu từ người dùng và cấp mật khẩu mới an toàn.',
    action: 'PASSWORD_RESET_LIST',
    columns: [
      col('username', 'Tên đăng nhập'), col('display_name', 'Họ tên'), col('role', 'Vai trò', 'role'),
      col('phone', 'SĐT liên hệ'), col('reason', 'Ghi chú'), state, col('created_at', 'Ngày gửi', 'datetime')
    ],
    actions: row => row.status === 'PENDING' ? [
      edit('Cấp mật khẩu mới', 'PASSWORD_RESET_RESOLVE', [
        must('newPassword', 'Mật khẩu mới cấp cho người dùng (ít nhất 8 ký tự)', 'password', { min: 8, max: 72, wide: true })
      ], {}, { id: row.id, decision: 'RESOLVED' }),
      confirm('Từ chối', 'PASSWORD_RESET_RESOLVE', { id: row.id, decision: 'REJECTED' }, 'Từ chối yêu cầu đặt lại mật khẩu này?', true)
    ] : []
  },
  settings: {
    title: 'Cài đặt phòng khám', icon: 'settings', group: 'manage', roles: ['ADMIN'],
    description: 'Cấu hình thông tin phòng khám, API Key AI Chatbot (Gemini / OpenAI), VietQR và Email SMTP.',
    action: 'SETTINGS_LIST',
    columns: [col('label', 'Mục cấu hình'), col('setting_key', 'Khóa'), col('setting_value', 'Giá trị hiện tại'), col('updated_at', 'Cập nhật', 'datetime')],
    actions: row => [
      edit(
        row.is_secret ? 'Nhập / Đổi khóa' : 'Chỉnh sửa',
        'SETTINGS_SAVE',
        [f('settingValue', row.label || row.setting_key, row.is_secret ? 'password' : 'text', { max: 500, wide: true, required: !row.is_secret && !row.setting_key.startsWith('smtp_') })],
        { settingValue: row.is_secret ? '' : row.setting_value },
        { settingKey: row.setting_key }
      )
    ]
  },
  monitor: {
    title: 'Giám sát Server', icon: 'server', group: 'manage', roles: ['ADMIN'],
    description: 'Theo dõi kết nối Client–Server TCP/HTTP, lưu lượng thời gian thực, nhật ký gói tin và ngắt phiên từ xa.',
    action: 'SERVER_MONITOR',
    columns: []
  },
  audit: {
    title: 'Nhật ký hoạt động', icon: 'history', group: 'manage', roles: ['ADMIN'],
    description: 'Theo dõi đầy đủ các thao tác ghi dữ liệu trên toàn hệ thống.',
    action: 'AUDIT_LIST',
    columns: [col('created_at', 'Thời gian', 'datetime'), col('actor', 'Người thực hiện'), col('action', 'Thao tác'), col('entity_type', 'Đối tượng'), col('entity_id', 'Mã nội bộ')]
  }
};

function catalog(title, icon, code, kind, roles) {
  const isRoom = kind === 'room';
  const fields = [...baseCatalog, ...(isRoom ? [f('location', 'Vị trí', 'text', { max: 120 })] : []), longText('description', 'Mô tả')];
  return {
    title, icon, group: 'manage', roles,
    description: isRoom ? 'Danh mục phòng khám và vị trí sử dụng.' : 'Danh mục chuyên khoa đang được quản lý.',
    action: code + '_LIST', filters: [q],
    columns: [col('code', 'Mã'), col('name', 'Tên'), ...(isRoom ? [col('location', 'Vị trí')] : []), col('description', 'Mô tả'), active],
    top: adminTop(edit(isRoom ? 'Thêm phòng' : 'Thêm chuyên khoa', code + '_SAVE', fields)),
    actions: adminOnly(row => [
      edit('Sửa', code + '_SAVE', fields, row, identified(row)),
      ...(row.is_active
        ? [confirm('Ngừng hoạt động', 'CATALOG_DISABLE', { id: row.id, kind }, 'Ngừng sử dụng mục này?', true)]
        : [confirm('Kích hoạt lại', 'CATALOG_ENABLE', { id: row.id, kind }, 'Kích hoạt lại mục này?')])
    ])
  };
}

function userFields(required) {
  return [
    must('username', 'Tên đăng nhập', 'text', { max: 50 }),
    must('displayName', 'Tên hiển thị', 'text', { max: 120 }),
    must('role', 'Vai trò', 'select', { options: opts(roleLabels) }),
    must('status', 'Trạng thái', 'select', { options: statusOptions(['ACTIVE', 'LOCKED']) }),
    f('profileId', 'Hồ sơ liên kết', 'select', { profileFilter: true }),
    f('password', required ? 'Mật khẩu' : 'Mật khẩu mới (nếu đổi)', 'password', { required, max: 72, min: 8 })
  ];
}
