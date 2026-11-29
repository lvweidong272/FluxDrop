import React from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { X, Copy, Lock, Flame, Clock, ExternalLink } from 'lucide-react';
import { TTL_PRESETS, formatMB, getItemLifeState } from '../data/mockItems';

export default function ItemDetailSheet({
  item,
  onClose,
  onUpdateTtl,
  onCopy,
  onDelete
}) {
  const life = item ? getItemLifeState(item) : null;

  return (
    <AnimatePresence>
      {item && (
        <>
          {/* Dimmed Backdrop */}
          <motion.div
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            onClick={onClose}
            style={{
              position: 'absolute',
              inset: 0,
              zIndex: 65,
              background: 'rgba(2, 5, 12, 0.54)',
              backdropFilter: 'blur(6px)'
            }}
          />

          {/* iOS Detent Bottom Sheet */}
          <motion.div
            initial={{ y: '100%' }}
            animate={{ y: 0 }}
            exit={{ y: '100%' }}
            transition={{ type: 'spring', stiffness: 360, damping: 32 }}
            style={{
              position: 'absolute',
              left: 0,
              right: 0,
              bottom: 0,
              zIndex: 68,
              maxHeight: '78%',
              borderRadius: '28px 28px 0 0',
              background: 'var(--glass-surface-strong)',
              backdropFilter: 'blur(30px) saturate(170%)',
              WebkitBackdropFilter: 'blur(30px) saturate(170%)',
              borderTop: '1px solid var(--glass-border-strong)',
              padding: '10px 18px 28px',
              display: 'flex',
              flexDirection: 'column',
              gap: 14,
              overflowY: 'auto'
            }}
          >
            {/* Grabber Handle */}
            <div
              style={{
                width: 40,
                height: 4.5,
                borderRadius: 99,
                background: 'var(--text-tertiary)',
                margin: '0 auto 4px'
              }}
            />

            {/* Title Row */}
            <div style={{ display: 'flex', alignItems: 'flex-start', justifyContent: 'space-between', gap: 10 }}>
              <div>
                <div style={{ fontSize: 16.5, fontWeight: 700, lineHeight: 1.3 }}>
                  {item.title}
                </div>
                <div style={{ fontSize: 11.5, color: 'var(--text-secondary)', marginTop: 3 }}>
                  {formatMB(item.sizeMB)} · {life.label}
                </div>
              </div>
              <button
                onClick={onClose}
                style={{
                  width: 30,
                  height: 30,
                  borderRadius: 999,
                  border: '1px solid var(--glass-border)',
                  background: 'var(--pill-bg)',
                  color: 'var(--text-primary)',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  cursor: 'pointer',
                  flexShrink: 0
                }}
              >
                <X size={15} />
              </button>
            </div>

            {/* Content Preview */}
            {item.type === 'image' && item.imageUrl && (
              <img
                src={item.imageUrl}
                alt={item.title}
                style={{
                  width: '100%',
                  maxHeight: 200,
                  objectFit: 'cover',
                  borderRadius: 16,
                  border: '1px solid var(--glass-border)'
                }}
              />
            )}

            <div
              style={{
                background: 'var(--pill-bg)',
                border: '1px solid var(--glass-border)',
                borderRadius: 16,
                padding: 13,
                fontSize: item.type === 'code' ? 22 : 13.5,
                fontFamily: item.type === 'code' ? 'var(--font-mono)' : 'var(--font-sans)',
                fontWeight: item.type === 'code' ? 700 : 400,
                color: item.type === 'code' ? 'var(--accent-cyan)' : 'var(--text-primary)',
                lineHeight: 1.6,
                whiteSpace: 'pre-wrap',
                wordBreak: 'break-word'
              }}
            >
              {item.content}
            </div>

            {/* TTL Lifecycle Switcher */}
            <div>
              <div style={{ fontSize: 11.5, fontWeight: 600, color: 'var(--text-secondary)', marginBottom: 8 }}>
                调整生命周期（防垃圾堆积）
              </div>
              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(4, 1fr)', gap: 6 }}>
                {TTL_PRESETS.map((preset) => {
                  const active =
                    (preset.id === 'forever' && item.pinned) ||
                    (!item.pinned && item.ttlHours === preset.hours);
                  return (
                    <button
                      key={preset.id}
                      onClick={() => onUpdateTtl(item.id, preset.id)}
                      style={{
                        border: active
                          ? `1px solid ${preset.id === 'forever' ? 'rgba(180,124,255,0.6)' : 'rgba(0,240,255,0.5)'}`
                          : '1px solid var(--glass-border)',
                        background: active
                          ? preset.id === 'forever'
                            ? 'var(--accent-purple-soft)'
                            : 'var(--accent-cyan-soft)'
                          : 'var(--pill-bg)',
                        color: active
                          ? preset.id === 'forever'
                            ? 'var(--accent-purple)'
                            : 'var(--accent-cyan)'
                          : 'var(--text-secondary)',
                        borderRadius: 12,
                        padding: '8px 4px',
                        fontSize: 12,
                        fontWeight: 600,
                        cursor: 'pointer',
                        display: 'flex',
                        flexDirection: 'column',
                        alignItems: 'center',
                        gap: 2
                      }}
                    >
                      <span>{preset.id === 'forever' ? '💎 永久' : preset.label}</span>
                    </button>
                  );
                })}
              </div>
            </div>

            {/* Bottom Actions */}
            <div style={{ display: 'flex', gap: 8, marginTop: 4 }}>
              <motion.button
                whileTap={{ scale: 0.95 }}
                onClick={() => onCopy(item.content, item.title)}
                style={{
                  flex: 1,
                  border: '1px solid var(--glass-border-strong)',
                  background: 'var(--glass-surface)',
                  color: 'var(--text-primary)',
                  borderRadius: 14,
                  padding: '11px 12px',
                  fontSize: 13,
                  fontWeight: 600,
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  gap: 6,
                  cursor: 'pointer'
                }}
              >
                {item.type === 'link' ? <ExternalLink size={15} /> : <Copy size={15} />}
                {item.type === 'link' ? '复制链接' : '复制内容'}
              </motion.button>

              <motion.button
                whileTap={{ scale: 0.95 }}
                onClick={() => {
                  onDelete(item.id);
                  onClose();
                }}
                style={{
                  border: '1px solid rgba(255,46,147,0.4)',
                  background: 'var(--accent-magenta-soft)',
                  color: 'var(--accent-magenta)',
                  borderRadius: 14,
                  padding: '11px 16px',
                  fontSize: 13,
                  fontWeight: 700,
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  gap: 6,
                  cursor: 'pointer'
                }}
              >
                <Flame size={15} />
                粉碎
              </motion.button>
            </div>
          </motion.div>
        </>
      )}
    </AnimatePresence>
  );
}
