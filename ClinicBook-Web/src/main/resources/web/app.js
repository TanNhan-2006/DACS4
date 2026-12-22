import { screens, today, roleLabels, statusLabels, paymentLabels } from './screens.js';
import { iconSvg, makeQrSvg } from './icons.js';
import { renderPublicPortal, renderTvDisplay } from './portal.js';
import { createAiChatWidget } from './chat.js';

const $ = selector => document.querySelector(selector);
const TAB_TOKEN_KEY = 'clinic_tab_token';
const THEME_KEY = 'clinic_theme';

// ================= THEME (LIGHT / DARK) =================
let currentTheme = localStorage.getItem(THEME_KEY) || 'light';
function applyTheme(next) {
  currentTheme = next === 'dark' ? 'dark' : 'light';
  document.documentElement.dataset.theme = currentTheme;
  try { localStorage.setItem(THEME_KEY, currentTheme); } catch {}
  for (const btn of document.querySelectorAll('#theme-toggle-login, #theme-toggle-ws')) {
    const dark = currentTheme === 'dark';
    btn.replaceChildren(iconSvg(dark ? 'sun' : 'moon', 16), document.createTextNode(dark ? 'Sáng' : 'Tối'));
  }
}
function toggleTheme() { applyTheme(currentTheme === 'dark' ? 'light' : 'dark'); }
applyTheme(currentTheme);

// ================= PER-TAB AUTH TOKEN =================
const getTabToken = () => { try { return sessionStorage.getItem(TAB_TOKEN_KEY) || ''; } catch { return ''; } };
const setTabToken = tok => {
  try {
    if (tok) sessionStorage.setItem(TAB_TOKEN_KEY, tok);
    else sessionStorage.removeItem(TAB_TOKEN_KEY);
  } catch {}
};
const tabHeaders = (extra = {}) => {
  const token = getTabToken();
  return token ? { 'X-Clinic-Tab': '1', 'X-Clinic-Token': token, ...extra } : { 'X-Clinic-Tab': '1', ...extra };
};
const node = (tag, text, cls) => {
  const element = document.createElement(tag);
  if (text !== undefined) element.textContent = text;
  if (cls) element.className = cls;
  return element;
};
const button = (text, fn, cls) => {
  const el = node('button', text, cls);
  el.type = 'button';
  el.addEventListener('click', fn);
  return el;
};
const money = v => Number(v || 0).toLocaleString('vi-VN') + 'đ';
const esc = s => String(s ?? '').replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');

const portal = $('#portal'), tvDisplay = $('#tv-display'), login = $('#login'), workspace = $('#workspace');
const dialog = $('#editor'), editor = $('#editor-form');
const intakeDialog = $('#intake-dialog'), intakeForm = $('#intake-form');
const richDialog = $('#rich-dialog'), richBody = $('#rich-body'), richTitle = $('#rich-title');
const geminiPage = $('#gemini-page');

let user = null, selected = '', filters = {}, lookups = {}, revision = -1, loadSequence = 0;
let dialogAction = null, polling = false, refreshing = false, refreshTarget = false;
let intakeSession = null;
let currentPageNum = 1, lastStatsResult = null, pendingBookPrefill = null, monitorLogQuery = '';
let floatingChat = null, inlineChat = null, networkInfoCache = null;
const PAGE_SIZE = 15;

// ================= TOASTS =================
function toast(text, error = false) {
  const host = $('#toasts');
  const item = node('div', text, 'toast' + (error ? ' error' : ''));
  host.append(item);
  setTimeout(() => item.remove(), 3600);
}

// ================= API (PER-TAB TOKEN ISOLATED) =================
async function request(action, data = {}) {
  const response = await fetch('/api/action', {
    method: 'POST',
    headers: tabHeaders({ 'Content-Type': 'application/json' }),
    body: JSON.stringify({ action, data })
  });
  const result = await response.json();
  if (!result.success) {
    if (user && ['UNAUTHENTICATED', 'TCP_UNAVAILABLE'].includes(result.code)) {
      setTabToken('');
      showLogin(result.message);
    }
    throw new Error(result.message);
  }
  return result.data;
}

// ================= VIEW SWITCHING & ROUTING =================
function hideAllRoots() {
  portal.hidden = true;
  tvDisplay.hidden = true;
  login.hidden = true;
  workspace.hidden = true;
}

function showPortal() {
  if (dialog.open) dialog.close();
  if (intakeDialog.open) intakeDialog.close();
  if (richDialog.open) richDialog.close();
  hideAllRoots();
  portal.hidden = false;
  if (location.hash !== '#portal') history.replaceState(null, '', '#portal');
  renderPublicPortal({
    container: portal,
    request,
    getTheme: () => currentTheme,
    onToggleTheme: toggleTheme,
    onLogin: () => showLogin('', false),
    onRegister: () => showLogin('', true),
    onBookDoctor: prefill => {
      pendingBookPrefill = prefill;
      showLogin('Đăng nhập tài khoản bệnh nhân để hoàn tất đặt lịch với bác sĩ đã chọn.', false, true);
    },
    onOpenTv: () => showTv()
  });
  $('#ai-widget-root').hidden = false;
}

function showTv() {
  hideAllRoots();
  tvDisplay.hidden = false;
  $('#ai-widget-root').hidden = true;
  history.replaceState(null, '', '#tv-queue');
  renderTvDisplay({
    container: tvDisplay,
    request,
    onExit: () => {
      $('#ai-widget-root').hidden = false;
      if (user) {
        hideAllRoots();
        workspace.hidden = false;
        history.replaceState(null, '', '#' + (selected || 'appointments'));
      } else {
        showPortal();
      }
    }
  });
}

function showLogin(reason = '', openRegister = false, isInfo = false) {
  if (!isInfo) {
    user = null;
    selected = '';
    revision = -1;
    loadSequence++;
  }
  if (dialog.open) dialog.close();
  if (intakeDialog.open) intakeDialog.close();
  if (richDialog.open) richDialog.close();
  hideAllRoots();
  login.hidden = false;
  $('#ai-widget-root').hidden = false;
  showRegistration(openRegister);
  $('#login-info').textContent = isInfo ? reason : '';
  $('#login-info').hidden = !(isInfo && reason);
  $('#login-error').textContent = isInfo ? '' : reason;
  $('#login-error').hidden = isInfo || !reason;
  if (location.hash !== '#login') history.replaceState(null, '', '#login');
  if (!openRegister) $('#login-form input')?.focus();
}

$('#login-open-portal').addEventListener('click', showPortal);
$('#back-to-portal').addEventListener('click', e => { e.preventDefault(); showPortal(); });
$('#open-tv-btn').addEventListener('click', showTv);
$('#theme-toggle-login').addEventListener('click', toggleTheme);
$('#theme-toggle-ws').addEventListener('click', toggleTheme);

// ================= FORGOT PASSWORD MODAL =================
$('#open-forgot-password').addEventListener('click', () => {
  richTitle.textContent = 'Yêu cầu đặt lại mật khẩu';
  richBody.replaceChildren();
  const form = node('form', undefined, 'form-grid');
  form.innerHTML = `
    <p class="wide" style="color:var(--muted);font-size:.9rem">Nhập tên đăng nhập và số điện thoại đã đăng ký. Yêu cầu sẽ được gửi tới Quản trị viên phòng khám để xác minh và cấp mật khẩu mới.</p>
    <label class="wide">Tên đăng nhập<input name="username" required maxlength="50" autocomplete="username" placeholder="VD: patient1"></label>
    <label class="wide">Số điện thoại xác minh<input name="phone" type="tel" maxlength="25" placeholder="VD: 0912345678"></label>
    <label class="wide">Ghi chú thêm (không bắt buộc)<textarea name="reason" maxlength="300" placeholder="VD: Quên mật khẩu, cần cấp lại để xem kết quả khám"></textarea></label>
    <p class="error wide" id="fp-err" hidden></p>
    <p class="status-message wide" id="fp-ok" hidden></p>
    <div class="dialog-actions wide"><button type="button" id="fp-close">Đóng</button><button type="submit" class="primary">Gửi yêu cầu</button></div>`;
  form.querySelector('#fp-close').addEventListener('click', () => richDialog.close());
  form.addEventListener('submit', async e => {
    e.preventDefault();
    const errEl = form.querySelector('#fp-err'), okEl = form.querySelector('#fp-ok');
    errEl.hidden = true; okEl.hidden = true;
    const submitBtn = form.querySelector('[type="submit"]');
    submitBtn.disabled = true;
    try {
      const res = await request('AUTH_REQUEST_RESET', Object.fromEntries(new FormData(form)));
      okEl.textContent = res.message || 'Đã gửi yêu cầu đặt lại mật khẩu tới Quản trị viên.';
      okEl.hidden = false;
      form.reset();
      toast('Đã gửi yêu cầu đặt lại mật khẩu.');
    } catch (err) {
      errEl.textContent = err.message;
      errEl.hidden = false;
    } finally { submitBtn.disabled = false; }
  });
  richBody.append(form);
  richDialog.showModal();
});

