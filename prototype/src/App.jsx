import React, { useEffect, useMemo, useRef, useState } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import {
  Wifi,
  Signal,
  UploadCloud,
  Sparkles,
  FilePlus2,
  ImagePlus,
  KeyRound,
  Link2,
  RotateCcw,
  Maximize2,
  Minimize2,
  Sun,
  Moon
} from 'lucide-react';
import {
  FILTERS,
  SAMPLE_IMAGE_UI,
  TTL_PRESETS,
  classifyTextInput,
  createInitialItems,
  formatMB,
  getItemLifeState
} from './data/mockItems';
import DynamicIsland from './components/DynamicIsland';
import StorageHeader from './components/StorageHeader';
import DropCard from './components/DropCard';
import ComposerBar from './components/ComposerBar';
import CleanupDeck from './components/CleanupDeck';
import ItemDetailSheet from './components/ItemDetailSheet';

const STORAGE_KEY = 'fluxdrop_prototype_v1';

function buildExpiry(ttlId) {
  const preset = TTL_PRESETS.find((t) => t.id === ttlId) || TTL_PRESETS[0];
  if (!preset.hours) {
    return { pinned: true, ttlHours: null, expiresAt: null };
  }
  return {
    pinned: false,
    ttlHours: preset.hours,
    expiresAt: Date.now() + preset.hours * 3600 * 1000
  };
}

