import { iconSvg } from './icons.js';

const STORAGE_KEY = 'clinic_ai_chat_history';
const QUICK_CHIPS = [
  'Khám Tim mạch bác sĩ nào?',
  'Giá khám & xét nghiệm bao nhiêu?',
  'Giờ làm việc và địa chỉ phòng khám?',
  'Tôi bị ho rát họng nên khám khoa nào?'
];

function escapeHtml(s) {
  return String(s || '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;');
}

function renderSafeMarkdown(text) {
  let html = escapeHtml(text);
  html = html.replace(/\*\*([^*]+)\*\*/g, '<strong>$1</strong>');
  html = html.replace(/\*([^*]+)\*/g, '<em>$1</em>');
  html = html.replace(/`([^`]+)`/g, '<code>$1</code>');
  html = html.replace(/^---$/gm, '<hr class="ai-hr">');
  html = html.replace(/\n/g, '<br>');
  return html;
}

function loadHistory() {
  try {
    const raw = sessionStorage.getItem(STORAGE_KEY);
    if (raw) {
      const parsed = JSON.parse(raw);
      if (Array.isArray(parsed)) return parsed.slice(-20);
    }
  } catch {}
  return [{
    role: 'assistant',
    text: 'Xin chào! Tôi là **Trợ lý AI ClinicBook**. Bạn có thể hỏi tôi về **bác sĩ, chuyên khoa, giá khám, xét nghiệm, giờ làm việc** hoặc mô tả triệu chứng để tôi gợi ý chuyên khoa phù hợp.'
  }];
}

function saveHistory(list) {
  try { sessionStorage.setItem(STORAGE_KEY, JSON.stringify(list.slice(-20))); } catch {}
}

export function createAiChatWidget({ mount, request, inline = false }) {
  mount.replaceChildren();
  let messages = loadHistory();
  let sending = false;
  let open = inline;

  const wrapper = document.createElement('div');
  wrapper.className = inline ? 'ai-inline-panel panel' : 'ai-widget-wrap no-print';

  const fab = inline ? null : document.createElement('button');
  if (fab) {
    fab.type = 'button';
    fab.className = 'ai-fab';
    fab.setAttribute('aria-label', 'Mở Trợ lý AI ClinicBook');
    fab.setAttribute('aria-expanded', 'false');
    fab.append(iconSvg('bot', 22));
    const lbl = document.createElement('span');
    lbl.textContent = 'Hỏi AI';
    fab.append(lbl);
  }

  const drawer = document.createElement('section');
  drawer.className = inline ? 'ai-inline-box' : 'ai-drawer';
  drawer.hidden = !inline;
  drawer.setAttribute('aria-label', 'Trợ lý AI ClinicBook');
  drawer.innerHTML = `
    <header class="ai-drawer-head">
      <div class="ai-head-title">
        <span class="ai-avatar">AI</span>
        <div>
          <strong>Trợ lý AI ClinicBook</strong>
          <small class="ai-status-text">Đang kiểm tra kết nối AI…</small>
        </div>
      </div>
      <div class="ai-head-actions">
        <button type="button" class="text-button ai-clear-btn" title="Xóa đoạn chat">Xóa</button>
        ${inline ? '' : '<button type="button" class="text-button ai-close-btn" aria-label="Đóng">×</button>'}
      </div>
    </header>
    <div class="ai-messages" role="log" aria-live="polite"></div>
    <div class="ai-chips"></div>
    <form class="ai-input-bar">
      <input type="text" name="message" maxlength="1500" placeholder="Hỏi về bác sĩ, giá khám, triệu chứng…" autocomplete="off" required>
      <button type="submit" class="primary ai-send-btn" aria-label="Gửi câu hỏi">Gửi</button>
    </form>`;

  const msgHost = drawer.querySelector('.ai-messages');
  const chipsHost = drawer.querySelector('.ai-chips');
  const statusEl = drawer.querySelector('.ai-status-text');
  const form = drawer.querySelector('.ai-input-bar');
  const input = form.elements.message;
  const sendBtn = drawer.querySelector('.ai-send-btn');
  sendBtn.prepend(iconSvg('send', 15));

  for (const text of QUICK_CHIPS) {
    const chip = document.createElement('button');
    chip.type = 'button';
    chip.className = 'ai-chip';
    chip.textContent = text;
    chip.addEventListener('click', () => sendMessage(text));
    chipsHost.append(chip);
  }

  function renderMessages() {
    msgHost.replaceChildren();
    for (const m of messages) {
      const bubble = document.createElement('div');
      bubble.className = 'ai-msg ' + (m.role === 'user' ? 'is-user' : 'is-bot');
      bubble.innerHTML = renderSafeMarkdown(m.text);
      if (m.meta) {
        const meta = document.createElement('small');
        meta.className = 'ai-msg-meta';
        meta.textContent = m.meta;
        bubble.append(meta);
      }
      msgHost.append(bubble);
    }
    if (sending) {
      const typing = document.createElement('div');
      typing.className = 'ai-msg is-bot ai-typing';
      typing.textContent = 'Trợ lý AI đang phân tích và trả lời…';
      msgHost.append(typing);
    }
    msgHost.scrollTop = msgHost.scrollHeight;
  }

  async function refreshStatus() {
    try {
      const st = await request('AI_CHAT_STATUS', {});
      if (st.configured) {
        statusEl.textContent = `Trực tuyến · ${st.provider.toUpperCase()} (${st.model})`;
      } else if (st.hasKey && st.formatWarning) {
        statusEl.textContent = 'API Key sai định dạng · Dùng trợ lý dữ liệu phòng khám';
      } else {
        statusEl.textContent = 'Chế độ dữ liệu phòng khám · Nhập API Key trong Admin';
      }
    } catch {
      statusEl.textContent = 'Sẵn sàng hỗ trợ';
    }
  }

  async function sendMessage(rawText) {
    const text = String(rawText || '').trim();
    if (!text || sending) return;
    const historySnapshot = messages.slice(-8).map(m => ({ role: m.role, text: m.text }));
    messages.push({ role: 'user', text });
    saveHistory(messages);
    input.value = '';
    sending = true;
    sendBtn.disabled = true;
    renderMessages();

    try {
      const res = await request('AI_CHAT', { message: text, history: historySnapshot });
      const badge = res.liveAi
        ? `AI trực tuyến · ${String(res.provider || '').toUpperCase()} (${res.model})`
        : 'Trả lời từ dữ liệu phòng khám · Nhập Gemini/OpenAI API Key để bật AI đầy đủ';
      messages.push({ role: 'assistant', text: res.reply, meta: badge });
      saveHistory(messages);
      if (res.liveAi) {
        statusEl.textContent = `Trực tuyến · ${String(res.provider).toUpperCase()} (${res.model})`;
      }
    } catch (err) {
      messages.push({ role: 'assistant', text: 'Xin lỗi, tạm thời chưa kết nối được máy chủ AI: ' + err.message });
      saveHistory(messages);
    } finally {
      sending = false;
      sendBtn.disabled = false;
      renderMessages();
      input.focus();
    }
  }

  form.addEventListener('submit', e => {
    e.preventDefault();
    sendMessage(input.value);
  });

  drawer.querySelector('.ai-clear-btn').addEventListener('click', () => {
    messages = [{
      role: 'assistant',
      text: 'Đã làm mới cuộc trò chuyện. Bạn cần hỗ trợ thông tin gì về **ClinicBook**?'
    }];
    saveHistory(messages);
    renderMessages();
  });

  if (fab) {
    const toggle = force => {
      open = typeof force === 'boolean' ? force : !open;
      drawer.hidden = !open;
      fab.setAttribute('aria-expanded', String(open));
      if (open) {
        refreshStatus();
        renderMessages();
        setTimeout(() => input.focus(), 60);
      }
    };
    fab.addEventListener('click', () => toggle());
    drawer.querySelector('.ai-close-btn').addEventListener('click', () => toggle(false));
    wrapper.append(drawer, fab);
  } else {
    wrapper.append(drawer);
    refreshStatus();
  }

  mount.append(wrapper);
  renderMessages();

  return {
    refreshStatus,
    syncFromStorage() {
      messages = loadHistory();
      renderMessages();
    }
  };
}
