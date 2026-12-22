import { iconSvg } from './icons.js';

const money = v => Number(v || 0).toLocaleString('vi-VN') + 'đ';
const initials = name => (name || 'BS').trim().split(/\s+/).slice(-2).map(w => w[0]).join('').toUpperCase();
const esc = s => String(s ?? '').replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');

export async function renderPublicPortal({ container, request, onLogin, onRegister, onBookDoctor, onOpenTv, getTheme, onToggleTheme }) {
  container.replaceChildren();
  const loading = document.createElement('div');
  loading.className = 'portal-loading';
  loading.textContent = 'Đang tải thông tin phòng khám…';
  container.append(loading);

  let data;
  try {
    data = await request('PUBLIC_PORTAL');
  } catch (err) {
    loading.textContent = 'Không thể tải cổng thông tin: ' + err.message;
    return;
  }

  const s = data.settings || {};
  const specialties = data.specialties || [];
  const doctors = data.doctors || [];
  const stats = data.stats || {};
  let activeSpec = '';
  let searchQuery = '';

  const root = document.createElement('div');
  root.className = 'portal-shell';

  // Header
  const header = document.createElement('header');
  header.className = 'portal-header';
  header.innerHTML = `
    <div class="portal-header-inner">
      <a class="brand" href="#portal"><span class="brand-mark" aria-hidden="true">+</span><span>ClinicBook</span></a>
      <nav class="portal-nav" aria-label="Điều hướng công khai">
        <a href="#portal-specialties">Chuyên khoa</a>
        <a href="#portal-doctors">Đội ngũ bác sĩ</a>
        <button type="button" class="text-button" data-action="tv">Bảng chờ TV</button>
      </nav>
      <div class="portal-auth-actions">
        <button type="button" class="icon-btn theme-toggle" data-action="theme" title="Chuyển giao diện Sáng / Tối"></button>
        <button type="button" data-action="login">Đăng nhập</button>
        <button type="button" class="primary" data-action="register">Đăng ký khám</button>
      </div>
    </div>`;
  const themeBtn = header.querySelector('[data-action=theme]');
  const paintThemeBtn = () => {
    const dark = getTheme?.() === 'dark';
    themeBtn.replaceChildren(iconSvg(dark ? 'sun' : 'moon', 16), document.createTextNode(dark ? 'Sáng' : 'Tối'));
  };
  paintThemeBtn();
  themeBtn.addEventListener('click', () => { onToggleTheme?.(); paintThemeBtn(); });
  header.querySelector('[data-action=tv]').addEventListener('click', onOpenTv);
  header.querySelector('[data-action=login]').addEventListener('click', () => onLogin());
  header.querySelector('[data-action=register]').addEventListener('click', () => onRegister());

  // Hero
  const hero = document.createElement('section');
  hero.className = 'portal-hero';
  hero.innerHTML = `
    <div class="portal-hero-inner">
      <div class="portal-hero-copy">
        <span class="portal-pill">Đặt lịch khám trực tuyến 24/7 · Trợ lý AI tư vấn trực tiếp</span>
        <h1>${esc(s.clinic_name || 'Phòng khám Đa khoa ClinicBook')}</h1>
        <p>Chọn bác sĩ chuyên khoa, xem khung giờ trống thực tế từng 30 phút, nhận phiếu QR check-in và theo dõi kết quả khám – xét nghiệm – đơn thuốc trực tuyến.</p>
        <div class="portal-search-bar">
          <input type="search" id="portal-search" placeholder="Tìm bác sĩ, chuyên khoa (VD: Tim mạch, Nhi khoa, Minh)…" aria-label="Tìm bác sĩ hoặc chuyên khoa">
          <button type="button" class="primary" id="portal-cta-book">Tìm &amp; Đặt lịch</button>
        </div>
        <div class="portal-meta-line">
          <span>${esc(s.clinic_address || 'TP. Hồ Chí Minh')}</span>
          <span>•</span>
          <span>Hotline: <strong>${esc(s.clinic_phone || '1900 6868')}</strong></span>
          <span>•</span>
          <span>${esc(s.working_hours || '07:30 – 17:30')}</span>
        </div>
      </div>
      <div class="portal-hero-stats">
        <div class="portal-stat-card"><strong>${stats.doctor_count || doctors.length}</strong><span>Bác sĩ chuyên khoa</span></div>
        <div class="portal-stat-card"><strong>${stats.specialty_count || specialties.length}</strong><span>Chuyên khoa</span></div>
        <div class="portal-stat-card"><strong>${stats.room_count || 5}</strong><span>Phòng khám hiện đại</span></div>
        <div class="portal-stat-card"><strong>${s.slot_duration_minutes || 30}p</strong><span>Khung giờ linh hoạt</span></div>
      </div>
    </div>`;
  hero.querySelector('#portal-cta-book').addEventListener('click', () => {
    const q = hero.querySelector('#portal-search')?.value?.trim();
    if (q) {
      root.querySelector('#portal-doctors')?.scrollIntoView({ behavior: 'smooth' });
    } else {
      onLogin();
    }
  });

  // Specialties section
  const specSection = document.createElement('section');
  specSection.id = 'portal-specialties';
  specSection.className = 'portal-section';
  specSection.innerHTML = `
    <div class="portal-section-head">
      <div><h2>Chuyên khoa nổi bật</h2><p>Chọn chuyên khoa để lọc nhanh đội ngũ bác sĩ đang tiếp nhận đặt lịch.</p></div>
    </div>
    <div class="portal-spec-chips" id="portal-spec-chips"></div>`;

  // Doctors section
  const docSection = document.createElement('section');
  docSection.id = 'portal-doctors';
  docSection.className = 'portal-section';
  docSection.innerHTML = `
    <div class="portal-section-head">
      <div><h2>Đội ngũ Bác sĩ</h2><p>Minh bạch học vị, kinh nghiệm, chi phí khám và đánh giá thực tế từ bệnh nhân.</p></div>
      <span id="portal-doc-count" class="badge"></span>
    </div>
    <div class="portal-doctor-grid" id="portal-doctor-grid"></div>`;

  // Footer
  const footer = document.createElement('footer');
  footer.className = 'portal-footer';
  footer.innerHTML = `
    <div class="portal-footer-inner">
      <div><strong>${esc(s.clinic_name || 'ClinicBook')}</strong> · ${esc(s.clinic_address || '')}</div>
      <div>Cổng quản trị nhân viên & bệnh nhân · <button type="button" class="inline-link" data-action="staff-login">Đăng nhập hệ thống</button></div>
    </div>`;
  footer.querySelector('[data-action=staff-login]').addEventListener('click', () => onLogin());

  root.append(header, hero, specSection, docSection, footer);
  container.replaceChildren(root);

  const chipsHost = root.querySelector('#portal-spec-chips');
  const gridHost = root.querySelector('#portal-doctor-grid');
  const countEl = root.querySelector('#portal-doc-count');
  const searchInput = root.querySelector('#portal-search');

  function renderChips() {
    chipsHost.replaceChildren();
    const allBtn = document.createElement('button');
    allBtn.type = 'button';
    allBtn.className = 'spec-chip' + (activeSpec === '' ? ' active' : '');
    allBtn.textContent = `Tất cả (${doctors.length})`;
    allBtn.addEventListener('click', () => { activeSpec = ''; renderChips(); renderDoctors(); });
    chipsHost.append(allBtn);
    for (const sp of specialties) {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'spec-chip' + (String(activeSpec) === String(sp.id) ? ' active' : '');
      btn.textContent = `${sp.name} (${sp.doctor_count || 0})`;
      btn.addEventListener('click', () => { activeSpec = String(sp.id); renderChips(); renderDoctors(); });
      chipsHost.append(btn);
    }
  }

  function renderDoctors() {
    const q = searchQuery.trim().toLowerCase();
    const filtered = doctors.filter(d => {
      if (activeSpec && String(d.specialty_id) !== String(activeSpec)) return false;
      if (q && !(d.name + ' ' + d.specialty_name + ' ' + (d.degree || '') + ' ' + (d.bio || '')).toLowerCase().includes(q)) return false;
      return true;
    });
    countEl.textContent = `${filtered.length} bác sĩ`;
    gridHost.replaceChildren();
    if (!filtered.length) {
      const empty = document.createElement('p');
      empty.className = 'panel empty';
      empty.textContent = 'Không tìm thấy bác sĩ phù hợp bộ lọc.';
      gridHost.append(empty);
      return;
    }
    for (const doc of filtered) {
      const card = document.createElement('article');
      card.className = 'doctor-card';
      const rating = Number(doc.avg_rating || 0);
      const revCount = Number(doc.review_count || 0);
      const nextDate = doc.next_work_date ? doc.next_work_date.split('-').reverse().join('/') : 'Chưa mở lịch';
      card.innerHTML = `
        <div class="doctor-card-top">
          <div class="doc-avatar" style="background:${esc(doc.avatar_color || '#284d36')}" data-avatar></div>
          <div class="doc-head-info">
            <span class="badge">${esc(doc.specialty_name)}</span>
            <h3>${doc.degree ? esc(doc.degree) + ' ' : ''}${esc(doc.name)}</h3>
            <div class="doc-submeta">
              <span>${Number(doc.experience_years || 5)} năm kinh nghiệm</span>
              <span>•</span>
              <span class="star-pill">★ ${rating > 0 ? rating.toFixed(1) : 'Mới'} ${revCount > 0 ? `(${revCount})` : ''}</span>
            </div>
          </div>
        </div>
        <p class="doc-bio">${esc(doc.bio || 'Bác sĩ chuyên khoa giàu kinh nghiệm, tận tâm với người bệnh.')}</p>
        <div class="doc-slots-preview" data-preview></div>
        <div class="doctor-card-foot">
          <div class="doc-fee">
            <small>Giá khám tham khảo</small>
            <strong>${money(doc.consultation_fee)}</strong>
          </div>
          <div class="doc-foot-actions">
            <button type="button" data-check-slots>Xem giờ trống (${esc(nextDate)})</button>
            <button type="button" class="primary" data-book>Đặt lịch</button>
          </div>
        </div>`;

      const avatarBox = card.querySelector('[data-avatar]');
      if (doc.avatar_url) {
        const img = document.createElement('img');
        img.src = doc.avatar_url;
        img.alt = doc.name;
        img.addEventListener('error', () => { avatarBox.textContent = initials(doc.name); });
        avatarBox.append(img);
      } else {
        avatarBox.textContent = initials(doc.name);
      }

      const previewHost = card.querySelector('[data-preview]');
      card.querySelector('[data-check-slots]').addEventListener('click', async () => {
        if (!doc.next_work_date) {
          previewHost.textContent = 'Bác sĩ chưa có ca làm sắp tới.';
          return;
        }
        previewHost.textContent = 'Đang kiểm tra khung giờ trống…';
        try {
          const slots = await request('PUBLIC_SLOTS', { doctorId: doc.id, date: doc.next_work_date });
          const open = slots.filter(sl => sl.available);
          previewHost.replaceChildren();
          if (!open.length) {
            const allPast = slots.length > 0 && slots.every(sl => sl.reason === 'PAST');
            previewHost.textContent = allPast
              ? `Ca làm ngày ${nextDate} đã kết thúc. Vui lòng chọn ngày tiếp theo khi đặt lịch.`
              : `Ngày ${nextDate} đã kín lịch.`;
            return;
          }
          const lbl = document.createElement('small');
          lbl.textContent = `Khung giờ trống ngày ${nextDate} (${open[0].roomName}):`;
          const wrap = document.createElement('div');
          wrap.className = 'slot-chip-row';
          for (const sl of open.slice(0, 8)) {
            const chip = document.createElement('button');
            chip.type = 'button';
            chip.className = 'slot-chip open';
            chip.textContent = `${sl.startTime}–${sl.endTime}`;
            chip.addEventListener('click', () => onBookDoctor({
              specialtyId: doc.specialty_id, doctorId: doc.id, roomId: sl.roomId,
              date: doc.next_work_date, startTime: sl.startTime, endTime: sl.endTime
            }));
            wrap.append(chip);
          }
          previewHost.append(lbl, wrap);
        } catch (err) {
          previewHost.textContent = err.message;
        }
      });
      card.querySelector('[data-book]').addEventListener('click', () => onBookDoctor({
        specialtyId: doc.specialty_id, doctorId: doc.id, date: doc.next_work_date || ''
      }));
      gridHost.append(card);
    }
  }

  searchInput.addEventListener('input', () => { searchQuery = searchInput.value; renderDoctors(); });
  renderChips();
  renderDoctors();
}

