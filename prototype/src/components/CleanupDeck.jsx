import React, { useState } from 'react';
import { motion, AnimatePresence, useMotionValue, useTransform } from 'framer-motion';
import {
  X,
  Lock,
  Flame,
  Clock,
  RotateCcw,
  Sparkles,
  FileText,
  Image as ImageIcon,
  Link2,
  KeyRound,
  StickyNote
} from 'lucide-react';
import { formatMB, getItemLifeState } from '../data/mockItems';

function SwipeDeckCard({ item, index, isTop, onCommit }) {
  const x = useMotionValue(0);
  const y = useMotionValue(0);
  const rotate = useTransform(x, [-220, 0, 220], [-18, 0, 18]);

  const pinOpacity = useTransform(x, [25, 110], [0, 1]);
  const burnOpacity = useTransform(x, [-25, -110], [0, 1]);
  const renewOpacity = useTransform(y, [-25, -100], [0, 1]);

  const life = getItemLifeState(item);
  const isExpired = life.status === 'expired';

  const handleDragEnd = (_, info) => {
    if (info.offset.x > 105 || info.velocity.x > 520) {
      onCommit(item, 'pin');
    } else if (info.offset.x < -105 || info.velocity.x < -520) {
      onCommit(item, 'burn');
    } else if (info.offset.y < -95 || info.velocity.y < -520) {
      onCommit(item, 'renew');
    }
  };

  const TypeIcon =
    item.type === 'file'
      ? FileText
      : item.type === 'image'
        ? ImageIcon
        : item.type === 'link'
          ? Link2
          : item.type === 'code'
            ? KeyRound
            : StickyNote;

  return (
    <motion.div
      style={{
        position: 'absolute',
        inset: 0,
        x: isTop ? x : 0,
        y: isTop ? y : index * 14,
        rotate: isTop ? rotate : 0,
        scale: 1 - index * 0.055,
        zIndex: 30 - index,
        opacity: index > 2 ? 0 : 1 - index * 0.16,
        cursor: isTop ? 'grab' : 'default'
      }}
      drag={isTop}
      dragSnapToOrigin
      dragElastic={0.85}
      onDragEnd={isTop ? handleDragEnd : undefined}
      initial={{ scale: 0.9, opacity: 0, y: 30 }}
      animate={{
        scale: 1 - index * 0.055,
        opacity: index > 2 ? 0 : 1 - index * 0.16,
        y: index * 14
      }}
      exit={{
        opacity: 0,
        scale: 0.78,
        transition: { duration: 0.24 }
      }}
      transition={{ type: 'spring', stiffness: 330, damping: 26 }}
      whileDrag={{ cursor: 'grabbing', scale: 1.02 }}
    >
      <div
        style={{
          height: '100%',
          width: '100%',
          borderRadius: 28,
          background: isExpired ? 'var(--card-expired-bg)' : 'var(--glass-surface-strong)',
          backdropFilter: 'blur(26px) saturate(165%)',
          WebkitBackdropFilter: 'blur(26px) saturate(165%)',
          border: `1px solid ${isExpired ? 'rgba(255,46,147,0.45)' : 'var(--glass-border-strong)'}`,
          boxShadow: '0 22px 50px rgba(0, 0, 0, 0.42)',
          padding: 20,
          display: 'flex',
          flexDirection: 'column',
          justifyContent: 'space-between',
          position: 'relative',
          overflow: 'hidden'
        }}
      >
        {/* Dynamic Gesture Stamps */}
        {isTop && (
          <>
            <motion.div
              style={{
                opacity: pinOpacity,
                position: 'absolute',
                top: 22,
                left: 20,
                padding: '6px 12px',
                borderRadius: 12,
                border: '2px solid var(--accent-purple)',
                background: 'rgba(180, 124, 255, 0.2)',
                color: 'var(--accent-purple)',
                fontWeight: 800,
                fontSize: 13,
                transform: 'rotate(-10deg)',
                zIndex: 10
              }}
            >
              💎 永久封存
            </motion.div>

            <motion.div
              style={{
                opacity: burnOpacity,
                position: 'absolute',
                top: 22,
                right: 20,
                padding: '6px 12px',
                borderRadius: 12,
                border: '2px solid var(--accent-magenta)',
                background: 'rgba(255, 46, 147, 0.2)',
                color: 'var(--accent-magenta)',
                fontWeight: 800,
                fontSize: 13,
                transform: 'rotate(10deg)',
                zIndex: 10
              }}
            >
              🔥 彻底粉碎
            </motion.div>

            <motion.div
              style={{
                opacity: renewOpacity,
                position: 'absolute',
                bottom: 24,
                left: '50%',
                x: '-50%',
                padding: '6px 14px',
                borderRadius: 12,
                border: '2px solid var(--accent-cyan)',
                background: 'rgba(0, 240, 255, 0.2)',
                color: 'var(--accent-cyan)',
                fontWeight: 800,
                fontSize: 13,
                zIndex: 10
              }}
            >
              ⏳ 续命 +7 天
            </motion.div>
          </>
        )}

        {/* Top Meta */}
        <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
            <span
              style={{
                width: 34,
                height: 34,
                borderRadius: 11,
                background: isExpired ? 'var(--accent-magenta-soft)' : 'var(--accent-cyan-soft)',
                color: isExpired ? 'var(--accent-magenta)' : 'var(--accent-cyan)',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center'
              }}
            >
              <TypeIcon size={17} />
            </span>
            <div>
              <div style={{ fontSize: 12, fontWeight: 700, color: 'var(--text-primary)' }}>
                {item.fileExt ? `${item.fileExt} 文件` : item.type.toUpperCase()}
              </div>
              <div style={{ fontSize: 11, color: 'var(--text-tertiary)', fontFamily: 'var(--font-mono)' }}>
                {formatMB(item.sizeMB)}
              </div>
            </div>
          </div>
          <span
            style={{
              fontSize: 11,
              fontWeight: 700,
              padding: '4px 9px',
              borderRadius: 999,
              background: isExpired ? 'var(--accent-magenta-soft)' : 'var(--accent-cyan-soft)',
              color: isExpired ? 'var(--accent-magenta)' : 'var(--accent-cyan)'
            }}
          >
            {life.label}
          </span>
        </div>

        {/* Center Preview */}
        <div style={{ flex: 1, display: 'flex', flexDirection: 'column', justifyContent: 'center', gap: 12, margin: '14px 0' }}>
          {item.type === 'image' && item.imageUrl && (
            <img
              src={item.imageUrl}
              alt={item.title}
              style={{
                width: '100%',
                height: 150,
                objectFit: 'cover',
                borderRadius: 16,
                border: '1px solid var(--glass-border)'
              }}
            />
          )}
          <div style={{ fontSize: 18, fontWeight: 700, lineHeight: 1.3, color: 'var(--text-primary)' }}>
            {item.title}
          </div>
          <div
            style={{
              fontSize: item.type === 'code' ? 26 : 13.5,
              fontFamily: item.type === 'code' ? 'var(--font-mono)' : 'var(--font-sans)',
              fontWeight: item.type === 'code' ? 700 : 400,
              color: item.type === 'code' ? 'var(--accent-cyan)' : 'var(--text-secondary)',
              lineHeight: 1.55,
              wordBreak: 'break-word'
            }}
          >
            {item.content}
          </div>
        </div>

        {/* Bottom Gesture Guide */}
        <div
          style={{
            display: 'flex',
            justifyContent: 'space-between',
            fontSize: 11,
            color: 'var(--text-tertiary)',
            paddingTop: 10,
            borderTop: '1px solid var(--glass-border)'
          }}
        >
          <span>← 左滑粉碎</span>
          <span>↑ 上滑续命</span>
          <span>右滑封存 →</span>
        </div>
      </div>
    </motion.div>
  );
}

