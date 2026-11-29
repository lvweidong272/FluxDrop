import React from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import {
  Search,
  X,
  Sun,
  Moon,
  Sparkles,
  Flame,
  Layers
} from 'lucide-react';
import { formatMB, getItemLifeState } from '../data/mockItems';

export default function StorageHeader({
  items,
  theme,
  onToggleTheme,
  searchOpen,
  setSearchOpen,
  searchQuery,
  setSearchQuery,
  onOpenCleanup,
  onPurgeExpired
}) {
  const now = Date.now();
  let pinnedMB = 0;
  let tempMB = 0;
  let expiredMB = 0;
  let expiredCount = 0;
  let cleanableCount = 0;

  for (const item of items) {
    const life = getItemLifeState(item, now);
    if (life.status === 'pinned') {
      pinnedMB += item.sizeMB;
    } else if (life.status === 'expired') {
      expiredMB += item.sizeMB;
      expiredCount += 1;
      cleanableCount += 1;
    } else {
      tempMB += item.sizeMB;
      cleanableCount += 1;
    }
  }

  const totalMB = Math.max(0.01, pinnedMB + tempMB + expiredMB);
  const pinnedPct = Math.min(100, (pinnedMB / totalMB) * 100);
  const tempPct = Math.min(100 - pinnedPct, (tempMB / totalMB) * 100);
  const expiredPct = Math.max(0, 100 - pinnedPct - tempPct);

  return (
    <div style={{ position: 'relative', zIndex: 25, padding: '2px 14px 6px', flexShrink: 0 }}>
      {/* Top Action Row */}
      <div
        style={{
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          marginBottom: 10
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
          <motion.div
            whileTap={{ scale: 0.92 }}
            style={{
              width: 30,
              height: 30,
              borderRadius: 10,
              background:
                theme === 'cyber'
                  ? 'linear-gradient(135deg, rgba(0,240,255,0.22), rgba(180,124,255,0.28))'
                  : 'linear-gradient(135deg, rgba(0,122,255,0.16), rgba(124,58,237,0.18))',
              border: '1px solid var(--glass-border-strong)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              boxShadow: 'var(--shadow-glow-cyan)'
            }}
          >
            <Sparkles size={15} style={{ color: 'var(--accent-cyan)' }} />
          </motion.div>
          <div>
            <div
              style={{
                fontSize: 18,
                fontWeight: 700,
                letterSpacing: '-0.03em',
                lineHeight: 1.05,
                display: 'flex',
                alignItems: 'center',
                gap: 6
              }}
            >
              FluxDrop
              <span
                style={{
                  fontSize: 10,
                  fontWeight: 600,
                  color: 'var(--accent-cyan)',
                  background: 'var(--accent-cyan-soft)',
                  padding: '2px 6px',
                  borderRadius: 6,
                  letterSpacing: '0.02em'
                }}
              >
                闪存舱
              </span>
            </div>
          </div>
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: 7 }}>
          {/* Search Toggle */}
          <motion.button
            whileTap={{ scale: 0.9 }}
            onClick={() => {
              if (searchOpen) setSearchQuery('');
              setSearchOpen(!searchOpen);
            }}
            aria-label="搜索"
            style={{
              width: 33,
              height: 33,
              borderRadius: 999,
              border: '1px solid var(--glass-border)',
              background: searchOpen ? 'var(--accent-cyan-soft)' : 'var(--glass-surface)',
              color: searchOpen ? 'var(--accent-cyan)' : 'var(--text-primary)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              cursor: 'pointer'
            }}
          >
            {searchOpen ? <X size={15} /> : <Search size={15} />}
          </motion.button>

          {/* Theme Toggle */}
          <motion.button
            whileTap={{ scale: 0.9, rotate: 20 }}
            onClick={onToggleTheme}
            aria-label="切换主题"
            style={{
              width: 33,
              height: 33,
              borderRadius: 999,
              border: '1px solid var(--glass-border)',
              background: 'var(--glass-surface)',
              color: theme === 'cyber' ? 'var(--accent-purple)' : 'var(--accent-amber)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              cursor: 'pointer'
            }}
          >
            <AnimatePresence mode="wait">
              <motion.span
                key={theme}
                initial={{ opacity: 0, rotate: -45, scale: 0.7 }}
                animate={{ opacity: 1, rotate: 0, scale: 1 }}
                exit={{ opacity: 0, rotate: 45, scale: 0.7 }}
                transition={{ duration: 0.2 }}
                style={{ display: 'flex' }}
              >
                {theme === 'cyber' ? <Moon size={15} /> : <Sun size={15} />}
              </motion.span>
            </AnimatePresence>
          </motion.button>

          {/* Cleanup Deck Trigger */}
          <motion.button
            whileTap={{ scale: 0.93 }}
            onClick={onOpenCleanup}
            style={{
              height: 33,
              padding: '0 11px',
              borderRadius: 999,
              border:
                cleanableCount > 0
                  ? '1px solid rgba(0, 240, 255, 0.35)'
                  : '1px solid var(--glass-border)',
              background:
                cleanableCount > 0
                  ? 'linear-gradient(135deg, var(--accent-cyan-soft), var(--accent-purple-soft))'
                  : 'var(--glass-surface)',
              color: 'var(--text-primary)',
              fontSize: 12,
              fontWeight: 600,
              display: 'flex',
              alignItems: 'center',
              gap: 5,
              cursor: 'pointer',
              boxShadow: cleanableCount > 0 ? 'var(--shadow-glow-cyan)' : 'none'
            }}
          >
            <Layers size={13} style={{ color: 'var(--accent-cyan)' }} />
            <span>清理舱</span>
            {cleanableCount > 0 && (
              <span
                style={{
                  minWidth: 17,
                  height: 17,
                  padding: '0 4px',
                  borderRadius: 999,
                  background: expiredCount > 0 ? 'var(--accent-magenta)' : 'var(--accent-cyan)',
                  color: '#04070d',
                  fontSize: 10.5,
                  fontWeight: 800,
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center'
                }}
              >
                {cleanableCount}
              </span>
            )}
          </motion.button>
        </div>
      </div>

      {/* Expandable Search Bar */}
      <AnimatePresence>
        {searchOpen && (
          <motion.div
            initial={{ height: 0, opacity: 0, marginBottom: 0 }}
            animate={{ height: 40, opacity: 1, marginBottom: 9 }}
            exit={{ height: 0, opacity: 0, marginBottom: 0 }}
            transition={{ type: 'spring', stiffness: 420, damping: 32 }}
            style={{ overflow: 'hidden' }}
          >
            <div
              className="glass-panel"
              style={{
                height: 38,
                borderRadius: 13,
                padding: '0 12px',
                display: 'flex',
                alignItems: 'center',
                gap: 8
              }}
            >
              <Search size={14} style={{ color: 'var(--accent-cyan)', flexShrink: 0 }} />
              <input
                autoFocus
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                placeholder="秒搜文字、文件名、验证码、标签..."
                style={{
                  flex: 1,
                  border: 'none',
                  outline: 'none',
                  background: 'transparent',
                  color: 'var(--text-primary)',
                  fontSize: 13,
                  fontFamily: 'var(--font-sans)'
                }}
              />
              {searchQuery && (
                <button
                  onClick={() => setSearchQuery('')}
                  style={{
                    border: 'none',
                    background: 'transparent',
                    color: 'var(--text-tertiary)',
                    cursor: 'pointer',
                    display: 'flex'
                  }}
                >
                  <X size={14} />
                </button>
              )}
            </div>
          </motion.div>
        )}
      </AnimatePresence>

      {/* Storage Health Meter Card */}
      <div
        className="glass-panel"
        style={{
          borderRadius: 18,
          padding: '10px 12px',
          boxShadow: 'var(--shadow-card)'
        }}
      >
        <div
          style={{
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            marginBottom: 7
          }}
        >
          <div style={{ display: 'flex', alignItems: 'baseline', gap: 6 }}>
            <span style={{ fontSize: 11.5, color: 'var(--text-secondary)', fontWeight: 500 }}>
              舱内占用
            </span>
            <motion.span
              key={totalMB.toFixed(1)}
              initial={{ opacity: 0.5, y: -3 }}
              animate={{ opacity: 1, y: 0 }}
              style={{
                fontSize: 13.5,
                fontWeight: 700,
                fontFamily: 'var(--font-mono)',
                color: 'var(--text-primary)'
              }}
            >
              {formatMB(items.length === 0 ? 0 : totalMB)}
            </motion.span>
            <span style={{ fontSize: 11, color: 'var(--text-tertiary)' }}>
              · {items.length} 条记录
            </span>
          </div>

          <AnimatePresence mode="wait">
            {expiredCount > 0 ? (
              <motion.button
                key="purge-btn"
                initial={{ opacity: 0, scale: 0.82 }}
                animate={{ opacity: 1, scale: 1 }}
                exit={{ opacity: 0, scale: 0.75 }}
                whileTap={{ scale: 0.92 }}
                onClick={onPurgeExpired}
                style={{
                  border: '1px solid rgba(255, 46, 147, 0.45)',
                  background: 'var(--accent-magenta-soft)',
                  color: 'var(--accent-magenta)',
                  borderRadius: 999,
                  padding: '3px 9px',
                  fontSize: 11,
                  fontWeight: 700,
                  display: 'flex',
                  alignItems: 'center',
                  gap: 4,
                  cursor: 'pointer',
                  boxShadow: 'var(--shadow-glow-magenta)'
                }}
              >
                <Flame size={11} />
                一键粉碎 ({expiredCount})
              </motion.button>
            ) : (
              <motion.span
                key="healthy"
                initial={{ opacity: 0 }}
                animate={{ opacity: 1 }}
                style={{
                  fontSize: 11,
                  fontWeight: 600,
                  color: 'var(--accent-green)',
                  display: 'flex',
                  alignItems: 'center',
                  gap: 4
                }}
              >
                <span
                  style={{
                    width: 6,
                    height: 6,
                    borderRadius: 99,
                    background: 'var(--accent-green)',
                    boxShadow: '0 0 8px var(--accent-green)'
                  }}
                />
                零过期冗余
              </motion.span>
            )}
          </AnimatePresence>
        </div>

        {/* Multi-segment Neon Energy Bar */}
        <div
          style={{
            height: 5,
            borderRadius: 999,
            background: 'var(--pill-bg)',
            overflow: 'hidden',
            display: 'flex',
            gap: 2
          }}
        >
          <motion.div
            animate={{ width: `${items.length ? pinnedPct : 0}%` }}
            transition={{ type: 'spring', stiffness: 220, damping: 28 }}
            style={{
              height: '100%',
              background: 'var(--accent-purple)',
              borderRadius: 999
            }}
          />
          <motion.div
            animate={{ width: `${items.length ? tempPct : 0}%` }}
            transition={{ type: 'spring', stiffness: 220, damping: 28 }}
            style={{
              height: '100%',
              background: 'var(--accent-cyan)',
              borderRadius: 999
            }}
          />
          <motion.div
            animate={{ width: `${items.length ? expiredPct : 0}%` }}
            transition={{ type: 'spring', stiffness: 220, damping: 28 }}
            style={{
              height: '100%',
              background: 'var(--accent-magenta)',
              borderRadius: 999
            }}
          />
        </div>

        {/* Tiny Legend */}
        <div
          style={{
            display: 'flex',
            justifyContent: 'space-between',
            marginTop: 6,
            fontSize: 10.5,
            color: 'var(--text-tertiary)'
          }}
        >
          <span style={{ display: 'flex', alignItems: 'center', gap: 4 }}>
            <i style={{ width: 6, height: 6, borderRadius: 99, background: 'var(--accent-purple)', display: 'inline-block' }} />
            封存 {formatMB(pinnedMB)}
          </span>
          <span style={{ display: 'flex', alignItems: 'center', gap: 4 }}>
            <i style={{ width: 6, height: 6, borderRadius: 99, background: 'var(--accent-cyan)', display: 'inline-block' }} />
            暂存 {formatMB(tempMB)}
          </span>
          <span style={{ display: 'flex', alignItems: 'center', gap: 4 }}>
            <i style={{ width: 6, height: 6, borderRadius: 99, background: 'var(--accent-magenta)', display: 'inline-block' }} />
            过期 {formatMB(expiredMB)}
          </span>
        </div>
      </div>
    </div>
  );
}
