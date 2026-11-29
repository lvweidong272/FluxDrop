// Smart auto-triage, TTL helpers, and realistic initial dataset

export const TTL_PRESETS = [
  { id: '24h', label: '24h', hours: 24, desc: '临时速存' },
  { id: '7d', label: '7天', hours: 24 * 7, desc: '一周暂存' },
  { id: '30d', label: '30天', hours: 24 * 30, desc: '月度留档' },
  { id: 'forever', label: '永久', hours: null, desc: '永久封存' }
];

export const FILTERS = [
  { id: 'all', label: '全部' },
  { id: 'temp', label: '⚡ 临时' },
  { id: 'pinned', label: '💎 封存' },
  { id: 'file', label: '文件' },
  { id: 'image', label: '图片' },
  { id: 'link', label: '链接' },
  { id: 'code', label: '码/片段' },
  { id: 'note', label: '闪念' }
];

// Clean embedded SVG artworks for realistic visual cards
export const SAMPLE_IMAGE_TICKET = `data:image/svg+xml;utf8,${encodeURIComponent(`
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 640 360">
  <defs>
    <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#0b1224"/>
      <stop offset="55%" stop-color="#171936"/>
      <stop offset="100%" stop-color="#2a1130"/>
    </linearGradient>
    <linearGradient id="neon" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0%" stop-color="#00f0ff"/>
      <stop offset="100%" stop-color="#b47cff"/>
    </linearGradient>
  </defs>
  <rect width="640" height="360" fill="url(#bg)"/>
  <circle cx="520" cy="70" r="140" fill="#00f0ff" opacity="0.1"/>
  <circle cx="110" cy="310" r="120" fill="#ff2e93" opacity="0.12"/>
  <rect x="34" y="34" width="572" height="292" rx="26" fill="#ffffff" fill-opacity="0.06" stroke="url(#neon)" stroke-opacity="0.45" stroke-width="1.5"/>
  <text x="66" y="88" fill="#00f0ff" font-family="sans-serif" font-size="18" font-weight="600" letter-spacing="2">HIGH-SPEED RAIL · G128</text>
  <text x="66" y="160" fill="#ffffff" font-family="sans-serif" font-size="44" font-weight="700">上海虹桥</text>
  <text x="278" y="154" fill="#00f0ff" font-family="sans-serif" font-size="28" font-weight="700">→</text>
  <text x="330" y="160" fill="#ffffff" font-family="sans-serif" font-size="44" font-weight="700">北京南</text>
  <line x1="66" y1="200" x2="574" y2="200" stroke="#ffffff" stroke-opacity="0.14" stroke-dasharray="6 6"/>
  <text x="66" y="246" fill="#cbd5e1" font-family="sans-serif" font-size="18">检票口 14A · 06车 08F 靠窗</text>
  <text x="66" y="286" fill="#b47cff" font-family="monospace" font-size="20" font-weight="600">DEPART 19:00 · ARRIVE 23:28</text>
</svg>
`)}`;

export const SAMPLE_IMAGE_UI = `data:image/svg+xml;utf8,${encodeURIComponent(`
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 640 380">
  <defs>
    <linearGradient id="g2" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#09101f"/>
      <stop offset="100%" stop-color="#191130"/>
    </linearGradient>
    <linearGradient id="accent" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#00f0ff"/>
      <stop offset="50%" stop-color="#8b5cf6"/>
      <stop offset="100%" stop-color="#ff2e93"/>
    </linearGradient>
  </defs>
  <rect width="640" height="380" fill="url(#g2)"/>
  <circle cx="180" cy="140" r="130" fill="#00f0ff" opacity="0.14"/>
  <circle cx="480" cy="240" r="150" fill="#b47cff" opacity="0.16"/>
  <rect x="64" y="54" width="512" height="272" rx="28" fill="#ffffff" fill-opacity="0.07" stroke="#ffffff" stroke-opacity="0.16"/>
  <rect x="96" y="92" width="160" height="16" rx="8" fill="url(#accent)"/>
  <rect x="96" y="130" width="320" height="12" rx="6" fill="#ffffff" fill-opacity="0.35"/>
  <rect x="96" y="156" width="240" height="12" rx="6" fill="#ffffff" fill-opacity="0.2"/>
  <rect x="96" y="206" width="136" height="84" rx="18" fill="#00f0ff" fill-opacity="0.14" stroke="#00f0ff" stroke-opacity="0.45"/>
  <rect x="252" y="206" width="136" height="84" rx="18" fill="#b47cff" fill-opacity="0.14" stroke="#b47cff" stroke-opacity="0.45"/>
  <rect x="408" y="206" width="136" height="84" rx="18" fill="#ff2e93" fill-opacity="0.14" stroke="#ff2e93" stroke-opacity="0.45"/>