export default function CleanupDeck({
  open,
  onClose,
  items,
  onPin,
  onBurn,
  onRenew,
  onRestoreItem
}) {
  const [history, setHistory] = useState([]);
  const [handledIds, setHandledIds] = useState([]);

  const queue = items.filter(
    (it) => !it.pinned && !handledIds.includes(it.id)
  );

  const handleCommit = (item, action) => {
    setHistory((prev) => [{ item, action }, ...prev]);
    if (action === 'pin') {
      onPin(item.id);
    } else if (action === 'burn') {
      onBurn(item.id);
    } else if (action === 'renew') {
      onRenew(item.id);
      setHandledIds((prev) => [...prev, item.id]);
    }
  };

  const handleUndo = () => {
    if (history.length === 0) return;
    const [last, ...rest] = history;
    setHistory(rest);
    if (last.action === 'renew') {
      setHandledIds((prev) => prev.filter((id) => id !== last.item.id));
    } else {
      onRestoreItem(last.item);
    }
  };

  const handleClose = () => {
    setHandledIds([]);
    setHistory([]);
    onClose();
  };

  const topItem = queue[0];

  return (
    <AnimatePresence>
      {open && (
        <motion.div
          initial={{ opacity: 0, y: '100%' }}
          animate={{ opacity: 1, y: 0 }}
          exit={{ opacity: 0, y: '100%' }}
          transition={{ type: 'spring', stiffness: 320, damping: 32 }}
          style={{
            position: 'absolute',
            inset: 0,
            zIndex: 70,
            background: 'var(--phone-bg)',
            display: 'flex',
            flexDirection: 'column',
            padding: '54px 18px 28px'
          }}
        >
          {/* Ambient Glow */}
          <div className="ambient-mesh">
            <div className="mesh-orb orb-1" />
            <div className="mesh-orb orb-2" />
          </div>

          {/* Header */}
          <div
            style={{
              position: 'relative',
              zIndex: 10,
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'space-between',
              marginBottom: 14
            }}
          >
            <div>
              <div style={{ fontSize: 19, fontWeight: 700, letterSpacing: '-0.02em' }}>
                清理舱 · Clean Sweep
              </div>
              <div style={{ fontSize: 12, color: 'var(--text-secondary)', marginTop: 2 }}>
                待整理临时碎片：{queue.length} 项
              </div>
            </div>
            <motion.button
              whileTap={{ scale: 0.88 }}
              onClick={handleClose}
              style={{
                width: 34,
                height: 34,
                borderRadius: 999,
                border: '1px solid var(--glass-border-strong)',
                background: 'var(--glass-surface)',
                color: 'var(--text-primary)',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                cursor: 'pointer'
              }}
            >
              <X size={16} />
            </motion.button>
          </div>

          {/* 3D Card Stack Area */}
          <div
            style={{
              position: 'relative',
              zIndex: 10,
              flex: 1,
              margin: '10px 4px 24px',
              minHeight: 360
            }}
          >
            <AnimatePresence>
              {queue.length > 0 ? (
                queue
                  .slice(0, 3)
                  .reverse()
                  .map((item) => {
                    const realIdx = queue.findIndex((q) => q.id === item.id);
                    return (
                      <SwipeDeckCard
                        key={item.id}
                        item={item}
                        index={realIdx}
                        isTop={realIdx === 0}
                        onCommit={handleCommit}
                      />
                    );
                  })
              ) : (
                <motion.div
                  key="all-clean"
                  initial={{ opacity: 0, scale: 0.88 }}
                  animate={{ opacity: 1, scale: 1 }}
                  transition={{ type: 'spring', stiffness: 300, damping: 24 }}
                  className="glass-panel"
                  style={{
                    height: '100%',
                    borderRadius: 28,
                    display: 'flex',
                    flexDirection: 'column',
                    alignItems: 'center',
                    justifyContent: 'center',
                    textAlign: 'center',
                    padding: 28,
                    gap: 14
                  }}
                >
                  <motion.div
                    animate={{ rotate: [0, 8, -8, 0], scale: [1, 1.08, 1] }}
                    transition={{ duration: 2.2, repeat: Infinity, repeatDelay: 1 }}
                    style={{
                      width: 66,
                      height: 66,
                      borderRadius: 22,
                      background: 'linear-gradient(135deg, var(--accent-cyan-soft), var(--accent-purple-soft))',
                      border: '1px solid rgba(0, 240, 255, 0.4)',
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'center',
                      boxShadow: 'var(--shadow-glow-cyan)'
                    }}
                  >
                    <Sparkles size={30} style={{ color: 'var(--accent-cyan)' }} />
                  </motion.div>
                  <div style={{ fontSize: 19, fontWeight: 700 }}>舱内已清空 · 零冗余</div>
                  <div style={{ fontSize: 13, color: 'var(--text-secondary)', lineHeight: 1.5 }}>
                    所有临时文件与碎片都已整理完毕，
                    <br />
                    主列表只保留高价值内容。
                  </div>
                  <motion.button
                    whileTap={{ scale: 0.94 }}
                    onClick={handleClose}
                    style={{
                      marginTop: 8,
                      border: 'none',
                      background: 'linear-gradient(135deg, var(--accent-cyan), var(--accent-purple))',
                      color: '#04070f',
                      fontWeight: 700,
                      fontSize: 13.5,
                      padding: '10px 24px',
                      borderRadius: 999,
                      cursor: 'pointer'
                    }}
                  >
                    返回闪存舱
                  </motion.button>
                </motion.div>
              )}
            </AnimatePresence>
          </div>

          {/* Tactile Bottom Action Bar */}
          <div
            style={{
              position: 'relative',
              zIndex: 10,
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              gap: 16
            }}
          >
            <motion.button
              whileTap={{ scale: 0.88 }}
              disabled={history.length === 0}
              onClick={handleUndo}
              title="撤回上一步"
              style={{
                width: 44,
                height: 44,
                borderRadius: 999,
                border: '1px solid var(--glass-border-strong)',
                background: 'var(--glass-surface)',
                color: history.length ? 'var(--text-primary)' : 'var(--text-tertiary)',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                cursor: history.length ? 'pointer' : 'default',
                opacity: history.length ? 1 : 0.45
              }}
            >
              <RotateCcw size={17} />
            </motion.button>

            <motion.button
              whileTap={{ scale: 0.88 }}
              disabled={!topItem}
              onClick={() => topItem && handleCommit(topItem, 'burn')}
              title="粉碎"
              style={{
                width: 56,
                height: 56,
                borderRadius: 999,
                border: '1px solid rgba(255,46,147,0.45)',
                background: 'var(--accent-magenta-soft)',
                color: 'var(--accent-magenta)',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                cursor: topItem ? 'pointer' : 'default',
                boxShadow: topItem ? 'var(--shadow-glow-magenta)' : 'none',
                opacity: topItem ? 1 : 0.4
              }}
            >
              <Flame size={23} />
            </motion.button>

            <motion.button
              whileTap={{ scale: 0.88 }}
              disabled={!topItem}
              onClick={() => topItem && handleCommit(topItem, 'renew')}
              title="续命 7 天"
              style={{
                width: 48,
                height: 48,
                borderRadius: 999,
                border: '1px solid rgba(0,240,255,0.45)',
                background: 'var(--accent-cyan-soft)',
                color: 'var(--accent-cyan)',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                cursor: topItem ? 'pointer' : 'default',
                opacity: topItem ? 1 : 0.4
              }}
            >
              <Clock size={20} />
            </motion.button>

            <motion.button
              whileTap={{ scale: 0.88 }}
              disabled={!topItem}
              onClick={() => topItem && handleCommit(topItem, 'pin')}
              title="永久封存"
              style={{
                width: 56,
                height: 56,
                borderRadius: 999,
                border: '1px solid rgba(180,124,255,0.48)',
                background: 'var(--accent-purple-soft)',
                color: 'var(--accent-purple)',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                cursor: topItem ? 'pointer' : 'default',
                boxShadow: topItem ? 'var(--shadow-glow-purple)' : 'none',
                opacity: topItem ? 1 : 0.4
              }}
            >
              <Lock size={22} />
            </motion.button>
          </div>
        </motion.div>
      )}
    </AnimatePresence>
  );
}
