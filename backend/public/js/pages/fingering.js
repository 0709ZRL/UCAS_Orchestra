// ===== 乐器资料（指法/音位图）页面 =====
let _instruments = [];
let _groups = [];
let _details = {};
let _currentId = null;
let _notice = '';

function escAttr(s) {
  return escHtml(String(s == null ? '' : s)).replace(/"/g, '&quot;').replace(/'/g, '&#39;');
}

document.addEventListener('DOMContentLoaded', function () {
  checkAuth().then(ok => { if (ok) initFingering(); });
  document.addEventListener('keydown', e => { if (e.key === 'Escape') closeFgZoom(); });
});

async function initFingering() {
  try {
    const res = await api('/fingering');
    if (!res.success) throw new Error(res.message || '加载失败');
    _instruments = res.data || [];
    _groups = res.groups || [];
    _notice = res.notice || '';
    renderList();
    if (_instruments.length) selectInstrument(_instruments[0].id);
    else {
      document.getElementById('fg-list').innerHTML = '<div class="fg-empty">暂无资料</div>';
      document.getElementById('fg-main').innerHTML = '<div class="fg-empty">暂无乐器资料</div>';
    }
  } catch (e) {
    document.getElementById('fg-main').innerHTML = '<div class="fg-empty">加载失败，请刷新重试</div>';
    document.getElementById('fg-list').innerHTML = '<div class="fg-empty">加载失败</div>';
  }
}

const STATUS_CLASS = {
  reference_collected: 'collected',
  derived_supplement: 'derived',
  typeset_from_source: 'typeset',
  needs_instrument_confirmation: 'pending',
  partial_range: 'partial'
};

function renderList(keyword) {
  const kw = String(keyword || '').trim();
  const box = document.getElementById('fg-list');
  if (!box) return;
  let html = '';
  _groups.forEach(g => {
    const list = _instruments.filter(x =>
      x.group === g.key && (!kw || String(x.name).indexOf(kw) !== -1)
    );
    if (!list.length) return;
    html += '<div class="fg-group-title">' + escHtml(g.label) + '</div>';
    list.forEach(x => {
      const active = String(x.id) === String(_currentId) ? ' active' : '';
      html += '<button class="fg-item' + active + '" data-id="' + escAttr(x.id) + '" onclick="selectInstrument(this.dataset.id)">'
        + '<img class="fg-thumb" src="' + escAttr(x.cover) + '" alt="" loading="lazy">'
        + '<span class="fg-item-name">' + escHtml(x.name) + '</span>'
        + '<span class="fg-item-count">' + (x.imageCount || 0) + ' 图</span>'
        + '</button>';
    });
  });
  box.innerHTML = html || '<div class="fg-empty">未找到匹配的乐器</div>';
}

function filterInstruments(v) {
  renderList(v);
}

async function selectInstrument(id) {
  _currentId = id;
  renderList(document.getElementById('fg-search').value);
  const main = document.getElementById('fg-main');
  main.innerHTML = '<div class="fg-empty">加载中…</div>';
  try {
    let item = _details[id];
    if (!item) {
      const res = await api('/fingering/' + encodeURIComponent(id));
      if (!res.success) throw new Error(res.message || '加载失败');
      item = res.data;
      _details[id] = item;
    }
    renderDetail(item);
    const m = document.querySelector('.main');
    if (m) m.scrollTop = 0;
  } catch (e) {
    main.innerHTML = '<div class="fg-empty">加载失败，请稍后重试</div>';
  }
}

function renderDetail(item) {
  const main = document.getElementById('fg-main');
  const badgeCls = STATUS_CLASS[item.status] || 'partial';
  const images = item.images || [];
  const originals = item.originals || [];

  let html = '<div class="fg-head">'
    + '<h2>' + escHtml(item.name)
    + (item.statusLabel ? '<span class="fg-badge ' + badgeCls + '">' + escHtml(item.statusLabel) + '</span>' : '')
    + '</h2>'
    + (item.description ? '<div class="fg-desc">' + escHtml(item.description) + '</div>' : '')
    + '</div>';

  html += '<div class="fg-section-title">🎼 指法 / 音位图 <small>共 ' + images.length + ' 张 · 点击图片查看高清大图</small></div>';
  if (!images.length) {
    html += '<div class="fg-empty">暂无图片</div>';
  } else {
    images.forEach(im => {
      html += '<figure class="fg-img-card">'
        + '<figcaption><b>' + escHtml(im.title || item.name) + '</b>'
        + (im.subtitle ? '<span>' + escHtml(im.subtitle) + '</span>' : '') + '</figcaption>'
        + '<img src="' + escAttr(im.url) + '" alt="' + escAttr(im.title || item.name) + '" loading="lazy"'
        + ' data-url="' + escAttr(im.url) + '" data-name="' + escAttr(im.title || item.name) + '"'
        + ' data-w="' + (im.width || '') + '" data-h="' + (im.height || '') + '"'
        + ' onclick="openFgZoom(this)">'
        + '</figure>';
    });
  }

  if (originals.length) {
    html += '<div class="fg-section-title">🖼 完整参考原图 <small>原始分辨率，适合核对细节</small></div>'
      + '<div class="fg-origs">';
    originals.forEach((o, i) => {
      html += '<button class="fg-orig-btn"'
        + ' data-url="' + escAttr(o.url) + '" data-name="' + escAttr(o.filename || ('原图 ' + (i + 1))) + '"'
        + ' data-w="' + (o.width || '') + '" data-h="' + (o.height || '') + '"'
        + ' onclick="openFgZoom(this)">'
        + '原图 ' + (i + 1) + ' <span class="dim">' + (o.width && o.height ? o.width + '×' + o.height : '') + '</span>'
        + '</button>';
    });
    html += '</div>';
  }

  if (item.sources && item.sources.length) {
    html += '<div class="fg-section-title">📎 资料来源</div><div class="fg-notice">';
    item.sources.forEach(s => {
      html += (s.publisher ? escHtml(s.publisher) : '') +
        (s.url ? ' · <a href="' + escAttr(s.url) + '" target="_blank" rel="noopener">' + escHtml(s.url) + '</a>' : '') + '<br>';
    });
    html += '</div>';
  }

  if (item.license) {
    html += '<div class="fg-notice">⚠️ ' + escHtml(item.license) + '</div>';
  }
  html += '<div class="fg-notice">' + escHtml(_notice) + '</div>';

  main.innerHTML = html;
}

// ===== 高清大图查看 =====
function openFgZoom(el) {
  const url = el.dataset.url;
  if (!url) return;
  document.getElementById('fgZoomImg').src = url;
  document.getElementById('fgZoomName').textContent = el.dataset.name || '';
  const w = el.dataset.w, h = el.dataset.h;
  document.getElementById('fgZoomDim').textContent = (w && h) ? (w + ' × ' + h) : '';
  document.getElementById('fgZoom').classList.add('show');
  document.body.style.overflow = 'hidden';
}

function closeFgZoom() {
  document.getElementById('fgZoom').classList.remove('show');
  document.getElementById('fgZoomImg').src = '';
  document.body.style.overflow = '';
}