export default function App() {
  const [theme, setTheme] = useState('cyber');
  const [fullscreen, setFullscreen] = useState(false);
  const [items, setItems] = useState(() => {
    try {
      const saved = localStorage.getItem(STORAGE_KEY);
      if (saved) {
        const parsed = JSON.parse(saved);
        if (Array.isArray(parsed) && parsed.length > 0) return parsed;
      }
    } catch {
      // fallback to sample items
    }
    return createInitialItems();
  });

  const [activeFilter, setActiveFilter] = useState('all');
  const [searchOpen, setSearchOpen] = useState(false);
  const [searchQuery, setSearchQuery] = useState('');
  const [defaultTtl, setDefaultTtl] = useState('24h');
  const [cleanupOpen, setCleanupOpen] = useState(false);
  const [selectedItemId, setSelectedItemId] = useState(null);
  const [newItemIds, setNewItemIds] = useState(new Set());
  const [toast, setToast] = useState(null);
  const [isDragOver, setIsDragOver] = useState(false);
  const [clock, setClock] = useState(() => {
    const d = new Date();
    return `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;
  });

  const toastTimerRef = useRef(null);
  const feedRef = useRef(null);

  useEffect(() => {
    const id = setInterval(() => {
      const d = new Date();
      setClock(`${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`);
    }, 30000);
    return () => clearInterval(id);
  }, []);

  useEffect(() => {
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(items));
    } catch {
      // ignore storage quota errors on huge base64 images
    }
  }, [items]);

  const showIslandToast = (text, kind = 'info') => {
    if (toastTimerRef.current) clearTimeout(toastTimerRef.current);
    setToast({ id: Date.now(), text, kind });
    toastTimerRef.current = setTimeout(() => {
      setToast(null);
    }, 2400);
  };

  const markAsNew = (id) => {
    setNewItemIds((prev) => new Set(prev).add(id));
    setTimeout(() => {
      setNewItemIds((prev) => {
        const next = new Set(prev);
        next.delete(id);
        return next;
      });
    }, 1100);
  };

  const scrollFeedTop = () => {
    feedRef.current?.scrollTo({ top: 0, behavior: 'smooth' });
  };

  const launchNewItem = (newItem, islandMsg, kind = 'send') => {
    setItems((prev) => [newItem, ...prev]);
    markAsNew(newItem.id);
    scrollFeedTop();
    showIslandToast(islandMsg, kind);
  };

  const simulateFileProgress = (id) => {
    let p = 18;
    const iv = setInterval(() => {
      p = Math.min(100, p + Math.floor(22 + Math.random() * 24));
      setItems((prev) =>
        prev.map((it) =>
          it.id === id ? { ...it, uploadProgress: p, uploading: p < 100 } : it
        )
      );
      if (p >= 100) clearInterval(iv);
    }, 140);
  };

  const handleSendText = (rawText, ttlId) => {
    const parsed = classifyTextInput(rawText);
    const expiry = buildExpiry(ttlId);
    const id = `drop-${Date.now()}-${Math.random().toString(36).slice(2, 6)}`;
    launchNewItem(
      {
        id,
        ...parsed,
        ...expiry,
        createdAt: Date.now()
      },
      parsed.type === 'code'
        ? '已识别快捷码 · 入舱'
        : parsed.type === 'link'
          ? '链接卡片已归档'
          : expiry.pinned
            ? '已永久封存至闪存舱'
            : `已暂存 · ${TTL_PRESETS.find((t) => t.id === ttlId)?.label || '24h'} 后自毁`,
      expiry.pinned ? 'pin' : 'send'
    );
  };

  const handleSendFile = (file, ttlId) => {
    const ext = file.name.includes('.')
      ? file.name.split('.').pop().toUpperCase()
      : 'FILE';
    const sizeMB = Number(Math.max(0.05, file.size / (1024 * 1024)).toFixed(2));
    const expiry = buildExpiry(ttlId);
    const id = `file-${Date.now()}-${Math.random().toString(36).slice(2, 6)}`;

    if (file.type?.startsWith('image/')) {
      handleSendImage(file, ttlId);
      return;
    }

    launchNewItem(
      {
        id,
        type: 'file',
        title: file.name,
        content: `本地文件 · 自动归入文件轨道`,
        fileExt: ext,
        sizeMB,
        uploading: true,
        uploadProgress: 12,
        ...expiry,
        createdAt: Date.now(),
        tags: [ext]
      },
      `正在入舱 · ${formatMB(sizeMB)}`,
      'send'
    );
    simulateFileProgress(id);
  };

  const handleSendImage = (file, ttlId) => {
    const reader = new FileReader();
    reader.onload = () => {
      const sizeMB = Number(Math.max(0.1, file.size / (1024 * 1024)).toFixed(2));
      const expiry = buildExpiry(ttlId);
      const id = `img-${Date.now()}-${Math.random().toString(36).slice(2, 6)}`;
      launchNewItem(
        {
          id,
          type: 'image',
          title: file.name || '相册图片.png',
          content: '本地图片 · 自动识别为视觉暂存卡',
          imageUrl: reader.result,
          sizeMB,
          ...expiry,
          createdAt: Date.now(),
          tags: ['图片']
        },
        `图片已入舱 · ${formatMB(sizeMB)}`,
        'send'
      );
    };
    reader.readAsDataURL(file);
  };

  const handlePasteClipboard = async (ttlId) => {
    try {
      const clip = await navigator.clipboard.readText();
      if (clip && clip.trim()) {
        handleSendText(clip, ttlId);
        return;
      }
    } catch {
      // Clipboard permission unavailable, inject realistic sample snippet
    }
    handleSendText('菜鸟驿站取件码 3-11-4082（模拟剪贴板速存）', ttlId);
  };

  const handleTogglePin = (id) => {
    let nextPinned = false;
    setItems((prev) =>
      prev.map((it) => {
        if (it.id !== id) return it;
        nextPinned = !it.pinned;
        if (nextPinned) {
          return { ...it, pinned: true, ttlHours: null, expiresAt: null };
        }
        return {
          ...it,
          pinned: false,
          ttlHours: 24 * 7,
          expiresAt: Date.now() + 24 * 7 * 3600 * 1000
        };
      })
    );
    showIslandToast(nextPinned ? '已晶体化永久封存' : '已转为 7 天暂存', nextPinned ? 'pin' : 'renew');
  };

  const handleRenew = (id) => {
    setItems((prev) =>
      prev.map((it) =>
        it.id === id
          ? {
              ...it,
              pinned: false,
              ttlHours: 24 * 7,
              expiresAt: Date.now() + 24 * 7 * 3600 * 1000
            }
          : it
      )
    );
    showIslandToast('已续命 +7 天', 'renew');
  };

  const handleDelete = (id) => {
    const target = items.find((i) => i.id === id);
    setItems((prev) => prev.filter((it) => it.id !== id));
    if (selectedItemId === id) setSelectedItemId(null);
    if (target) {
      showIslandToast(`已粉碎 · 释放 ${formatMB(target.sizeMB)}`, 'burn');
    }
  };

  const handlePurgeExpired = () => {
    const now = Date.now();
    const expired = items.filter((it) => getItemLifeState(it, now).status === 'expired');
    if (expired.length === 0) return;
    const freed = expired.reduce((acc, it) => acc + it.sizeMB, 0);
    setItems((prev) => prev.filter((it) => getItemLifeState(it, now).status !== 'expired'));
    showIslandToast(`已粉碎 ${expired.length} 项 · 释放 ${formatMB(freed)}`, 'burn');
  };

  const handleUpdateTtl = (id, ttlId) => {
    const expiry = buildExpiry(ttlId);
    setItems((prev) =>
      prev.map((it) => (it.id === id ? { ...it, ...expiry } : it))
    );
    showIslandToast(
      ttlId === 'forever'
        ? '已切换为永久封存'
        : `已设为 ${TTL_PRESETS.find((t) => t.id === ttlId)?.label} 后自动清理`,
      ttlId === 'forever' ? 'pin' : 'renew'
    );
  };

  const handleCopy = (content) => {
    navigator.clipboard?.writeText(content).catch(() => {});
    showIslandToast('已复制到剪贴板', 'copy');
  };

  const handleRestoreItem = (restored) => {
    setItems((prev) => {
      const exists = prev.some((it) => it.id === restored.id);
      if (exists) {
        return prev.map((it) => (it.id === restored.id ? restored : it));
      }
      return [restored, ...prev];
    });
    showIslandToast('已撤回上一步整理', 'info');
  };

  // Drag & drop real files from Windows straight onto the phone screen!
  const handleDropFiles = (e) => {
    e.preventDefault();
    setIsDragOver(false);
    const files = Array.from(e.dataTransfer?.files || []);
    files.forEach((f) => handleSendFile(f, defaultTtl));
  };

  // Desktop quick simulators for testing animations effortlessly
  const injectMockFile = () => {
    const id = `sim-file-${Date.now()}`;
    const sizeMB = Number((8 + Math.random() * 24).toFixed(1));
    launchNewItem(
      {
        id,
        type: 'file',
        title: `iOS_动效走查报告_v${Math.floor(Math.random() * 9 + 1)}.pdf`,
        content: '模拟传入的大体积临时文档 · 自动带上传进度环',
        fileExt: 'PDF',
        sizeMB,
        uploading: true,
        uploadProgress: 10,
        ...buildExpiry(defaultTtl),
        createdAt: Date.now()
      },
      `正在入舱 · ${formatMB(sizeMB)}`,
      'send'
    );
    simulateFileProgress(id);
  };

  const injectMockImage = () => {
    const id = `sim-img-${Date.now()}`;
    launchNewItem(
      {
        id,
        type: 'image',
        title: '赛博玻璃态界面灵感参考.png',
        content: '临时截屏参考 · 24h 后如未封存将进入清理舱',
        imageUrl: SAMPLE_IMAGE_UI,
        sizeMB: 2.8,
        ...buildExpiry(defaultTtl),
        createdAt: Date.now()
      },
      '截图已入舱 · 2.8 MB',
      'send'
    );
  };

  const resetDemo = () => {
    const fresh = createInitialItems();
    setItems(fresh);
    setActiveFilter('all');
    setSearchQuery('');
    showIslandToast('已重置全部演示数据', 'info');
  };

  const filteredItems = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    return items.filter((it) => {
      if (activeFilter === 'temp' && it.pinned) return false;
      if (activeFilter === 'pinned' && !it.pinned) return false;
      if (['file', 'image', 'link', 'code', 'note'].includes(activeFilter) && it.type !== activeFilter) {
        return false;
      }
      if (!q) return true;
      return (
        it.title?.toLowerCase().includes(q) ||
        it.content?.toLowerCase().includes(q) ||
        it.fileExt?.toLowerCase().includes(q) ||
        it.domain?.toLowerCase().includes(q)
      );
    });
  }, [items, activeFilter, searchQuery]);

  const selectedItem = items.find((it) => it.id === selectedItemId) || null;

  return (
    <div
      data-theme={theme}
      className={`stage-wrapper ${fullscreen ? 'fullscreen-mode' : ''}`}
    >
      {/* 1:1 iPhone 16 Pro Prototype Frame */}
      <div className="iphone-bezel">
        <div
          className="iphone-screen"
          onDragOver={(e) => {
            e.preventDefault();
            setIsDragOver(true);
          }}
          onDragLeave={() => setIsDragOver(false)}
          onDrop={handleDropFiles}
        >
          {/* Ambient Cyber-Apple Mesh Orbs */}
          <div className="ambient-mesh">
            <div className="mesh-orb orb-1" />
            <div className="mesh-orb orb-2" />
            <div className="mesh-orb orb-3" />
          </div>

          {/* Reactive Dynamic Island */}
          <DynamicIsland toast={toast} />

          {/* iOS Status Bar */}
          <div className="ios-status-bar">
            <span>{clock}</span>
            <div className="status-icons">
              <Signal size={13} strokeWidth={2.4} />
              <Wifi size={13} strokeWidth={2.4} />
              <div className="battery-pill">
                <div className="battery-fill" />
              </div>
            </div>
          </div>

          {/* Storage Header + Search + Theme + Cleanup Trigger */}
          <StorageHeader
            items={items}
            theme={theme}
            onToggleTheme={() => {
              const next = theme === 'cyber' ? 'apple' : 'cyber';
              setTheme(next);
              showIslandToast(
                next === 'cyber' ? '暗夜赛博毛玻璃' : '极简苹果浅色',
                'info'
              );
            }}
            searchOpen={searchOpen}
            setSearchOpen={setSearchOpen}
            searchQuery={searchQuery}
            setSearchQuery={setSearchQuery}
            onOpenCleanup={() => setCleanupOpen(true)}
            onPurgeExpired={handlePurgeExpired}
          />

          {/* Horizontal Spring Filter Capsules */}
          <div className="filter-strip">
            {FILTERS.map((f) => {
              const active = activeFilter === f.id;
              return (
                <button
                  key={f.id}
                  onClick={() => setActiveFilter(f.id)}
                  className={`filter-pill ${active ? 'active' : ''}`}
                >
                  {active && (
                    <motion.span
                      layoutId="activeFilterPill"
                      className="filter-pill-bg"
                      transition={{ type: 'spring', stiffness: 460, damping: 32 }}
                    />
                  )}
                  {f.label}
                </button>
              );
            })}
          </div>

          {/* Main Scrollable Drop Stream */}
          <div className="feed-scroll" ref={feedRef}>
            <AnimatePresence mode="popLayout">
              {filteredItems.length > 0 ? (
                filteredItems.map((item) => (
                  <DropCard
                    key={item.id}
                    item={item}
                    isNew={newItemIds.has(item.id)}
                    onSelect={(it) => setSelectedItemId(it.id)}
                    onTogglePin={handleTogglePin}
                    onRenew={handleRenew}
                    onDelete={handleDelete}
                    onCopy={handleCopy}
                  />
                ))
              ) : (
                <motion.div
                  key="empty-feed"
                  initial={{ opacity: 0, y: 12 }}
                  animate={{ opacity: 1, y: 0 }}
                  className="glass-panel"
                  style={{
                    borderRadius: 22,
                    padding: '34px 20px',
                    textAlign: 'center',
                    marginTop: 18
                  }}
                >
                  <Sparkles
                    size={26}
                    style={{ color: 'var(--accent-cyan)', marginBottom: 10 }}
                  />
                  <div style={{ fontSize: 14.5, fontWeight: 700, marginBottom: 4 }}>
                    该分类下空空如也
                  </div>
                  <div style={{ fontSize: 12, color: 'var(--text-secondary)' }}>
                    在底部输入任意内容，或直接把电脑文件拖进屏幕试试
                  </div>
                </motion.div>
              )}
            </AnimatePresence>
          </div>

          {/* Floating Frosted Composer Bar */}
          <ComposerBar
            defaultTtl={defaultTtl}
            setDefaultTtl={setDefaultTtl}
            onSendText={handleSendText}
            onSendFile={handleSendFile}
            onSendImage={handleSendImage}
            onPasteClipboard={handlePasteClipboard}
          />

          {/* Clean Sweep Interactive Card Stack */}
          <CleanupDeck
            open={cleanupOpen}
            onClose={() => setCleanupOpen(false)}
            items={items}
            onPin={handleTogglePin}
            onBurn={handleDelete}
            onRenew={handleRenew}
            onRestoreItem={handleRestoreItem}
          />

          {/* iOS Bottom Detent Detail Sheet */}
          <ItemDetailSheet
            item={selectedItem}
            onClose={() => setSelectedItemId(null)}
            onUpdateTtl={handleUpdateTtl}
            onCopy={handleCopy}
            onDelete={handleDelete}
          />

          {/* Real OS Drag-and-Drop Overlay */}
          <AnimatePresence>
            {isDragOver && (
              <motion.div
                initial={{ opacity: 0 }}
                animate={{ opacity: 1 }}
                exit={{ opacity: 0 }}
                style={{
                  position: 'absolute',
                  inset: 12,
                  zIndex: 75,
                  borderRadius: 36,
                  background: 'rgba(6, 12, 24, 0.84)',
                  backdropFilter: 'blur(18px)',
                  border: '2px dashed var(--accent-cyan)',
                  display: 'flex',
                  flexDirection: 'column',
                  alignItems: 'center',
                  justifyContent: 'center',
                  gap: 10,
                  color: '#f8fafc',
                  boxShadow: 'inset 0 0 50px rgba(0, 240, 255, 0.2)'
                }}
              >
                <UploadCloud size={42} style={{ color: 'var(--accent-cyan)' }} />
                <div style={{ fontSize: 16, fontWeight: 700 }}>松手投入闪存舱</div>
                <div style={{ fontSize: 12, color: 'rgba(248,250,252,0.7)' }}>
                  自动识别文件体积并开启保质期管理
                </div>
              </motion.div>
            )}
          </AnimatePresence>

          {/* Home Indicator */}
          <div className="home-indicator" />
        </div>
      </div>

      {/* Desktop Interactive Controls & Gesture Guide Dock */}
      {!fullscreen && (
        <aside className="desktop-dock">
          <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
            <span className="dock-badge">
              <Sparkles size={11} />
              FluxDrop · iOS 交互验收台
            </span>
            <h1 style={{ fontSize: 21, fontWeight: 800, letterSpacing: '-0.03em' }}>
              告别凌乱的文件传输助手
            </h1>
            <p style={{ fontSize: 12.5, color: 'var(--text-secondary)', lineHeight: 1.55 }}>
              支持直接从 Windows 拖入真实文件到左侧 iPhone 屏幕，或点击下方按钮快速体验全套苹果原生弹簧与赛博微光动效。
            </p>
          </div>

          {/* Quick Theme & Fullscreen Toggles */}
          <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 8 }}>
            <button
              className="dock-btn"
              onClick={() => setTheme(theme === 'cyber' ? 'apple' : 'cyber')}
            >
              <span style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
                {theme === 'cyber' ? <Sun size={14} /> : <Moon size={14} />}
                {theme === 'cyber' ? '切浅色果味' : '切暗夜赛博'}
              </span>
            </button>
            <button className="dock-btn" onClick={() => setFullscreen(true)}>
              <span style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
                <Maximize2 size={14} />
                全屏沉浸
              </span>
            </button>
          </div>

          {/* Quick Animation Test Injectors */}
          <div style={{ display: 'flex', flexDirection: 'column', gap: 7 }}>
            <div style={{ fontSize: 11.5, fontWeight: 700, color: 'var(--text-tertiary)', letterSpacing: '0.04em' }}>
              一键模拟日常发送（测试入轨动效）
            </div>
            <button className="dock-btn" onClick={injectMockFile}>
              <span style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
                <FilePlus2 size={15} style={{ color: 'var(--accent-cyan)' }} />
                甩入一份临时大体积 PDF
              </span>
              <span style={{ fontSize: 11, color: 'var(--text-tertiary)' }}>进度环</span>
            </button>
            <button className="dock-btn" onClick={injectMockImage}>
              <span style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
                <ImagePlus size={15} style={{ color: 'var(--accent-purple)' }} />
                发送一张临时截图卡片
              </span>
              <span style={{ fontSize: 11, color: 'var(--text-tertiary)' }}>流光扫过</span>
            </button>
            <button
              className="dock-btn"
              onClick={() => handleSendText('登录动态验证码 692841', '24h')}
            >
              <span style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
                <KeyRound size={15} style={{ color: 'var(--accent-amber)' }} />
                发一条验证码（自动提取）
              </span>
              <span style={{ fontSize: 11, color: 'var(--text-tertiary)' }}>一键复制</span>
            </button>
            <button
              className="dock-btn"
              onClick={() =>
                handleSendText('超棒的 SwiftUI 动画指南 https://swiftui-lab.com/animations', '7d')
              }
            >
              <span style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
                <Link2 size={15} style={{ color: 'var(--accent-cyan)' }} />
                丢一条技术文章链接
              </span>
              <span style={{ fontSize: 11, color: 'var(--text-tertiary)' }}>域名卡片</span>
            </button>
          </div>

          {/* Gesture Cheat Sheet */}
          <div
            style={{
              background: 'var(--pill-bg)',
              borderRadius: 16,
              padding: 13,
              border: '1px solid var(--glass-border)'
            }}
          >
            <div style={{ fontSize: 12, fontWeight: 700, marginBottom: 8 }}>
              推荐动手体验的交互细节
            </div>
            <div className="dock-hint-list">
              <div className="dock-hint-row">
                <span className="dock-dot" style={{ background: 'var(--accent-purple)' }} />
                <span><strong>右滑任意卡片</strong>：晶体化永久封存，永不被清理</span>
              </div>
              <div className="dock-hint-row">
                <span className="dock-dot" style={{ background: 'var(--accent-magenta)' }} />
                <span><strong>左滑卡片 / 点「一键粉碎」</strong>：粉碎过期大文件释放空间</span>
              </div>
              <div className="dock-hint-row">
                <span className="dock-dot" style={{ background: 'var(--accent-cyan)' }} />
                <span><strong>点右上角「清理舱」</strong>：3D 卡片栈左甩粉碎、右甩封存、上甩续命</span>
              </div>
              <div className="dock-hint-row">
                <span className="dock-dot" style={{ background: 'var(--accent-green)' }} />
                <span><strong>点底部「+」号</strong>：真机选文件/图片、切换 24h / 7天 / 永久</span>
              </div>
            </div>
          </div>

          <button className="dock-btn" onClick={resetDemo} style={{ justifyContent: 'center' }}>
            <RotateCcw size={14} />
            重置演示数据（重玩清理动效）
          </button>
        </aside>
      )}

      {/* Exit Fullscreen Floating Pill */}
      {fullscreen && (
        <button
          onClick={() => setFullscreen(false)}
          style={{
            position: 'fixed',
            top: 14,
            right: 14,
            zIndex: 99,
            border: '1px solid var(--glass-border-strong)',
            background: 'var(--glass-surface-strong)',
            color: 'var(--text-primary)',
            borderRadius: 999,
            padding: '7px 12px',
            fontSize: 12,
            fontWeight: 600,
            display: 'flex',
            alignItems: 'center',
            gap: 5,
            cursor: 'pointer'
          }}
        >
          <Minimize2 size={13} />
          退出全屏
        </button>
      )}
    </div>
  );
}
