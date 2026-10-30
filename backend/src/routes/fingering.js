// ===== 乐器资料（指法/音位图） =====
// 数据来源：项目根 fingering/index.json + fingering/mobile、fingering/original 静态图片
// 所有接口公开，无需登录。
const express = require('express');
const path = require('path');
const fs = require('fs');
const router = express.Router();

const DATA_FILE = path.join(__dirname, '..', '..', '..', 'fingering', 'index.json');
let _cache = null;
let _mtime = 0;

function loadData() {
  const st = fs.statSync(DATA_FILE);
  if (!_cache || st.mtimeMs !== _mtime) {
    _cache = JSON.parse(fs.readFileSync(DATA_FILE, 'utf8'));
    _mtime = st.mtimeMs;
  }
  return _cache;
}

// GET /api/fingering — 乐器列表（含分组）+ 全局说明
router.get('/', (_req, res, next) => {
  try {
    const data = loadData();
    const list = data.instruments.map(it => ({
      id: it.id,
      name: it.name,
      group: it.group,
      groupLabel: it.groupLabel,
      status: it.status,
      statusLabel: it.statusLabel,
      description: it.description,
      cover: it.cover,
      imageCount: it.imageCount,
      originalCount: (it.originals || []).length
    }));
    res.json({
      success: true,
      data: list,
      groups: data.groups || [],
      notice: data.notice || '',
      updated: data.updated || ''
    });
  } catch (err) { next(err); }
});

// GET /api/fingering/:id — 单个乐器详情（含全部图片）
router.get('/:id', (req, res, next) => {
  try {
    const data = loadData();
    const item = data.instruments.find(it => String(it.id) === String(req.params.id));
    if (!item) return res.status(404).json({ success: false, message: '未找到该乐器资料' });
    res.json({ success: true, data: item, notice: data.notice || '' });
  } catch (err) { next(err); }
});

module.exports = router;