</svg>
`)}`;

const now = Date.now();
const H = 3600 * 1000;

export function createInitialItems() {
  return [
    {
      id: 'item-code-1',
      type: 'code',
      title: '丰巢东门柜 · 顺丰取件码',
      content: '8-4-2910',
      subtitle: '临时快递码 · 24h 后自动清理',
      sizeMB: 0.01,
      createdAt: now - 2 * H,
      ttlHours: 24,
      expiresAt: now + 22 * H,
      pinned: false,
      tags: ['快递', '自动识别']
    },
    {
      id: 'item-file-1',
      type: 'file',
      title: '2026_产品架构评审_终版.pdf',
      content: '会议评审用稿，含核心交互状态机与性能指标附录。',
      fileExt: 'PDF',
      sizeMB: 12.4,
      createdAt: now - 16 * H,
      ttlHours: 24,
      expiresAt: now + 8 * H,
      pinned: false,
      tags: ['工作文档']
    },
    {
      id: 'item-pin-1',
      type: 'note',
      title: '公司开票抬头 & 纳税人识别号',
      content: '星际极光科技有限公司\n税号：91310115MA1K4X928U\n地址：上海市浦东新区张江科学城 88 号',
      sizeMB: 0.02,
      createdAt: now - 72 * H,
      ttlHours: null,
      expiresAt: null,
      pinned: true,
      tags: ['常用信息', '已封存']
    },
    {
      id: 'item-img-1',
      type: 'image',
      title: '高铁行程单截图_G128.png',
      content: '上海虹桥 → 北京南 · 14A检票口 · 06车08F',
      imageUrl: SAMPLE_IMAGE_TICKET,
      sizeMB: 3.2,
      createdAt: now - 22.2 * H,
      ttlHours: 24,
      expiresAt: now + 1.8 * H,
      pinned: false,
      tags: ['出行截图', '即将过期']
    },
    {
      id: 'item-link-1',
      type: 'link',
      title: 'Apple HIG — Motion & Glass Materials',
      content: 'https://developer.apple.com/design/human-interface-guidelines/motion',
      domain: 'developer.apple.com',
      subtitle: 'iOS 弹簧物理曲线、毛玻璃材质与触感反馈设计规范',
      sizeMB: 0.05,
      createdAt: now - 26 * H,
      ttlHours: 24 * 7,
      expiresAt: now + 142 * H,
      pinned: false,
      tags: ['设计灵感']
    },
    {
      id: 'item-expired-1',
      type: 'file',
      title: '临时导出的屏幕录屏_未剪辑.mp4',
      content: '发完即弃的大体积录屏文件，已超过 24h 有效期。',
      fileExt: 'MP4',
      sizeMB: 48.6,
      createdAt: now - 30 * H,
      ttlHours: 24,
      expiresAt: now - 6 * H,
      pinned: false,
      tags: ['大文件', '已过期']
    },
    {
      id: 'item-expired-2',
      type: 'file',
      title: '旧版接口联调日志_dump.zip',
      content: '临时传给手机查看的压缩包，已到期可一键粉碎。',
      fileExt: 'ZIP',
      sizeMB: 19.3,
      createdAt: now - 40 * H,
      ttlHours: 24,
      expiresAt: now - 16 * H,
      pinned: false,
      tags: ['压缩包', '已过期']
    }
  ];
}