export async function renderTvDisplay({ container, request, onExit }) {
  container.replaceChildren();
  const shell = document.createElement('div');
  shell.className = 'tv-shell';
  shell.innerHTML = `
    <header class="tv-header">
      <div class="brand brand-on-dark"><span class="brand-mark">+</span><span>ClinicBook · Bảng gọi số phòng khám</span></div>
      <div class="tv-header-right">
        <span id="tv-clock" class="tv-clock"></span>
        <button type="button" class="tv-exit-btn" id="tv-exit">Quay lại</button>
      </div>
    </header>
    <div id="tv-grid" class="tv-grid">Đang tải dữ liệu hàng đợi…</div>`;
  shell.querySelector('#tv-exit').addEventListener('click', onExit);
  container.append(shell);

  const grid = shell.querySelector('#tv-grid');
  const clock = shell.querySelector('#tv-clock');

  async function refresh() {
    if (!shell.isConnected) return;
    try {
      const data = await request('QUEUE_DISPLAY');
      clock.textContent = `${data.date.split('-').reverse().join('/')} · ${data.updatedAt}`;
      grid.replaceChildren();
      for (const room of data.rooms || []) {
        const card = document.createElement('article');
        card.className = 'tv-room-card' + (room.active ? ' is-calling' : '');
        const activeHtml = room.active
          ? `<div class="tv-now-number">#${String(room.active.ticketNumber).padStart(2, '0')}</div>
             <div class="tv-now-meta"><strong>${esc(room.active.patientShort)}</strong><span>${room.active.status === 'CALLED' ? 'MỜI VÀO PHÒNG' : 'ĐANG KHÁM'} · BS. ${esc(room.active.doctorName)}</span></div>`
          : `<div class="tv-now-empty">Chưa gọi số</div>`;
        const waitingHtml = (room.waiting || []).length
          ? room.waiting.slice(0, 6).map(w => `<span class="tv-wait-pill">#${String(w.ticketNumber).padStart(2, '0')} ${esc(w.patientShort)}</span>`).join('')
          : '<span class="tv-wait-none">Không có bệnh nhân chờ</span>';
        card.innerHTML = `
          <div class="tv-room-head">
            <div><span class="tv-room-code">${esc(room.roomCode)}</span><h2>${esc(room.roomName)}</h2></div>
            <small>${esc(room.location || '')}</small>
          </div>
          <div class="tv-now-box">${activeHtml}</div>
          <div class="tv-wait-box">
            <small>Tiếp theo (${(room.waiting || []).length})</small>
            <div class="tv-wait-list">${waitingHtml}</div>
          </div>`;
        grid.append(card);
      }
    } catch (err) {
      grid.textContent = 'Đang chờ kết nối máy chủ: ' + err.message;
    }
  }

  await refresh();
  const timer = setInterval(() => {
    if (!shell.isConnected) { clearInterval(timer); return; }
    refresh();
  }, 5000);
}