async function activate(account) {
  user = account;
  lookups = {};
  revision = -1;
  $('#display-name').textContent = account.displayName;
  $('#role-name').textContent = roleLabels[account.role] || account.role;
  $('#avatar').textContent = account.displayName.trim().split(/\s+/).slice(-1)[0].slice(0, 1).toUpperCase();
  $('#top-date').textContent = new Intl.DateTimeFormat('vi-VN', { timeZone: 'Asia/Ho_Chi_Minh', dateStyle: 'full' }).format(new Date());
  $('#notif-icon').replaceChildren(iconSvg('bell', 17));

  const nav = $('#navigation');
  nav.replaceChildren();
  const pages = Object.entries(screens).filter(([, view]) => view.roles.includes(account.role));
  let group;
  for (const [key, view] of pages) {
    const nextGroup = view.group === 'work' ? 'Công việc & Lâm sàng' : 'Danh mục & Quản trị';
    if (nextGroup !== group && account.role !== 'PATIENT') nav.append(node('p', nextGroup, 'nav-group'));
    group = nextGroup;
    const b = button(view.label?.(context()) || view.title, () => openPage(key));
    b.prepend(iconSvg(view.icon, 17));
    b.dataset.page = key;
    nav.append(b);
  }
  hideAllRoots();
  workspace.hidden = false;

  const hashPage = location.hash.replace(/^#/, '');
  const initialPage = pages.some(([k]) => k === hashPage) ? hashPage : pages[0][0];
  openPage(initialPage);
  loadNotifications();

  // If user came from Public Portal clicking a doctor/slot, auto-open Booking modal!
  if (pendingBookPrefill && ['PATIENT', 'RECEPTIONIST', 'ADMIN'].includes(account.role)) {
    const prefill = pendingBookPrefill;
    pendingBookPrefill = null;
    openPage('appointments');
    setTimeout(() => {
      const topActions = screens.appointments.top(context());
      if (topActions.length) {
        runAction({ ...topActions[0], values: { ...topActions[0].values, ...prefill } });
      }
    }, 350);
  }
}

// ================= AUTH HANDLERS =================
$('#login-form').addEventListener('submit', async event => {
  event.preventDefault();
  const form = event.currentTarget, submit = form.querySelector('button[type="submit"]');
  submit.disabled = true;
  $('#login-error').hidden = true;
  $('#login-info').hidden = true;
  const inputs = Object.fromEntries(new FormData(form));
  try {
    const account = await request('AUTH_LOGIN', inputs);
    if (account?.token) setTabToken(account.token);
    await activate(account);
    form.reset();
    toast('Đăng nhập thành công.');
  } catch (err) {
    showLogin(err.message || 'Không thể kết nối ClinicBook.');
    form.elements.password.value = '';
  } finally { submit.disabled = false; }
});

const registration = $('#register-form');
function showRegistration(open) {
  $('#login-panel').hidden = open;
  $('#register-panel').hidden = !open;
  if (!open) $('#register-error').hidden = true;
}
$('#open-register').addEventListener('click', () => {
  registration.elements.dateOfBirth.max = today();
  showRegistration(true);
  registration.elements.fullName.focus();
});
$('#back-to-login').addEventListener('click', () => {
  registration.elements.password.value = '';
  registration.elements.confirmPassword.value = '';
  showRegistration(false);
  $('#login-form').elements.username.focus();
});
for (const toggle of document.querySelectorAll('.password-toggle')) {
  toggle.addEventListener('click', () => {
    const input = document.getElementById(toggle.getAttribute('aria-controls'));
    const reveal = input.type === 'password';
    input.type = reveal ? 'text' : 'password';
    toggle.textContent = reveal ? 'Ẩn' : 'Hiện';
    toggle.setAttribute('aria-pressed', String(reveal));
  });
}
registration.elements.confirmPassword.addEventListener('input', e => e.target.setCustomValidity(''));
registration.elements.password.addEventListener('input', () => registration.elements.confirmPassword.setCustomValidity(''));
registration.addEventListener('submit', async event => {
  event.preventDefault();
  const inputs = Object.fromEntries(new FormData(registration));
  const confirmEl = registration.elements.confirmPassword;
  if (inputs.password !== inputs.confirmPassword) {
    confirmEl.setCustomValidity('Mật khẩu xác nhận chưa khớp.');
    confirmEl.reportValidity();
    return;
  }
  delete inputs.confirmPassword;
  const submit = registration.querySelector('button[type="submit"]'), error = $('#register-error');
  submit.disabled = true;
  error.hidden = true;
  try {
    const created = await request('AUTH_REGISTER', inputs);
    registration.reset();
    $('#login-form').reset();
    $('#login-form').elements.username.value = created.username;
    showRegistration(false);
    const info = $('#login-info');
    info.textContent = 'Đã tạo tài khoản thành công. Bạn có thể đăng nhập ngay.';
    info.hidden = false;
    $('#login-password').focus();
  } catch (err) {
    error.textContent = err.message;
    error.hidden = false;
  } finally { submit.disabled = false; }
});

function setNavigation(open) {
  $('#navigation').toggleAttribute('data-open', open);
  $('#nav-toggle').setAttribute('aria-expanded', String(open));
}
$('#nav-toggle').addEventListener('click', () => setNavigation(!$('#navigation').hasAttribute('data-open')));

$('#logout').addEventListener('click', async () => {
  try { await request('AUTH_LOGOUT'); } catch {}
  setTabToken('');
  user = null;
  toast('Đã đăng xuất.');
  showPortal();
});
$('#editor-close').addEventListener('click', () => dialog.close());
$('#editor-cancel').addEventListener('click', () => dialog.close());
$('#rich-close').addEventListener('click', () => richDialog.close());

// ================= NOTIFICATIONS BELL =================
const notifDropdown = $('#notif-dropdown');
$('#notif-btn').addEventListener('click', async e => {
  e.stopPropagation();
  const open = notifDropdown.hidden;
  notifDropdown.hidden = !open;
  $('#notif-btn').setAttribute('aria-expanded', String(open));
  if (open) await loadNotifications();
});
document.addEventListener('click', e => {
  if (!notifDropdown.hidden && !e.target.closest('.notif-wrap')) {
    notifDropdown.hidden = true;
    $('#notif-btn').setAttribute('aria-expanded', 'false');
  }
});
$('#notif-read-all').addEventListener('click', async () => {
  try {
    await request('NOTIFICATION_READ', {});
    await loadNotifications();
  } catch {}
});

async function loadNotifications() {
  if (!user) return;
  try {
    const res = await request('NOTIFICATION_LIST');
    const unread = Number(res.unreadCount || 0);
    const badge = $('#notif-badge');
    badge.textContent = unread > 99 ? '99+' : String(unread);
    badge.hidden = unread === 0;
    const list = $('#notif-list');
    list.replaceChildren();
    if (!(res.items || []).length) {
      list.append(node('p', 'Chưa có thông báo nào.', 'empty'));
      return;
    }
    for (const item of res.items) {
      const el = node('div', undefined, 'notif-item' + (item.is_read ? '' : ' unread'));
      el.append(
        node('strong', item.title || item.event_type),
        node('p', item.message || ''),
        node('small', format(item.created_at, 'datetime'))
      );
      if (!item.is_read) {
        el.addEventListener('click', async () => {
          await request('NOTIFICATION_READ', { id: item.id });
          await loadNotifications();
        });
      }
      list.append(el);
    }
  } catch {}
}

// ================= CHANGE PASSWORD =================
$('#change-password-btn').addEventListener('click', () => {
  richTitle.textContent = 'Đổi mật khẩu tài khoản';
  richBody.replaceChildren();
  const form = node('form', undefined, 'form-grid');
  form.innerHTML = `
    <label class="wide">Mật khẩu hiện tại<input name="currentPassword" type="password" required maxlength="72"></label>
    <label>Mật khẩu mới<input name="newPassword" type="password" required minlength="8" maxlength="72"></label>
    <label>Xác nhận mật khẩu mới<input name="confirmPassword" type="password" required minlength="8" maxlength="72"></label>
    <p class="error wide" id="cp-err" hidden></p>
    <div class="dialog-actions wide"><button type="button" id="cp-cancel">Hủy</button><button type="submit" class="primary">Cập nhật mật khẩu</button></div>`;
  form.querySelector('#cp-cancel').addEventListener('click', () => richDialog.close());
  form.addEventListener('submit', async e => {
    e.preventDefault();
    const vals = Object.fromEntries(new FormData(form));
    const errEl = form.querySelector('#cp-err');
    errEl.hidden = true;
    if (vals.newPassword !== vals.confirmPassword) {
      errEl.textContent = 'Mật khẩu xác nhận không khớp.';
      errEl.hidden = false;
      return;
    }
    try {
      await request('AUTH_CHANGE_PASSWORD', { currentPassword: vals.currentPassword, newPassword: vals.newPassword });
      richDialog.close();
      toast('Đổi mật khẩu thành công.');
    } catch (err) {
      errEl.textContent = err.message;
      errEl.hidden = false;
    }
  });
  richBody.append(form);
  richDialog.showModal();
});

// ================= PAGE NAVIGATION =================
const context = () => ({ user, filters });
function openPage(key, query = {}) {
  if (!user || !screens[key]?.roles.includes(user.role)) return;
  selected = key;
  currentPageNum = 1;
  const view = screens[key];
  filters = { ...view.initial?.(), ...query };
  if (location.hash !== '#' + key) history.replaceState(null, '', '#' + key);
  for (const b of $('#navigation').children) {
    if (b.dataset.page === key) b.setAttribute('aria-current', 'page'); else b.removeAttribute('aria-current');
  }
  $('#page-title').textContent = view.label?.(context()) || view.title;
  $('#page-description').textContent = view.description;
  $('#page-actions').replaceChildren();
  $('#page-filters').replaceChildren();
  geminiPage.hidden = key !== 'gemini';
  $('#page-content').hidden = key === 'gemini';
  $('#ai-widget-root').hidden = key === 'gemini';
  setNavigation(false);
  message('');
  render(true);
}

window.addEventListener('hashchange', () => {
  const h = location.hash.replace(/^#/, '');
  if (h === 'tv-queue') { showTv(); return; }
  if (!user) {
    if (h === 'login') showLogin();
    else showPortal();
    return;
  }
  if (screens[h]?.roles.includes(user.role) && h !== selected) openPage(h);
});

async function getLookups() {
  if (!user) return {};
  const current = user;
  const values = await request('LOOKUPS');
  if (current === user) lookups = values;
  return values;
}

function skeletonPanel() {
  const p = node('div', undefined, 'panel skeleton-box');
  for (let i = 0; i < 5; i++) p.append(node('div', undefined, 'skeleton-line'));
  return p;
}

async function render(showLoading = false) {
  if (!user || !selected) return;
  if (selected === 'gemini') {
    if (!inlineChat) {
      inlineChat = createAiChatWidget({ mount: $('#ai-chat-inline'), request, inline: true });
    } else {
      inlineChat.syncFromStorage();
      inlineChat.refreshStatus();
    }
    return;
  }
  const seq = ++loadSequence;
  const view = screens[selected];
  const page = $('#page-content');
  const ctx = context();
  if (showLoading) page.replaceChildren(skeletonPanel());
  try {
    const defs = typeof view.filters === 'function' ? view.filters(ctx) : view.filters || [];
    const [result] = await Promise.all([
      request(view.action, filters),
      defs.some(def => def.source) ? getLookups() : Promise.resolve()
    ]);
    if (seq !== loadSequence || !user) return;
    const tools = $('#page-actions');
    tools.replaceChildren(...(view.top?.(ctx) || []).map((spec, idx) => makeAction(spec, idx === 0)));
    const filterHost = $('#page-filters');
    if (defs.length && (showLoading || !filterHost.firstElementChild)) {
      filterHost.replaceChildren(filterForm(defs, ctx.filters));
    }
    const wrapper = document.createDocumentFragment();
    if (view.action === 'SERVER_MONITOR') {
      wrapper.append(renderServerMonitor(result));
      page.replaceChildren(wrapper);
      return;
    }
    if (view.action === 'STATISTICS') {
      lastStatsResult = result;
      try { networkInfoCache = await (await fetch('/api/network-info')).json(); } catch {}
      if (seq !== loadSequence || !user) return;
      wrapper.append(stats(result));
    }
    if (selected === 'settings') {
      const tip = node('div', undefined, 'alert-banner info');
      tip.innerHTML = `<div><strong>🔑 Hướng dẫn bật Chat AI tự trả lời thật:</strong> Bấm <em>Nhập / Đổi khóa</em> ở dòng <code>gemini_api_key</code> (khóa Google AI Studio bắt đầu bằng <code>AIza...</code> hoặc <code>AQ...</code> lấy tại <strong>aistudio.google.com/apikey</strong>, model khuyến nghị <code>gemini-3.5-flash-lite</code>) hoặc <code>openai_api_key</code> (<code>sk-...</code>). Lưu xong có hiệu lực ngay lập tức, không cần khởi động lại máy chủ!</div>`;
      wrapper.append(tip);
    }
    if (user.role === 'ADMIN' && ['queue', 'visits', 'lab'].includes(selected)) {
      const roleTip = node('div', undefined, 'alert-banner info');
      const hintText = selected === 'queue'
        ? 'Quy trình chuẩn: Lễ tân / Admin Check-in cấp số và có thể Hủy chờ / Gọi lại khi bệnh nhân bận. Tài khoản Bác sĩ (VD: doctor1) sẽ bấm Gọi bệnh nhân tiếp & Bắt đầu khám.'
        : selected === 'visits'
          ? 'Quy trình chuẩn: Bác sĩ phụ trách ghi Nội dung khám, Chẩn đoán ICD-10, Kê đơn thuốc và Hoàn thành khám. Admin có quyền giám sát toàn bộ bệnh án & bệnh sử.'
          : 'Quy trình chuẩn: Bác sĩ chỉ định xét nghiệm, Kỹ thuật viên (lab1) tiếp nhận và trả kết quả. Admin có thể hủy phiếu bị treo nếu có sự cố.';
      roleTip.textContent = hintText;
      wrapper.append(roleTip);
    }
    const allRows = Array.isArray(result) ? result : (result.days || []);
    wrapper.append(table(view, allRows, ctx));
    page.replaceChildren(wrapper);
  } catch (err) {
    if (seq === loadSequence && user) {
      page.replaceChildren(node('p', err.message, 'panel error'));
      page.append(button('Tải lại', () => render(true)));
    }
  }
}

function filterForm(fields, values) {
  const form = node('form', undefined, 'panel filters');
  for (const field of fields) form.append(control(field, values[field.name]));
  const apply = node('button', 'Áp dụng');
  apply.type = 'submit';
  const actions = node('div', undefined, 'filter-buttons');
  actions.append(apply);
  if (fields.some(field => field.name === 'date')) {
    actions.append(button('Hôm nay', () => {
      form.elements.date.value = today();
      form.requestSubmit();
    }));
  }
  actions.append(button('Đặt lại', () => openPage(selected), 'text-button'));
  form.append(actions);
  form.addEventListener('submit', event => {
    event.preventDefault();
    currentPageNum = 1;
    filters = { ...filters, ...Object.fromEntries(new FormData(form)) };
    message('');
    render(true);
  });
  return form;
}

function table(view, rows, ctx) {
  if (!rows.length) {
    const empty = node('div', undefined, 'panel empty');
    empty.append(node('strong', 'Chưa có dữ liệu để hiển thị.'));
    if (selected === 'appointments' && ['PATIENT', 'RECEPTIONIST', 'ADMIN'].includes(ctx.user.role)) {
      empty.append(node('p', 'Bạn có thể đặt lịch mới theo khung giờ trống hoặc thay đổi bộ lọc.'));
    }
    return empty;
  }
  const totalPages = Math.max(1, Math.ceil(rows.length / PAGE_SIZE));
  if (currentPageNum > totalPages) currentPageNum = totalPages;
  const slice = rows.slice((currentPageNum - 1) * PAGE_SIZE, currentPageNum * PAGE_SIZE);

  const panel = node('div', undefined, 'panel'), scroll = node('div', undefined, 'table-wrap');
  const t = node('table', undefined, 'mobile-cards'), head = t.createTHead().insertRow();
  for (const col of view.columns) head.append(node('th', col.label));
  if (view.actions) head.append(node('th', 'Thao tác'));
  const body = t.createTBody();
  for (const row of slice) {
    const tr = body.insertRow();
    for (const col of view.columns) {
      const value = row[col.key], td = tr.insertCell();
      td.dataset.label = col.label;
      if (col.type === 'date' || col.type === 'time' || col.type === 'money') td.classList.add('nowrap');
      if (col.type === 'status' || col.type === 'lab-status' || col.type === 'active') {
        const s = col.type === 'active' ? (value ? 'ACTIVE' : 'DISABLED') : value;
        const label = s === 'DISABLED' ? 'Ngừng hoạt động' : col.type === 'lab-status' && s === 'PENDING' ? 'Chờ tiếp nhận' : statusLabels[s] || s || '—';
        const badge = node('span', label, 'badge');
        if (['ACTIVE', 'COMPLETED', 'CONFIRMED', 'PAID', 'RESOLVED'].includes(s)) badge.dataset.tone = 'success';
        if (['PENDING', 'WAITING', 'CALLED', 'PROCESSING', 'UNPAID'].includes(s)) badge.dataset.tone = 'warning';
        if (['CANCELLED', 'SKIPPED', 'NO_SHOW', 'LOCKED', 'DISABLED', 'REFUNDED', 'REJECTED'].includes(s)) badge.dataset.tone = 'danger';
        td.append(badge);
      } else if (col.type === 'role') td.textContent = roleLabels[value] || value;
      else if (col.type === 'rating') {
        const r = Number(value || 0);
        td.innerHTML = r > 0 ? `<span class="star-pill">★ ${r.toFixed(1)}</span>` : '—';
      } else td.textContent = format(value, col.type);
    }
    if (view.actions) {
      const cell = tr.insertCell(), actions = node('div', undefined, 'row-actions');
      cell.dataset.label = 'Thao tác';
      for (const spec of view.actions(row, ctx)) actions.append(makeAction(spec));
      cell.append(actions);
    }
  }
  const summary = node('div', undefined, 'table-summary');
  summary.append(node('span', `Hiển thị ${slice.length} / ${rows.length} bản ghi`));
  if (totalPages > 1) {
    const pager = node('div', undefined, 'pagination');
    const prev = button('← Trước', () => { currentPageNum--; render(false); });
    prev.disabled = currentPageNum <= 1;
    const next = button('Sau →', () => { currentPageNum++; render(false); });
    next.disabled = currentPageNum >= totalPages;
    pager.append(prev, node('span', `Trang ${currentPageNum}/${totalPages}`), next);
    summary.append(pager);
  }
  scroll.append(t);
  panel.append(summary, scroll);
  return panel;
}

function format(value, type) {
  if (value === null || value === undefined || value === '') return '—';
  if (type === 'date') return String(value).split('-').reverse().join('/');
  if (type === 'time') return String(value).slice(0, 5);
  if (type === 'datetime') return format(String(value).slice(0, 10), 'date') + ' ' + String(value).slice(11, 16);
  if (type === 'money') return money(value);
  return value;
}

// ================= ADMIN DASHBOARD (KPIs + SVG CHART + CSV EXPORT) =================
function stats(result) {
  const root = document.createDocumentFragment(), cards = node('div', undefined, 'cards');
  const totals = result.totals || {};
  const days = result.days || [];
  const sum = key => days.reduce((count, row) => count + Number(row[key] || 0), 0);
  const total = sum('appointment_count');
  const pct = count => total ? Math.round(count / total * 100) + '%' : '0%';
  const kpiItems = [
    ['Bệnh nhân hoạt động', totals.patient_count ?? 0],
    ['Bác sĩ hoạt động', totals.doctor_count ?? 0],
    ['Lịch hôm nay', totals.today_count ?? 0],
    ['Đang chờ / gọi', totals.waiting_count ?? 0],
    ['Lịch trong kỳ', total],
    ['Tỷ lệ hoàn thành', pct(sum('completed_appointment_count'))],
    ['Doanh thu đã thu', money(totals.paid_revenue)],
    ['Đánh giá TB', Number(totals.avg_rating || 0) > 0 ? `${Number(totals.avg_rating).toFixed(1)} ★ (${totals.review_count})` : 'Chưa có'],
    ['Thuốc sắp hết (≤20)', totals.low_stock_count ?? 0],
    ['Yêu cầu cấp lại MK', totals.pending_reset_count ?? 0]
  ];
  for (const [label, value] of kpiItems) {
    const card = node('article', undefined, 'card');
    card.append(node('span', label), node('strong', value));
    cards.append(card);
  }
  root.append(cards);

  const lowMeds = result.lowStockMedicines || [];
  if (lowMeds.length) {
    const warn = node('div', undefined, 'alert-banner warning');
    const names = lowMeds.map(m => `${esc(m.name)} (còn ${Number(m.stock_qty)} ${esc(m.unit)})`).join(', ');
    warn.innerHTML = `<div><strong>⚠️ Cảnh báo tồn kho thấp:</strong> ${names}</div>`;
    warn.append(button('Mở Kho thuốc', () => openPage('medicines')));
    root.append(warn);
  }
  if (Number(totals.pending_reset_count || 0) > 0) {
    const reqBanner = node('div', undefined, 'alert-banner warning');
    reqBanner.innerHTML = `<div><strong>🔐 Có ${Number(totals.pending_reset_count)} yêu cầu quên mật khẩu đang chờ Admin xử lý.</strong></div>`;
    reqBanner.append(button('Xem yêu cầu', () => openPage('reset_requests')));
    root.append(reqBanner);
  }
  if (networkInfoCache) {
    const netBar = node('div', undefined, 'alert-banner info');
    const localPill = networkInfoCache.localUrl ? `<span class="network-pill">${esc(networkInfoCache.localUrl)}</span>` : '';
    const lanList = (networkInfoCache.lanUrls || []).map(u => `<span class="network-pill">${esc(u)}</span>`).join('');
    const note = (!networkInfoCache.lanUrls || !networkInfoCache.lanUrls.length)
      ? '<span class="network-pill">Chỉ máy cục bộ (chọn 0.0.0.0 để Máy 2 truy cập)</span>' : lanList;
    netBar.innerHTML = `<div><strong>🌐 Địa chỉ truy cập Mạng LAN / Client–Server</strong> (TCP Socket: <code>${esc(networkInfoCache.tcpEndpoint)}</code> · Phiên đang mở: <strong>${Number(networkInfoCache.activeSessions || 0)}</strong>)<div class="network-urls">${localPill}${note}</div></div>`;
    root.append(netBar);
  }

  const charts = node('div', undefined, 'dashboard-charts');
  // SVG Bar Chart for Daily Appointments
  const left = node('section', undefined, 'panel statistics-chart');
  left.append(node('h2', 'Biểu đồ Lịch khám & Hoàn thành theo ngày'));
  if (days.length) {
    const W = 580, H = 200, padL = 32, padB = 34, padT = 16;
    const peak = Math.max(1, ...days.map(d => Number(d.appointment_count || 0)));
    const plotW = W - padL - 12, plotH = H - padB - padT;
    const step = plotW / days.length;
    const barW = Math.min(28, Math.max(10, step * 0.52));
    let svg = `<svg class="svg-chart" viewBox="0 0 ${W} ${H}" role="img" aria-label="Biểu đồ lịch khám theo ngày">`;
    for (let g = 0; g <= 4; g++) {
      const y = padT + plotH * (1 - g / 4);
      const val = Math.round(peak * g / 4);
      svg += `<line x1="${padL}" y1="${y}" x2="${W - 10}" y2="${y}" stroke="var(--line)" stroke-width="1"/>`;
      svg += `<text x="${padL - 6}" y="${y + 4}" text-anchor="end" font-size="10" fill="var(--muted)">${val}</text>`;
    }
    days.forEach((row, idx) => {
      const totalC = Number(row.appointment_count || 0);
      const doneC = Number(row.completed_appointment_count || 0);
      const cx = padL + step * idx + step / 2;
      const hTotal = (totalC / peak) * plotH;
      const hDone = (doneC / peak) * plotH;
      const label = format(row.activity_date, 'date').slice(0, 5);
      svg += `<rect x="${cx - barW / 2}" y="${padT + plotH - hTotal}" width="${barW}" height="${Math.max(2, hTotal)}" rx="4" fill="#6fb987" opacity="0.55"><title>${label}: ${totalC} lịch</title></rect>`;
      if (doneC > 0) {
        svg += `<rect x="${cx - barW / 2}" y="${padT + plotH - hDone}" width="${barW}" height="${hDone}" rx="4" fill="var(--accent)"><title>Hoàn thành: ${doneC}</title></rect>`;
      }
      svg += `<text x="${cx}" y="${H - 12}" text-anchor="middle" font-size="10" fill="var(--muted)">${label}</text>`;
    });
    svg += '</svg>';
    const holder = node('div');
    holder.innerHTML = svg;
    left.append(holder);
  } else {
    left.append(node('p', 'Không có dữ liệu trong khoảng ngày này.', 'empty'));
  }

  // Specialty Breakdown
  const right = node('section', undefined, 'panel statistics-chart');
  right.append(node('h2', 'Lượt khám theo Chuyên khoa'));
  const specs = result.bySpecialty || [];
  const maxSpec = Math.max(1, ...specs.map(s => Number(s.appointment_count || 0)));
  const list = node('div', undefined, 'spec-bar-list');
  for (const sp of specs) {
    const cnt = Number(sp.appointment_count || 0);
    const row = node('div', undefined, 'spec-bar-row');
    row.append(node('span', sp.specialty_name), node('strong', `${cnt} lịch`));
    const track = node('div', undefined, 'spec-bar-track');
    const fill = node('div', undefined, 'spec-bar-fill');
    fill.style.width = `${Math.round(cnt / maxSpec * 100)}%`;
    track.append(fill);
    row.append(track);
    list.append(row);
  }
  right.append(list);
  charts.append(left, right);
  root.append(charts);
  return root;
}

function formatUptimeSec(sec) {
  const s = Math.max(0, Number(sec || 0));
  const h = String(Math.floor(s / 3600)).padStart(2, '0');
  const m = String(Math.floor((s % 3600) / 60)).padStart(2, '0');
  const r = String(s % 60).padStart(2, '0');
  return `${h}:${m}:${r}`;
}

function renderServerMonitor(data) {
  const root = node('div');

  // 1. Live Status & Server Control Bar
  const statusBar = node('section', undefined, 'panel monitor-status-bar');
  const meta = node('div', undefined, 'monitor-status-meta');
  const stBadge = node('span', data.paused ? 'Tạm chặn yêu cầu' : 'Đang hoạt động', 'badge');
  stBadge.dataset.tone = data.paused ? 'warning' : 'success';
  const modePill = node('span', data.mode === 'tcp' ? '2-Machine TCP Server' : 'All-in-One (TCP + Web)', 'network-pill');
  const dbBadge = node('span', data.dbOk ? `MySQL OK (${data.dbLatencyMs} ms)` : 'MySQL Mất kết nối', 'badge');
  dbBadge.dataset.tone = data.dbOk ? 'success' : 'danger';
  const upText = node('span', `Uptime: ${formatUptimeSec(data.uptimeSeconds)} · TCP: ${data.tcpEndpoint}`, 'monitor-mono');
  meta.append(stBadge, modePill, dbBadge, upText);

  const actions = node('div', undefined, 'monitor-actions');
  actions.append(
    button('Làm mới + Ping DB', async () => {
      try {
        const fresh = await request('SERVER_MONITOR', { pingDb: true });
        if (selected === 'monitor') $('#page-content').replaceChildren(renderServerMonitor(fresh));
      } catch (e) { toast(e.message, true); }
    }, 'primary'),
    button(data.paused ? 'Mở lại nhận lệnh' : 'Tạm dừng bảo trì', async () => {
      try {
        const r = await request('SERVER_TOGGLE_PAUSE');
        toast(r.paused ? 'Đã tạm chặn yêu cầu mới (Admin vẫn thao tác bình thường).' : 'Đã mở lại máy chủ bình thường.');
        await render(false);
      } catch (e) { toast(e.message, true); }
    }, data.paused ? 'primary' : 'danger'),
    button('Xóa log', async () => {
      try {
        await request('SERVER_CLEAR_LOGS');
        toast('Đã xóa nhật ký bộ nhớ Server.');
        await render(false);
      } catch (e) { toast(e.message, true); }
    })
  );
  statusBar.append(meta, actions);
  root.append(statusBar);

  // LAN URLs Callout (click any URL pill to copy for Machine 2 / Phone!)
  const netInfo = node('div', undefined, 'alert-banner info');
  const netWrap = node('div');
  const netTitle = node('div');
  netTitle.innerHTML = `<strong>🌐 Địa chỉ cho Máy 2 / Điện thoại truy cập (cùng Wi-Fi):</strong> <small style="color:var(--muted)">(TCP Socket: <code>${esc(data.tcpEndpoint)}</code> · Cao điểm: <strong>${Number(data.peakConnections || 0)}</strong> kết nối · Bấm vào link để sao chép)</small>`;
  const pillRow = node('div', undefined, 'network-urls');
  const allUrls = [...(data.localUrl ? [data.localUrl] : []), ...(data.lanUrls || [])];
  if (allUrls.length) {
    for (const u of allUrls) {
      const btn = node('button', u, 'network-pill network-pill-btn');
      btn.type = 'button';
      btn.title = 'Bấm để sao chép địa chỉ';
      btn.addEventListener('click', () => {
        navigator.clipboard?.writeText(u).catch(() => {});
        toast('Đã sao chép: ' + u);
      });
      pillRow.append(btn);
    }
  } else {
    pillRow.append(node('span', 'Chế độ tách 2 máy — Web Client kết nối qua TCP ' + data.tcpEndpoint, 'network-pill'));
  }
  netWrap.append(netTitle, pillRow);
  netInfo.append(netWrap);
  root.append(netInfo);

  // 2. KPI Cards (4-column responsive grid)
  const kpiWrap = node('div', undefined, 'kpi-grid');
  const kpis = [
    ['Kết nối TCP / User online', `${data.activePeers || 0} / ${data.authenticatedPeers || 0}`, 'Phiên mở theo thời gian thực'],
    ['Tổng Request đã xử lý', String(data.totalRequests || 0), `Thành công: ${data.successRequests || 0} · Lỗi: ${data.errorRequests || 0}`],
    ['Tỉ lệ thành công', `${data.successRate ?? 100}%`, 'Hiệu suất đáp ứng hệ thống'],
    ['Độ trễ trung bình', `${data.avgLatencyMs || 0} ms`, `Ping MySQL: ${data.dbLatencyMs ?? '—'} ms`]
  ];
  for (const [label, val, sub] of kpis) {
    const card = node('div', undefined, 'panel kpi-card');
    card.append(node('span', label, 'kpi-label'), node('strong', val, 'kpi-value'), node('small', sub, 'kpi-sub'));
    kpiWrap.append(card);
  }
  root.append(kpiWrap);

  // 3. Full-width Connected Peers Card (zero column cramping!)
  const peerCard = node('section', undefined, 'panel monitor-card monitor-section');
  const peerHead = node('div', undefined, 'monitor-card-head');
  const peers = data.peers || [];
  peerHead.append(
    node('h2', `Client & Phiên đang online (${peers.length})`),
    node('small', 'Mọi trình duyệt / Máy 2 / Điện thoại đang kết nối qua TCP Socket', 'kpi-sub')
  );
  peerCard.append(peerHead);
  if (peers.length) {
    const wrap = node('div', undefined, 'table-wrap');
    const t = node('table', undefined, 'mobile-cards');
    const trHead = t.createTHead().insertRow();
    for (const h of ['ID', 'IP nguồn', 'Tài khoản', 'Vai trò', 'Lệnh gần nhất', 'Số lệnh', 'Kết nối lúc', 'Thao tác']) trHead.append(node('th', h));
    const tb = t.createTBody();
    for (const p of peers) {
      const tr = tb.insertRow();
      const cells = [
        ['ID', `#${p.peerId}`],
        ['IP nguồn', p.clientIp],
        ['Tài khoản', p.username],
        ['Vai trò', roleLabels[p.role] || p.role],
        ['Lệnh gần nhất', p.lastAction],
        ['Số lệnh', String(p.requestCount || 0)],
        ['Kết nối lúc', p.connectedAt || '—']
      ];
      for (const [lbl, val] of cells) {
        const td = tr.insertCell();
        td.dataset.label = lbl;
        td.textContent = val;
        if (['IP nguồn', 'Lệnh gần nhất', 'Kết nối lúc'].includes(lbl)) td.className = 'monitor-mono';
      }
      const actTd = tr.insertCell();
      actTd.dataset.label = 'Thao tác';
      actTd.className = 'monitor-act-cell';
      if (p.isSelf) {
        const selfB = node('span', 'Phiên hiện tại', 'badge');
        selfB.dataset.tone = 'success';
        actTd.append(selfB);
      } else {
        actTd.append(button('Ngắt phiên', async () => {
          try {
            await request('SERVER_KICK', { peerId: p.peerId });
            toast(`Đã ngắt kết nối phiên #${p.peerId} (${p.username}).`);
            await render(false);
          } catch (e) { toast(e.message, true); }
        }, 'danger'));
      }
    }
    wrap.append(t);
    peerCard.append(wrap);
  } else {
    peerCard.append(node('p', 'Chưa có phiên nào kết nối.', 'empty'));
  }
  root.append(peerCard);

  // 4. Live SVG Traffic Chart Card (full width, clean aspect ratio, legend included)
  const chartCard = node('section', undefined, 'panel monitor-card monitor-section');
  const chartHead = node('div', undefined, 'monitor-card-head');
  chartHead.append(
    node('h2', 'Biểu đồ lưu lượng Request thời gian thực (12 mốc × 10 giây)'),
    node('small', 'Xanh: Thành công (OK) · Đỏ: Lỗi / Bị chặn', 'kpi-sub')
  );
  chartCard.append(chartHead);
  const series = data.traffic || [];
  const W = 720, H = 195, padL = 34, padR = 16, padB = 30, padT = 20;
  const peak = Math.max(4, ...series.map(b => Number(b.total || 0)));
  const plotW = W - padL - padR, plotH = H - padB - padT;
  const step = series.length ? plotW / series.length : plotW;
  const barW = Math.min(34, Math.max(12, step * 0.48));
  let svg = `<svg class="svg-chart" viewBox="0 0 ${W} ${H}" role="img" aria-label="Biểu đồ lưu lượng Request thời gian thực">`;
  for (let g = 0; g <= 4; g++) {
    const y = padT + plotH * (1 - g / 4);
    svg += `<line x1="${padL}" y1="${y}" x2="${W - padR}" y2="${y}" stroke="var(--line)" stroke-width="1"/>`;
    svg += `<text x="${padL - 6}" y="${y + 4}" text-anchor="end" font-size="10.5" fill="var(--muted)">${Math.round(peak * g / 4)}</text>`;
  }
  series.forEach((b, idx) => {
    const okC = Number(b.ok || 0), errC = Number(b.err || 0), tot = okC + errC;
    const cx = padL + step * idx + step / 2;
    const hOk = (okC / peak) * plotH;
    const hErr = (errC / peak) * plotH;
    if (okC > 0) svg += `<rect x="${cx - barW / 2}" y="${padT + plotH - hOk}" width="${barW}" height="${Math.max(3, hOk)}" rx="5" fill="var(--accent)"><title>${b.label}: ${okC} OK</title></rect>`;
    if (errC > 0) svg += `<rect x="${cx - barW / 2}" y="${padT + plotH - hOk - hErr}" width="${barW}" height="${Math.max(3, hErr)}" rx="5" fill="#c94446"><title>${b.label}: ${errC} lỗi</title></rect>`;
    if (tot > 0) svg += `<text x="${cx}" y="${padT + plotH - hOk - hErr - 5}" text-anchor="middle" font-size="10.5" font-weight="600" fill="var(--ink)">${tot}</text>`;
    svg += `<text x="${cx}" y="${H - 10}" text-anchor="middle" font-size="10" fill="var(--muted)">${esc(String(b.label || '').slice(3, 8))}</text>`;
  });
  svg += '</svg>';
  const chartHost = node('div');
  chartHost.innerHTML = svg;
  chartCard.append(chartHost);
  root.append(chartCard);

  // 5. Full-width Live Request Logs Card
  const logCard = node('section', undefined, 'panel monitor-card monitor-section');
  const logHead = node('div', undefined, 'monitor-card-head');
  const logs = data.logs || [];
  logHead.append(node('h2', `Nhật ký gói tin TCP / API thời gian thực (${logs.length})`));
  const searchInput = node('input', undefined, 'monitor-filter-input');
  searchInput.type = 'search';
  searchInput.id = 'monitor-log-filter';
  searchInput.placeholder = 'Lọc theo IP, tài khoản, action…';
  searchInput.value = monitorLogQuery;
  logHead.append(searchInput);
  logCard.append(logHead);

  const logBodyWrap = node('div', undefined, 'table-wrap');
  const renderLogRows = () => {
    const q = monitorLogQuery.trim().toLowerCase();
    const filtered = q ? logs.filter(l => `${l.clientIp} ${l.username} ${l.role} ${l.action} ${l.code} ${l.detail}`.toLowerCase().includes(q)) : logs;
    if (!filtered.length) {
      logBodyWrap.replaceChildren(node('p', 'Chưa có gói tin phù hợp bộ lọc.', 'empty'));
      return;
    }
    const t = node('table', undefined, 'mobile-cards');
    const trH = t.createTHead().insertRow();
    for (const h of ['Thời gian', 'IP nguồn', 'Tài khoản', 'Action', 'Kết quả', 'ms', 'Chi tiết']) trH.append(node('th', h));
    const tb = t.createTBody();
    for (const l of filtered.slice(0, 60)) {
      const tr = tb.insertRow();
      const cells = [
        ['Thời gian', l.time],
        ['IP nguồn', l.clientIp],
        ['Tài khoản', `${l.username} (${roleLabels[l.role] || l.role})`],
        ['Action', l.action],
        ['Kết quả', l.success ? 'OK' : l.code],
        ['ms', `${l.durationMs} ms`],
        ['Chi tiết', l.detail || '—']
      ];
      for (const [lbl, val] of cells) {
        const td = tr.insertCell();
        td.dataset.label = lbl;
        if (lbl === 'Kết quả') {
          const b = node('span', val, 'badge');
          b.dataset.tone = l.success ? 'success' : 'danger';
          td.append(b);
        } else {
          td.textContent = val;
          if (lbl === 'IP nguồn' || lbl === 'Action' || lbl === 'Thời gian') td.className = 'monitor-mono';
        }
      }
    }
    logBodyWrap.replaceChildren(t);
  };
  searchInput.addEventListener('input', () => {
    monitorLogQuery = searchInput.value;
    renderLogRows();
  });
  renderLogRows();
  logCard.append(logBodyWrap);
  root.append(logCard);

  return root;
}

function exportDashboardCsv() {
  if (!lastStatsResult?.days?.length) { toast('Không có dữ liệu để xuất CSV.', true); return; }
  const headers = ['Ngay', 'Tong_Lich', 'Cho_XN', 'Da_XN', 'Da_Huy', 'Lich_Hoan_Thanh', 'Luot_Kham', 'Xet_Nghiem', 'Doanh_Thu_VND'];
  const lines = [headers.join(',')];
  for (const r of lastStatsResult.days) {
    lines.push([r.activity_date, r.appointment_count, r.pending_count, r.confirmed_count, r.cancelled_count,
      r.completed_appointment_count, r.completed_visit_count, r.lab_order_count, r.paid_revenue || 0].join(','));
  }
  const blob = new Blob(['\uFEFF' + lines.join('\n')], { type: 'text/csv;charset=utf-8' });
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = `clinicbook-thong-ke-${today()}.csv`;
  a.click();
  URL.revokeObjectURL(a.href);
  toast('Đã xuất báo cáo CSV.');
}

function message(text, error = false) {
  const box = $('#message');
  box.textContent = text;
  box.className = error ? 'error' : 'status-message';
  box.hidden = !text;
}

function makeAction(spec, primary = false) {
  return button(spec.label, () => runAction(spec), primary ? 'primary' : spec.danger ? 'danger' : '');
}

// ================= RICH MODALS (QR, PRESCRIPTION, INVOICE, HISTORY, REVIEW, PRINT LAB) =================
function openQrTicket(row) {
  richTitle.textContent = 'Phiếu khám điện tử (QR Check-in)';
  const qrPayload = `CLINICBOOK|${row.code}|${row.appointment_date}|${row.start_time}`;
  const patientLabel = esc(row.patient_name);
  richBody.innerHTML = `
    <div class="doc-sheet">
      <div class="doc-sheet-head">
        <div>
          <h3>${esc(lookups.settings?.clinic_name || 'Phòng khám Đa khoa ClinicBook')}</h3>
          <small>${esc(lookups.settings?.clinic_address || '')}</small>
        </div>
        <span class="badge" data-tone="success">${esc(statusLabels[row.status] || row.status)}</span>
      </div>
      <div class="qr-ticket-box">
        <div class="qr-frame">${makeQrSvg(qrPayload, 168)}<small>${esc(row.code)}</small></div>
        <div class="doc-sheet-grid">
          <div><small>Bệnh nhân</small><br><strong>${patientLabel}</strong></div>
          <div><small>Chuyên khoa</small><br><strong>${esc(row.specialty_name)}</strong></div>
          <div><small>Bác sĩ phụ trách</small><br><strong>${esc(row.doctor_name)}</strong></div>
          <div><small>Phòng khám</small><br><strong>${esc(row.room_name)}</strong></div>
          <div><small>Ngày khám</small><br><strong>${esc(format(row.appointment_date, 'date'))}</strong></div>
          <div><small>Khung giờ</small><br><strong>${esc(format(row.start_time, 'time'))} – ${esc(format(row.end_time, 'time'))}</strong></div>
          <div class="wide"><small>Lý do khám</small><br>${esc(row.reason || '—')}</div>
        </div>
      </div>
    </div>
    <div class="dialog-actions no-print">
      <button type="button" id="qr-print" class="primary">In phiếu khám</button>
      <button type="button" id="qr-close">Đóng</button>
    </div>`;
  richBody.querySelector('#qr-print').addEventListener('click', () => window.print());
  richBody.querySelector('#qr-close').addEventListener('click', () => richDialog.close());
  richDialog.showModal();
}

async function openInvoiceModal(invoiceId) {
  richTitle.textContent = 'Hóa đơn viện phí & Thanh toán';
  richBody.replaceChildren(skeletonPanel());
  richDialog.showModal();
  try {
    const data = await request('INVOICE_DETAIL', { id: invoiceId });
    const inv = data.invoice, cl = data.clinic || {};
    const canPay = ['ADMIN', 'RECEPTIONIST'].includes(user.role) && inv.status === 'UNPAID';
    const bankCode = cl.bank_code || 'VCB';
    const bankAcc = cl.bank_account || '0123456789';
    const bankOwner = cl.bank_owner || 'CLINICBOOK';
    const addInfo = encodeURIComponent(`TT ${inv.code} ${inv.patient_code}`);
    const qrUrl = `https://img.vietqr.io/image/${bankCode}-${bankAcc}-compact2.png?amount=${inv.total_amount}&addInfo=${addInfo}&accountName=${encodeURIComponent(bankOwner)}`;
    const fallbackQr = makeQrSvg(`VIETQR|${bankCode}|${bankAcc}|${inv.total_amount}|${inv.code}`, 176);

    const labRows = (data.labs || []).map(l => `<tr><td>Xét nghiệm: ${esc(l.name)}</td><td>1</td><td>${money(l.price)}</td></tr>`).join('');
    const medRows = (data.medicines || []).map(m => `<tr><td>Thuốc: ${esc(m.name)} (${esc(m.unit)})</td><td>${Number(m.quantity)}</td><td>${money(m.subtotal)}</td></tr>`).join('');

    richBody.innerHTML = `
      <div class="doc-sheet">
        <div class="doc-sheet-head">
          <div>
            <h3>${esc(cl.clinic_name || 'Phòng khám Đa khoa ClinicBook')}</h3>
            <small>${esc(cl.clinic_address || '')} · Hotline: ${esc(cl.clinic_phone || '')}</small>
          </div>
          <div style="text-align:right">
            <strong>HÓA ĐƠN ${esc(inv.code)}</strong><br>
            <span class="badge" data-tone="${inv.status === 'PAID' ? 'success' : inv.status === 'UNPAID' ? 'warning' : 'danger'}">${esc(statusLabels[inv.status])}</span>
          </div>
        </div>
        <div class="doc-sheet-grid">
          <div><small>Bệnh nhân</small><br><strong>${esc(inv.patient_name)} (${esc(inv.patient_code)})</strong></div>
          <div><small>Mã lịch khám</small><br><strong>${esc(inv.appointment_code)} (${esc(format(inv.appointment_date, 'date'))})</strong></div>
          <div><small>Bác sĩ khám</small><br><strong>${esc(inv.doctor_degree || '')} ${esc(inv.doctor_name)}</strong></div>
          <div><small>Phương thức</small><br><strong>${esc(paymentLabels[inv.payment_method] || inv.payment_method)}</strong></div>
        </div>
        <table>
          <thead><tr><th>Hạng mục dịch vụ</th><th>SL</th><th>Thành tiền</th></tr></thead>
          <tbody>
            <tr><td>Phí khám chuyên khoa (${esc(inv.specialty_name)})</td><td>1</td><td>${money(inv.consultation_fee)}</td></tr>
            ${labRows}${medRows}
            <tr><td colspan="2"><strong>TỔNG CỘNG THANH TOÁN</strong></td><td><strong>${money(inv.total_amount)}</strong></td></tr>
          </tbody>
        </table>
        ${inv.status === 'UNPAID' ? `
          <div class="vietqr-box">
            <div id="vietqr-slot"><img class="vietqr-img" src="${qrUrl}" alt="Mã chuyển khoản VietQR"></div>
            <div>
              <strong>Quét mã VietQR để chuyển khoản nhanh</strong>
              <p style="margin:.4rem 0;font-size:.88rem;color:var(--muted)">
                Ngân hàng: <strong>${esc(bankCode)}</strong><br>
                Số tài khoản: <strong>${esc(bankAcc)}</strong><br>
                Chủ tài khoản: <strong>${esc(bankOwner)}</strong><br>
                Số tiền: <strong>${money(inv.total_amount)}</strong><br>
                Nội dung CK: <strong>TT ${esc(inv.code)} ${esc(inv.patient_code)}</strong>
              </p>
              ${canPay ? `
                <form id="pay-invoice-form" class="form-grid no-print" style="margin-top:.7rem">
                  <label>Phương thức thu<select name="paymentMethod">
                    <option value="BANK_QR">Chuyển khoản VietQR</option>
                    <option value="CASH">Tiền mặt</option>
                    <option value="CARD">Thẻ POS</option>
                    <option value="INSURANCE">BHYT / Bảo hiểm</option>
                  </select></label>
                  <label>Ghi chú<input name="notes" maxlength="500" placeholder="Đã nhận đủ…"></label>
                  <div class="wide"><button type="submit" class="primary">Xác nhận đã thu tiền</button></div>
                </form>` : ''}
            </div>
          </div>` : `<p style="margin-top:.8rem;font-size:.88rem;color:var(--muted)">Thanh toán lúc: ${esc(format(inv.paid_at, 'datetime'))} · Ghi chú: ${esc(inv.notes || '—')}</p>`}
      </div>
      <div class="dialog-actions no-print">
        <button type="button" id="inv-print">In hóa đơn</button>
        <button type="button" id="inv-close">Đóng</button>
      </div>`;

    const img = richBody.querySelector('.vietqr-img');
    if (img) img.addEventListener('error', () => { richBody.querySelector('#vietqr-slot').innerHTML = `<div class="qr-frame">${fallbackQr}<small>VietQR ${bankCode}</small></div>`; });
    richBody.querySelector('#inv-print').addEventListener('click', () => window.print());
    richBody.querySelector('#inv-close').addEventListener('click', () => richDialog.close());
    const payForm = richBody.querySelector('#pay-invoice-form');
    if (payForm) {
      payForm.addEventListener('submit', async e => {
        e.preventDefault();
        const vals = Object.fromEntries(new FormData(payForm));
        try {
          await request('INVOICE_PAY', { id: inv.id, ...vals });
          toast('Đã xác nhận thanh toán hóa đơn ' + inv.code);
          await openInvoiceModal(inv.id);
          await render(false);
        } catch (err) { toast(err.message, true); }
      });
    }
  } catch (err) {
    richBody.replaceChildren(node('p', err.message, 'error'));
  }
}

async function openPrescriptionModal(visitRow) {
  richTitle.textContent = user.role === 'DOCTOR' ? 'Kê & In Đơn thuốc điện tử' : 'Đơn thuốc & Kết quả khám';
  richBody.replaceChildren(skeletonPanel());
  richDialog.showModal();
  try {
    if (user.role === 'DOCTOR' && !lookups.medicines) await getLookups();
    const data = await request('PRESCRIPTION_GET', { visitId: visitRow.id });
    const v = data.visit, cl = data.clinic || {}, items = data.items || [];
    const invoiceLocked = ['PAID', 'REFUNDED'].includes(visitRow.invoice_status);
    const isDoc = user.role === 'DOCTOR' && !invoiceLocked;

    const renderViewSheet = () => {
      const rowsHtml = items.length
        ? items.map((it, idx) => `<tr><td>${idx + 1}</td><td><strong>${esc(it.medicine_name)}</strong><br><small>${esc(it.dosage)}</small></td><td>${Number(it.quantity)} ${esc(it.unit)}</td><td>${money(it.quantity * it.unit_price)}</td></tr>`).join('')
        : '<tr><td colspan="4">Chưa có thuốc nào trong đơn.</td></tr>';
      return `
        <div class="doc-sheet">
          <div class="doc-sheet-head">
            <div><h3>${esc(cl.clinic_name || 'Phòng khám Đa khoa ClinicBook')}</h3><small>${esc(cl.clinic_address || '')} · ${esc(cl.clinic_phone || '')}</small></div>
            <div style="text-align:right"><strong>ĐƠN THUỐC ĐIỆN TỬ</strong><br><small>Mã lịch: ${esc(v.appointment_code)}</small></div>
          </div>
          <div class="doc-sheet-grid">
            <div><small>${v.relative_name ? `Người được khám (${esc(v.relative_relationship || 'Người thân')})` : 'Bệnh nhân'}</small><br><strong>${v.relative_name ? `${esc(v.relative_name)} · Đặt bởi: ${esc(v.patient_name)}` : `${esc(v.patient_name)} (${esc(v.patient_code)})`}</strong></div>
            <div><small>Ngày sinh</small><br><strong>${esc(format(v.relative_name ? v.relative_dob : v.date_of_birth, 'date'))}</strong></div>
            <div><small>Bác sĩ điều trị</small><br><strong>${esc(v.doctor_degree || '')} ${esc(v.doctor_name)} (${esc(v.specialty_name)})</strong></div>
            <div><small>Chẩn đoán (ICD-10)</small><br><strong>${esc(v.diagnosis || '—')} ${v.icd_code ? `(${esc(v.icd_code)})` : ''}</strong></div>
          </div>
          <table>
            <thead><tr><th>#</th><th>Tên thuốc &amp; Cách dùng</th><th>Số lượng</th><th>Tạm tính</th></tr></thead>
            <tbody>${rowsHtml}</tbody>
          </table>
          <p style="margin-top:.8rem;font-size:.9rem"><strong>Lời dặn bác sĩ:</strong> ${esc(data.prescription?.notes || v.notes || '—')}</p>
          ${v.follow_up_date ? `<p style="margin-top:.35rem;font-size:.9rem"><strong>Ngày hẹn tái khám:</strong> ${esc(format(v.follow_up_date, 'date'))}</p>` : ''}
        </div>
        ${user.role === 'DOCTOR' && invoiceLocked ? '<p class="status-message no-print" style="margin-top:.8rem">Hóa đơn lượt khám này đã thanh toán — đơn thuốc đang ở chế độ chỉ xem &amp; in.</p>' : ''}`;
    };

    richBody.innerHTML = renderViewSheet();
    if (isDoc) {
      const editorBox = node('form', undefined, 'panel gemini-setup no-print');
      editorBox.style.marginTop = '1rem';
      editorBox.innerHTML = `<h3 style="margin-bottom:.7rem">Soạn / Cập nhật đơn thuốc</h3><div id="presc-rows"></div>
        <button type="button" id="presc-add" style="margin:.4rem 0 .8rem">+ Thêm thuốc</button>
        <label class="wide">Lời dặn dùng thuốc<textarea name="notes" maxlength="500">${data.prescription?.notes || ''}</textarea></label>
        <div class="dialog-actions"><button type="submit" class="primary">Lưu đơn thuốc</button></div>`;
      const rowsHost = editorBox.querySelector('#presc-rows');
      const meds = lookups.medicines || [];
      function addMedRow(initial = {}) {
        const row = node('div', undefined, 'presc-row');
        const sel = node('select');
        sel.add(new Option('-- Chọn thuốc từ kho --', ''));
        for (const m of meds) sel.add(new Option(`${m.name} (${money(m.unit_price)}/${m.unit})`, m.id));
        if (initial.medicine_id) sel.value = String(initial.medicine_id);
        const qty = node('input');
        qty.type = 'number'; qty.min = '1'; qty.max = '1000'; qty.value = initial.quantity || 10; qty.placeholder = 'SL';
        const dosage = node('input');
        dosage.type = 'text'; dosage.value = initial.dosage || ''; dosage.placeholder = 'Cách dùng (VD: 1 viên x 2 lần/ngày)'; dosage.required = true;
        sel.addEventListener('change', () => {
          const found = meds.find(m => String(m.id) === sel.value);
          if (found && !dosage.value) dosage.value = found.default_dosage || 'Uống theo chỉ định bác sĩ';
        });
        const del = button('×', () => row.remove(), 'danger');
        row.append(sel, qty, dosage, del);
        rowsHost.append(row);
      }
      if (items.length) items.forEach(addMedRow); else addMedRow();
      editorBox.querySelector('#presc-add').addEventListener('click', () => addMedRow());
      editorBox.addEventListener('submit', async e => {
        e.preventDefault();
        const payloadItems = [...rowsHost.querySelectorAll('.presc-row')].map(r => {
          const [sel, qty, dosage] = r.querySelectorAll('select,input');
          return { medicineId: sel.value ? Number(sel.value) : null, quantity: Number(qty.value || 1), dosage: dosage.value.trim() };
        }).filter(it => it.medicineId && it.dosage);
        if (!payloadItems.length) { toast('Hãy chọn ít nhất 1 thuốc từ kho.', true); return; }
        try {
          await request('PRESCRIPTION_SAVE', {
            visitId: visitRow.id,
            notes: editorBox.elements.notes.value.trim(),
            items: payloadItems
          });
          toast('Đã lưu đơn thuốc điện tử.');
          await openPrescriptionModal(visitRow);
          await render(false);
        } catch (err) { toast(err.message, true); }
      });
      richBody.append(editorBox);
    }
    const foot = node('div', undefined, 'dialog-actions no-print');
    foot.append(button('In đơn thuốc', () => window.print(), 'primary'), button('Đóng', () => richDialog.close()));
    richBody.append(foot);
  } catch (err) {
    richBody.replaceChildren(node('p', err.message, 'error'));
  }
}

async function openPatientHistory(patientId) {
  richTitle.textContent = 'Bệnh sử & Kết quả Cận lâm sàng';
  richBody.replaceChildren(skeletonPanel());
  richDialog.showModal();
  try {
    const data = await request('PATIENT_HISTORY', { patientId });
    const p = data.patient;
    const visitHtml = (data.visits || []).length
      ? data.visits.map(v => `<div class="history-item"><strong>${esc(format(v.appointment_date, 'date'))} · ${esc(v.specialty_name)} (BS. ${esc(v.doctor_name)})</strong><br>Chẩn đoán: <strong>${esc(v.diagnosis || '—')}</strong> ${v.icd_code ? `(${esc(v.icd_code)})` : ''}<br>Nội dung: ${esc(v.examination_content || '—')}<br><small>Ghi chú: ${esc(v.notes || '—')}</small></div>`).join('')
      : '<p class="empty">Chưa có lượt khám trước đây.</p>';
    const labHtml = (data.labs || []).length
      ? data.labs.map(l => `<div class="history-item"><strong>${esc(l.lab_test_name)}</strong> (${esc(statusLabels[l.status])}) · ${esc(format(l.created_at, 'datetime'))}<br>Kết quả: ${esc(l.result_text || 'Đang chờ')} <small>(Tham chiếu: ${esc(l.reference_range || '—')})</small></div>`).join('')
      : '<p class="empty">Chưa có kết quả xét nghiệm.</p>';
    const intakeHtml = (data.intakes || []).length
      ? data.intakes.map(i => `<div class="history-item"><strong>${esc(format(i.appointment_date, 'date'))} (${esc(i.appointment_code)})</strong><br>Triệu chứng: ${esc(i.symptoms)}<br>Dị ứng: <strong>${esc(i.allergies || 'Không ghi nhận')}</strong> · Thuốc đang dùng: ${esc(i.medications || 'Không')}</div>`).join('')
      : '<p class="empty">Chưa có phiếu tự khai.</p>';
    richBody.innerHTML = `
      <div class="doc-sheet-grid" style="background:var(--sage-soft);padding:.8rem;border-radius:10px;margin-bottom:1rem">
        <div><small>Bệnh nhân</small><br><strong>${esc(p.full_name)} (${esc(p.code)})</strong></div>
        <div><small>Ngày sinh / SĐT</small><br><strong>${esc(format(p.date_of_birth, 'date'))} · ${esc(p.phone || '—')}</strong></div>
      </div>
      <div class="history-block"><h3>Phiếu tự khai &amp; Dị ứng gần đây</h3>${intakeHtml}</div>
      <div class="history-block"><h3>Lịch sử lượt khám</h3>${visitHtml}</div>
      <div class="history-block"><h3>Kết quả xét nghiệm</h3>${labHtml}</div>
      <div class="dialog-actions"><button type="button" id="hist-close">Đóng</button></div>`;
    richBody.querySelector('#hist-close').addEventListener('click', () => richDialog.close());
  } catch (err) {
    richBody.replaceChildren(node('p', err.message, 'error'));
  }
}

function openReviewModal(apptRow) {
  richTitle.textContent = `Đánh giá Bác sĩ ${apptRow.doctor_name}`;
  let rating = 5;
  richBody.innerHTML = `
    <p style="color:var(--muted);margin-bottom:.6rem">Đánh giá chất lượng khám cho lịch <strong>${apptRow.code}</strong> (${format(apptRow.appointment_date, 'date')}).</p>
    <div class="star-picker" id="star-picker">${[1, 2, 3, 4, 5].map(n => `<button type="button" class="star-btn active" data-star="${n}">★</button>`).join('')}</div>
    <form id="review-form" class="form-grid">
      <label class="wide">Nhận xét của bạn<textarea name="comment" maxlength="500" placeholder="Bác sĩ tư vấn có dễ hiểu, tận tình và đúng giờ không?"></textarea></label>
      <div class="dialog-actions wide"><button type="button" id="rv-cancel">Hủy</button><button type="submit" class="primary">Gửi đánh giá</button></div>
    </form>`;
  const stars = [...richBody.querySelectorAll('[data-star]')];
  stars.forEach(btn => btn.addEventListener('click', () => {
    rating = Number(btn.dataset.star);
    stars.forEach(s => s.classList.toggle('active', Number(s.dataset.star) <= rating));
  }));
  richBody.querySelector('#rv-cancel').addEventListener('click', () => richDialog.close());
  richBody.querySelector('#review-form').addEventListener('submit', async e => {
    e.preventDefault();
    const comment = e.currentTarget.elements.comment.value.trim();
    try {
      await request('REVIEW_CREATE', { appointmentId: apptRow.id, rating, comment });
      richDialog.close();
      toast('Cảm ơn bạn đã gửi đánh giá!');
      await render(false);
    } catch (err) { toast(err.message, true); }
  });
  richDialog.showModal();
}

function openPrintLabModal(row) {
  richTitle.textContent = 'Phiếu Kết quả Xét nghiệm';
  richBody.innerHTML = `
    <div class="doc-sheet">
      <div class="doc-sheet-head">
        <div><h3>${esc(lookups.settings?.clinic_name || 'Phòng khám Đa khoa ClinicBook')}</h3><small>Khoa Xét nghiệm – Cận lâm sàng</small></div>
        <span class="badge" data-tone="success">Đã có kết quả</span>
      </div>
      <div class="doc-sheet-grid">
        <div><small>Bệnh nhân</small><br><strong>${esc(row.patient_name)}</strong></div>
        <div><small>Bác sĩ chỉ định</small><br><strong>${esc(row.doctor_name || '—')}</strong></div>
        <div><small>Loại xét nghiệm</small><br><strong>${esc(row.lab_test_name)}</strong></div>
        <div><small>Thời gian trả kết quả</small><br><strong>${esc(format(row.reported_at, 'datetime'))}</strong></div>
        <div><small>Đơn vị</small><br>${esc(row.unit || '—')}</div>
        <div><small>Khoảng tham chiếu</small><br>${esc(row.reference_range || '—')}</div>
        <div class="wide"><small>Kết quả chi tiết</small><p style="margin-top:.35rem;padding:.75rem;background:var(--sage-soft);border-radius:8px;white-space:pre-wrap">${esc(row.result_text || '—')}</p></div>
      </div>
    </div>
    <div class="dialog-actions no-print">
      <button type="button" id="lab-print" class="primary">In kết quả</button>
      <button type="button" id="lab-close">Đóng</button>
    </div>`;
  richBody.querySelector('#lab-print').addEventListener('click', () => window.print());
  richBody.querySelector('#lab-close').addEventListener('click', () => richDialog.close());
  richDialog.showModal();
}

// ================= ACTION DISPATCHER =================
async function runAction(spec) {
  if (spec.navigate) { openPage(spec.navigate, spec.query); return; }
  if (spec.openTv) { showTv(); return; }
  if (spec.exportCsv) { exportDashboardCsv(); return; }
  if (spec.intakeId) { await openIntake(spec.intakeId); return; }
  if (spec.qrAppointment) { openQrTicket(spec.qrAppointment); return; }
  if (spec.invoiceId) { await openInvoiceModal(spec.invoiceId); return; }
  if (spec.prescriptionVisit) { await openPrescriptionModal(spec.prescriptionVisit); return; }
  if (spec.historyPatientId) { await openPatientHistory(spec.historyPatientId); return; }
  if (spec.reviewAppointment) { openReviewModal(spec.reviewAppointment); return; }
  if (spec.printLab) { openPrintLabModal(spec.printLab); return; }
  try {
    if (spec.fields?.some(field => field.source || field.profileFilter)) await getLookups();
    if (!user || dialog.open) return;
    dialogAction = spec;
    $('#editor-title').textContent = spec.label;
    const fields = $('#editor-fields'), submit = $('#editor-submit'), cancel = $('#editor-cancel');
    fields.replaceChildren();
    $('#editor-error').hidden = true;
    submit.disabled = false;
    submit.hidden = !!spec.detail;
    submit.textContent = spec.prompt ? 'Xác nhận' : 'Lưu';
    cancel.textContent = spec.detail ? 'Đóng' : 'Quay lại';
    if (spec.detail) {
      for (const [label, value] of spec.detail) {
        const item = node('div', undefined, 'wide');
        item.append(node('strong', label), node('p', format(value)));
        fields.append(item);
      }
    } else if (spec.prompt) fields.append(node('p', spec.prompt, 'wide'));
    else {
      for (const field of spec.fields) fields.append(control(field, spec.values[field.name]));
      if (spec.fields.some(field => field.doctorFilter)) {
        const specialty = editor.elements.specialtyId, docSel = editor.elements.doctorId;
        const sync = keep => {
          const list = (lookups.doctors || []).filter(d => String(d.specialty_id) === specialty.value);
          choices(docSel, lookupOptions(list), keep ? spec.values.doctorId : null, true);
        };
        specialty.addEventListener('change', () => sync(false));
        sync(true);
        if (editor.elements.date && editor.elements.startTime) {
          showSlotPicker(fields, spec.fixed?.id || null);
        }
      }
      if (spec.fields.some(field => field.profileFilter)) {
        const role = editor.elements.role, profile = editor.elements.profileId;
        const sync = keep => {
          const source = { DOCTOR: 'doctors', PATIENT: 'patients' }[role.value];
          profile.disabled = !source; profile.required = !!source;
          choices(profile, lookupOptions(lookups[source] || []), keep ? spec.values.profileId : null, !!source);
          profile.parentElement.hidden = !source;
        };
        role.addEventListener('change', () => sync(false));
        sync(true);
      }
    }
    dialog.showModal();
  } catch (err) { toast(err.message, true); }
}

// ================= INTERACTIVE 30-MIN TIME SLOT PICKER =================
function showSlotPicker(fields, excludeAppointmentId) {
  const docSel = editor.elements.doctorId, dayInput = editor.elements.date;
  const roomSel = editor.elements.roomId, startInput = editor.elements.startTime, endInput = editor.elements.endTime;
  const box = node('div', undefined, 'wide slot-picker');
  box.setAttribute('role', 'status');
  let latest = 0;

  async function load() {
    const ticket = ++latest;
    if (!docSel.value || !dayInput.value) {
      box.textContent = 'Chọn Chuyên khoa, Bác sĩ và Ngày khám để hiển thị khung giờ trống 30 phút.';
      return;
    }
    box.textContent = 'Đang tải khung giờ trống…';
    try {
      const payload = { doctorId: docSel.value, date: dayInput.value };
      if (excludeAppointmentId) payload.excludeAppointmentId = excludeAppointmentId;
      if (editor.elements.patientId?.value) payload.patientId = editor.elements.patientId.value;
      const slots = await request('AVAILABLE_SLOTS', payload);
      if (ticket !== latest || !box.isConnected) return;
      if (!slots.length) {
        box.textContent = 'Bác sĩ không có ca làm việc vào ngày này. Hãy chọn ngày khác hoặc xem mục Lịch làm việc.';
        roomSel.value = ''; startInput.value = ''; endInput.value = '';
        return;
      }
      const openSlots = slots.filter(s => s.available);
      const openCount = openSlots.length;
      const head = node('div', undefined, 'slot-picker-head');
      head.append(node('span', `Khung giờ khám (${openCount}/${slots.length} còn trống)`), node('small', openCount ? 'Bấm chọn 1 khung giờ' : 'Hãy đổi sang ngày tiếp theo'));
      const wrap = node('div', undefined, 'slot-chip-row');
      const summary = node('div', '', 'slot-chosen-summary');
      const chips = [];
      let matched = false;
      const selectSlot = (sl, chipEl) => {
        chips.forEach(c => c.classList.remove('selected'));
        chipEl.classList.add('selected');
        roomSel.value = String(sl.roomId);
        startInput.value = sl.startTime;
        endInput.value = sl.endTime;
        summary.textContent = `Đã chọn: ${sl.startTime}–${sl.endTime} · ${sl.roomName} (${sl.roomCode})`;
        summary.hidden = false;
      };
      for (const sl of slots) {
        const suffix = sl.reason === 'PATIENT_CONFLICT' ? ' · Trùng lịch' : '';
        const chip = node('button', `${sl.startTime}–${sl.endTime} (${sl.roomCode})${suffix}`, 'slot-chip ' + (sl.available ? 'open' : 'booked'));
        chip.type = 'button';
        chip.disabled = !sl.available;
        if (sl.reason === 'PATIENT_CONFLICT') chip.title = 'Bệnh nhân đã có lịch khám khác trùng khung giờ này.';
        if (sl.available && startInput.value?.slice(0, 5) === sl.startTime && String(roomSel.value) === String(sl.roomId)) {
          chip.classList.add('selected');
          summary.textContent = `Đã chọn: ${sl.startTime}–${sl.endTime} · ${sl.roomName} (${sl.roomCode})`;
          matched = true;
        }
        chip.addEventListener('click', () => selectSlot(sl, chip));
        chips.push(chip);
        wrap.append(chip);
      }
      if (!matched) {
        roomSel.value = ''; startInput.value = ''; endInput.value = '';
        summary.textContent = openCount ? 'Chưa chọn khung giờ — vui lòng bấm một khung giờ còn trống bên trên.' : 'Ngày này đã qua giờ làm hoặc kín lịch. Vui lòng đổi Ngày khám sang ngày kế tiếp.';
      }
      box.replaceChildren(head, wrap, summary);
    } catch {
      if (ticket === latest && box.isConnected) box.textContent = 'Chưa tải được khung giờ trống.';
    }
  }
  fields.append(box);
  docSel.addEventListener('change', load);
  dayInput.addEventListener('change', load);
  editor.elements.specialtyId.addEventListener('change', load);
  if (editor.elements.patientId) editor.elements.patientId.addEventListener('change', load);
  load();
}

// ================= FORM SUBMIT =================
editor.addEventListener('submit', async event => {
  event.preventDefault();
  const spec = dialogAction;
  if (!spec?.action) return;
  const submit = $('#editor-submit'), error = $('#editor-error');
  const formObj = Object.fromEntries(new FormData(editor));
  if (['APPOINTMENT_CREATE', 'APPOINTMENT_RESCHEDULE'].includes(spec.action) && (!formObj.roomId || !formObj.startTime || !formObj.endTime)) {
    error.textContent = 'Vui lòng bấm chọn một khung giờ trống 30 phút trước khi lưu lịch khám.';
    error.hidden = false;
    return;
  }
  submit.disabled = true; error.hidden = true;
  try {
    const res = await request(spec.action, { ...formObj, ...spec.fixed });
    if (dialog.open) dialog.close();
    if (spec.action === 'SCHEDULE_BULK_CREATE') {
      toast(`Đã tạo ${res.created} ca làm mới (bỏ qua ${res.skipped} ca trùng).`);
    } else if (spec.action === 'WALKIN_CREATE') {
      toast(`Tiếp đón Walk-in thành công · Mã ${res.code} · STT #${res.ticketNumber}`);
    } else if (spec.action === 'SETTINGS_SAVE') {
      toast('Đã lưu cài đặt hệ thống (hiệu lực ngay).');
      floatingChat?.refreshStatus();
      inlineChat?.refreshStatus();
    } else if (spec.action === 'VISIT_START') {
      toast('Đã bắt đầu lượt khám. Chuyển sang hồ sơ khám bệnh…');
      openPage('visits');
      loadNotifications();
      return;
    } else {
      toast('Đã cập nhật dữ liệu thành công.');
    }
    await render(false);
    loadNotifications();
  } catch (err) {
    error.textContent = err.message;
    error.hidden = false;
  } finally { submit.disabled = false; }
});

// ================= PRE-VISIT INTAKE (UNIFIED LIVE AI) =================
const intakeLabels = { symptoms: 'Triệu chứng hoặc lý do khám', onset: 'Thời điểm bắt đầu', medications: 'Thuốc đang dùng', allergies: 'Dị ứng đã biết' };
function intakeNotice(text = '', error = false) {
  const box = $('#intake-message');
  box.textContent = text;
  box.className = error ? 'error' : 'status-message';
  box.hidden = !text;
}
function showIntakeFields(element, fields, emptyLabel) {
  element.replaceChildren();
  for (const [key, label] of Object.entries(intakeLabels)) element.append(node('dt', label), node('dd', fields[key] || emptyLabel));
}

async function openIntake(id) {
  const current = { id, version: 0 };
  intakeSession = current;
  intakeForm.reset();
  $('#intake-consent').hidden = false;
  intakeForm.querySelector('[type="submit"]').disabled = false;
  intakeForm.hidden = true; $('#intake-review').hidden = true; $('#intake-ai').hidden = true;
  $('#intake-draft').replaceChildren(); $('#intake-generate').disabled = false;
  intakeNotice('Đang tải phiếu…');
  if (!intakeDialog.open) intakeDialog.showModal();
  try {
    const result = await request('INTAKE_GET', { appointmentId: id });
    if (intakeSession !== current || !intakeDialog.open) return;
    const form = result.form;
    intakeNotice();
    if (result.editable) {
      current.version = form?.revision ?? 0;
      const flds = form?.fields;
      for (const key of Object.keys(intakeLabels)) intakeForm.elements[key].value = flds?.[key] || '';
      intakeForm.elements.aiConsent.checked = !!form?.aiConsent;
      intakeForm.hidden = false;
      return;
    }
    if (!form) { intakeNotice('Chưa có phiếu trước buổi khám.'); return; }
    showIntakeFields($('#intake-source'), form.fields, 'Chưa khai báo');
    $('#intake-review').hidden = false;
    if (user?.role === 'DOCTOR') {
      $('#intake-ai').hidden = !result.aiConfigured || !form.aiConsent;
      if (!form.aiConsent) intakeNotice('Bệnh nhân chưa đồng ý dùng Trợ lý AI tóm tắt cho phiếu này.');
      else if (!result.aiConfigured) intakeNotice('Phòng khám chưa cấu hình API Key AI (Gemini/OpenAI).');
    }
  } catch (err) {
    if (intakeSession === current && intakeDialog.open) intakeNotice(err.message, true);
  }
}
$('#intake-close').addEventListener('click', () => intakeDialog.close());
intakeDialog.addEventListener('close', () => { intakeSession = null; });
intakeForm.addEventListener('submit', async event => {
  event.preventDefault();
  const current = intakeSession, submit = intakeForm.querySelector('button[type="submit"]');
  if (!current || submit.disabled) return;
  const flds = Object.fromEntries(new FormData(intakeForm));
  submit.disabled = true; intakeNotice('Đang lưu phiếu…');
  try {
    await request('INTAKE_SAVE', { ...flds, appointmentId: current.id, version: current.version, aiConsent: intakeForm.elements.aiConsent.checked });
    if (intakeSession === current && intakeDialog.open) { current.version++; intakeNotice('Đã lưu phiếu cho buổi khám.'); toast('Đã lưu phiếu trước khám.'); }
  } catch (err) {
    if (intakeSession === current && intakeDialog.open) intakeNotice(err.message, true);
  } finally { if (intakeSession === current) submit.disabled = false; }
});
$('#intake-generate').addEventListener('click', async event => {
  const current = intakeSession, trigger = event.currentTarget;
  if (!current) return;
  trigger.disabled = true; $('#intake-draft').replaceChildren(); intakeNotice('Đang tạo bản nháp…');
  try {
    const draft = await request('INTAKE_SUMMARIZE', { appointmentId: current.id });
    if (intakeSession !== current || !intakeDialog.open) return;
    showIntakeFields($('#intake-draft'), draft.excerpts, 'Không có trích dẫn');
    const missing = draft.missing.map(k => intakeLabels[k]);
    intakeNotice(missing.length ? 'Chưa khai báo: ' + missing.join(', ') : 'Đã tạo bản nháp.');
  } catch (err) {
    if (intakeSession === current && intakeDialog.open) intakeNotice(err.message, true);
  } finally { if (intakeSession === current) trigger.disabled = false; }
});

// ================= FORM CONTROLS =================
const lookupOptions = entries => entries.map(row => ({ value: row.id, label: [row.code, row.name].filter(Boolean).join(' · ') }));
function choices(select, options, value, required, emptyLabel = null) {
  select.replaceChildren();
  select.add(new Option(emptyLabel || (required ? 'Chọn…' : 'Tất cả'), ''));
  for (const option of options) select.add(new Option(option.label, option.value));
  if (value != null && options.some(o => String(o.value) === String(value))) select.value = String(value);
}
function control(field, value) {
  if (field.type === 'hidden') {
    const hiddenEl = node('input');
    hiddenEl.type = 'hidden';
    hiddenEl.name = field.name;
    if (value != null) hiddenEl.value = value;
    return hiddenEl;
  }
  const label = node('label', field.label, field.wide ? 'wide' : '');
  const el = node(field.type === 'select' ? 'select' : field.type === 'textarea' ? 'textarea' : 'input');
  el.name = field.name;
  el.required = !!field.required;
  if (field.type === 'select') choices(el, field.options || lookupOptions(lookups[field.source] || []), value, field.required, field.emptyLabel || null);
  else {
    if (el.tagName === 'INPUT') el.type = field.type;
    if (field.max != null) { if (field.type === 'number') el.max = field.max; else el.maxLength = field.max; }
    if (field.min != null) { if (field.type === 'number') el.min = field.min; else el.minLength = field.min; }
    if (field.type === 'password') el.autocomplete = 'new-password';
    if (value != null) el.value = value;
  }
  label.append(el);
  return label;
}

// ================= REALTIME POLLING =================
async function poll() {
  if (!user || polling) return;
  const current = user;
  polling = true;
  try {
    const response = await fetch('/api/revision', { headers: tabHeaders() });
    if (current !== user) return;
    if (response.status === 401) { setTabToken(''); showLogin('Phiên hết hiệu lực. Vui lòng đăng nhập lại.'); return; }
    if (!response.ok) return;
    const next = (await response.json()).revision;
    if (next !== revision) {
      revision = next;
      refreshTarget = true;
      loadNotifications();
    }
    if (selected === 'monitor' && !document.activeElement?.matches('#monitor-log-filter')) {
      refreshTarget = true;
    }
    if (refreshTarget && !refreshing && !dialog.open && !intakeDialog.open && !richDialog.open) {
      refreshing = true; refreshTarget = false;
      try { await render(false); } finally { refreshing = false; }
    }
  } catch {
  } finally { polling = false; }
}
setInterval(poll, 2500);
window.addEventListener('online', poll);

// ================= BOOTSTRAP (PER-TAB TOKEN + FLOATING AI CHAT) =================
(async function boot() {
  floatingChat = createAiChatWidget({ mount: $('#ai-widget-root'), request, inline: false });
  const tok = getTabToken();
  if (tok) {
    try {
      const res = await fetch('/api/session', { headers: tabHeaders() });
      const data = await res.json();
      if (data.authenticated && data.user) {
        await activate(data.user);
        return;
      }
      setTabToken('');
    } catch {}
  }
  const hash = location.hash.replace(/^#/, '');
  if (hash === 'tv-queue') showTv();
  else if (hash === 'login') showLogin();
  else showPortal();
})();