export function classifyTextInput(rawText) {
  const text = rawText.trim();
  const urlMatch = text.match(/https?:\/\/[^\s]+/i);
  if (urlMatch) {
    let domain = 'web.link';
    try {
      domain = new URL(urlMatch[0]).hostname.replace(/^www\./, '');
    } catch {
      domain = 'web.link';
    }
    const rest = text.replace(urlMatch[0], '').trim();
    return {
      type: 'link',
      title: rest || domain,
      content: urlMatch[0],
      domain,
      subtitle: rest ? `已提取链接 · ${domain}` : '自动识别网页卡片',
      sizeMB: 0.04,
      tags: ['链接']
    };
  }

  // Detect verification codes / pickup codes / short alphanumeric codes
  const codePattern = /(验证码|取件码|提取码|密码|wifi|code|pin|\b\d{4,8}\b|\b\d-\d-\d{3,4}\b)/i;
  if (text.length <= 48 && codePattern.test(text)) {
    const numExtract = text.match(/(\d-\d-\d{3,4}|[A-Za-z0-9]{4,10})/);
    return {
      type: 'code',
      title: text.length > 14 ? text : '快捷取件码 / 验证码',
      content: numExtract ? numExtract[0] : text,
      subtitle: '自动识别为快捷码 · 点右侧一键复制',
      sizeMB: 0.01,
      tags: ['快捷码']
    };
  }

  const lines = text.split('\n').filter(Boolean);
  return {
    type: 'note',
    title: lines[0].slice(0, 32) + (lines[0].length > 32 ? '…' : ''),
    content: text,
    sizeMB: Number(Math.max(0.01, (text.length / 10240)).toFixed(2)),
    tags: ['闪念']
  };
}

export function getItemLifeState(item, currentTime = Date.now()) {
  if (item.pinned || !item.expiresAt) {
    return { status: 'pinned', ratio: 1, label: '永久封存' };
  }
  const remaining = item.expiresAt - currentTime;
  const total = (item.ttlHours || 24) * 3600 * 1000;
  if (remaining <= 0) {
    return { status: 'expired', ratio: 0, label: '已过期 · 待粉碎' };
  }
  const ratio = Math.max(0.04, Math.min(1, remaining / total));
  const hoursLeft = remaining / (3600 * 1000);
  if (hoursLeft < 3) {
    const mins = Math.max(1, Math.round(hoursLeft * 60));
    return {
      status: 'urgent',
      ratio,
      label: hoursLeft < 1 ? `剩余 ${mins} 分钟` : `剩余 ${hoursLeft.toFixed(1)}h`
    };
  }
  if (hoursLeft < 24) {
    return { status: 'active', ratio, label: `剩余 ${Math.ceil(hoursLeft)}h` };
  }
  return { status: 'active', ratio, label: `剩余 ${Math.ceil(hoursLeft / 24)} 天` };
}

export function formatMB(mb) {
  if (!mb || mb <= 0.0001) return '0 MB';
  if (mb < 0.1) return `${Math.max(1, Math.round(mb * 1024))} KB`;
  return `${mb.toFixed(1)} MB`;
}

export function formatRelativeTime(ts) {
  const diffMin = Math.max(0, Math.floor((Date.now() - ts) / 60000));
  if (diffMin < 1) return '刚刚';
  if (diffMin < 60) return `${diffMin} 分钟前`;
  const diffH = Math.floor(diffMin / 60);
  if (diffH < 24) return `${diffH} 小时前`;
  return `${Math.floor(diffH / 24)} 天前`;
}
