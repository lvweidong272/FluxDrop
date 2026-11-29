import React, { useState } from 'react';
import { motion, useMotionValue, useTransform } from 'framer-motion';
import {
  FileText,
  Image as ImageIcon,
  Link2,
  KeyRound,
  StickyNote,
  Lock,
  Flame,
  Clock,
  Copy,
  Check,
  ExternalLink,
  Film,
  Archive
} from 'lucide-react';
import { formatMB, formatRelativeTime, getItemLifeState } from '../data/mockItems';

function getFileIcon(ext = '') {
  const upper = ext.toUpperCase();
  if (['MP4', 'MOV', 'MKV'].includes(upper)) return Film;
  if (['ZIP', 'RAR', '7Z', 'TAR'].includes(upper)) return Archive;
  return FileText;
}

export default function DropCard({
  item,
  isNew,
  onSelect,
  onTogglePin,
  onRenew,
  onDelete,
  onCopy
}) {
  const [copied, setCopied] = useState(false);
  const dragX = useMotionValue(0);
  const life = getItemLifeState(item);

  // Reveal swipe action opacities smoothly
  const rightRevealOpacity = useTransform(dragX, [12, 76], [0, 1]);
  const rightRevealScale = useTransform(dragX, [12, 86], [0.72, 1.04]);
  const leftRevealOpacity = useTransform(dragX, [-12, -76], [0, 1]);
  const leftRevealScale = useTransform(dragX, [-12, -86], [0.72, 1.04]);

  const handleDragEnd = (_, info) => {
    if (info.offset.x > 82) {
      onTogglePin(item.id);
    } else if (info.offset.x < -92) {
      onDelete(item.id);
    }
  };

  const handleCopyClick = (e) => {
    e.stopPropagation();
    setCopied(true);
    onCopy(item.content, item.title);
    setTimeout(() => setCopied(false), 1600);
  };

  const isPinned = life.status === 'pinned';
  const isExpired = life.status === 'expired';
  const isUrgent = life.status === 'urgent';

  const ttlColor = isPinned
    ? 'var(--accent-purple)'
    : isExpired || isUrgent
      ? 'var(--accent-magenta)'
      : 'var(--accent-cyan)';

  const cardBackground = isPinned
    ? 'var(--card-pinned-bg)'
    : isExpired
      ? 'var(--card-expired-bg)'
      : 'var(--card-bg)';

  const borderColor = isPinned
    ? 'rgba(180, 124, 255, 0.36)'
    : isExpired
      ? 'rgba(255, 46, 147, 0.42)'
      : 'var(--glass-border)';

  const TypeIcon =
    item.type === 'file'
      ? getFileIcon(item.fileExt)
      : item.type === 'image'
        ? ImageIcon
        : item.type === 'link'
          ? Link2
          : item.type === 'code'
            ? KeyRound
            : StickyNote;

  return (
    <motion.div
      layout
      initial={isNew ? { opacity: 0, y: 42, scale: 0.9 } : { opacity: 0, y: 14, scale: 0.97 }}
      animate={{ opacity: 1, y: 0, scale: 1 }}
      exit={{
        opacity: 0,
        scale: 0.78,
        y: -8,
        filter: 'blur(6px)',
        transition: { duration: 0.28, ease: [0.32, 0, 0.67, 0] }
      }}
      transition={{ type: 'spring', stiffness: 360, damping: 28, mass: 0.85 }}
      style={{ position: 'relative', borderRadius: 20 }}
    >
      {/* Underlying Swipe Action Indicators */}
      <div
        style={{
          position: 'absolute',
          inset: 0,
          borderRadius: 20,
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          padding: '0 18px',
          pointerEvents: 'none'
        }}
      >
        <motion.div
          style={{
            opacity: rightRevealOpacity,
            scale: rightRevealScale,
            display: 'flex',
            alignItems: 'center',
            gap: 6,
            color: 'var(--accent-purple)',
            fontSize: 12.5,
            fontWeight: 700
          }}
        >
          <span
            style={{
              width: 34,
              height: 34,
              borderRadius: 999,
              background: 'var(--accent-purple-soft)',
              border: '1px solid rgba(180,124,255,0.45)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              boxShadow: 'var(--shadow-glow-purple)'
            }}
          >
            <Lock size={15} />
          </span>
          {isPinned ? '解除封存' : '永久封存'}
        </motion.div>

        <motion.div
          style={{
            opacity: leftRevealOpacity,
            scale: leftRevealScale,
            display: 'flex',
            alignItems: 'center',
            gap: 6,
            color: 'var(--accent-magenta)',
            fontSize: 12.5,
            fontWeight: 700
          }}
        >
          松手粉碎
          <span
            style={{
              width: 34,
              height: 34,
              borderRadius: 999,
              background: 'var(--accent-magenta-soft)',
              border: '1px solid rgba(255,46,147,0.45)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              boxShadow: 'var(--shadow-glow-magenta)'
            }}
          >
            <Flame size={15} />
          </span>
        </motion.div>
      </div>

      {/* Foreground Draggable Card */}
      <motion.div
        drag="x"
        dragConstraints={{ left: -120, right: 112 }}
        dragElastic={0.18}
        dragSnapToOrigin
        style={{
          x: dragX,
          position: 'relative',
          borderRadius: 20,
          background: cardBackground,
          backdropFilter: 'blur(22px) saturate(150%)',
          WebkitBackdropFilter: 'blur(22px) saturate(150%)',
          border: `1px solid ${borderColor}`,
          boxShadow: 'var(--shadow-card)',
          overflow: 'hidden',
          cursor: 'pointer'
        }}
        className={isUrgent ? 'card-urgent-pulse' : ''}
        onDragEnd={handleDragEnd}
        whileTap={{ scale: 0.985 }}
        onClick={() => onSelect(item)}
      >
        {/* Shimmer Beam on Newly Launched Cards */}
        {isNew && <div className="card-shimmer-beam" />}

        <div style={{ padding: '12px 13px 11px' }}>
          {/* Top Metadata Row */}
          <div
            style={{
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'space-between',
              marginBottom: 7
            }}
          >
            <div style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
              <span
                style={{
                  width: 24,
                  height: 24,
                  borderRadius: 8,
                  background: isPinned
                    ? 'var(--accent-purple-soft)'
                    : isExpired
                      ? 'var(--accent-magenta-soft)'
                      : 'var(--accent-cyan-soft)',
                  color: ttlColor,
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center'
                }}
              >
                <TypeIcon size={13} />
              </span>
              <span style={{ fontSize: 11, fontWeight: 600, color: 'var(--text-secondary)' }}>
                {item.type === 'file'
                  ? `${item.fileExt || 'FILE'} 文件`
                  : item.type === 'image'
                    ? '图片截图'
                    : item.type === 'link'
                      ? item.domain || '网页链接'
                      : item.type === 'code'
                        ? '快捷码'
                        : '闪念笔记'}
              </span>
              <span style={{ fontSize: 10.5, color: 'var(--text-tertiary)' }}>
                · {formatRelativeTime(item.createdAt)}
              </span>
            </div>

            {/* Life Badge */}
            <div style={{ display: 'flex', alignItems: 'center', gap: 5 }}>
              {item.uploading && (
                <span
                  style={{
                    fontSize: 10.5,
                    fontWeight: 600,
                    color: 'var(--accent-cyan)',
                    fontFamily: 'var(--font-mono)'
                  }}
                >
                  {item.uploadProgress}%
                </span>
              )}
              <span
                style={{
                  fontSize: 10.5,
                  fontWeight: 600,
                  padding: '2px 7px',
                  borderRadius: 999,
                  background: isPinned
                    ? 'var(--accent-purple-soft)'
                    : isExpired || isUrgent
                      ? 'var(--accent-magenta-soft)'
                      : 'var(--pill-bg)',
                  color: ttlColor,
                  display: 'flex',
                  alignItems: 'center',
                  gap: 3
                }}
              >
                {isPinned && <Lock size={9.5} />}
                {life.label}
              </span>
            </div>
          </div>

          {/* Card Body by Type */}
          {item.type === 'code' ? (
            <div
              style={{
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'space-between',
                gap: 10,
                background: 'var(--pill-bg)',
                borderRadius: 13,
                padding: '9px 11px',
                border: '1px solid var(--glass-border)'
              }}
            >
              <div style={{ minWidth: 0 }}>
                <div style={{ fontSize: 11.5, color: 'var(--text-secondary)', marginBottom: 2 }}>
                  {item.title}
                </div>
                <div
                  style={{
                    fontSize: 20,
                    fontWeight: 700,
                    fontFamily: 'var(--font-mono)',
                    letterSpacing: '0.06em',
                    color: 'var(--accent-cyan)'
                  }}
                >
                  {item.content}
                </div>
              </div>
              <motion.button
                whileTap={{ scale: 0.88 }}
                onClick={handleCopyClick}
                style={{
                  border: '1px solid var(--glass-border-strong)',
                  background: copied ? 'rgba(44, 245, 155, 0.16)' : 'var(--glass-surface-strong)',
                  color: copied ? 'var(--accent-green)' : 'var(--text-primary)',
                  borderRadius: 11,
                  padding: '7px 11px',
                  fontSize: 12,
                  fontWeight: 600,
                  display: 'flex',
                  alignItems: 'center',
                  gap: 5,
                  cursor: 'pointer',
                  flexShrink: 0
                }}
              >
                {copied ? <Check size={13} /> : <Copy size={13} />}
                {copied ? '已复制' : '复制'}
              </motion.button>
            </div>
          ) : item.type === 'file' ? (
            <div style={{ display: 'flex', alignItems: 'center', gap: 11 }}>
              {/* File Extension Neon Badge or Circular Progress */}
              <div
                style={{
                  width: 44,
                  height: 44,
                  borderRadius: 13,
                  background: isExpired
                    ? 'var(--accent-magenta-soft)'
                    : 'linear-gradient(145deg, var(--accent-cyan-soft), var(--accent-purple-soft))',
                  border: `1px solid ${isExpired ? 'rgba(255,46,147,0.35)' : 'rgba(0,240,255,0.28)'}`,
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  flexShrink: 0,
                  position: 'relative'
                }}
              >
                {item.uploading ? (
                  <svg width="34" height="34" viewBox="0 0 36 36">
                    <circle
                      cx="18"
                      cy="18"
                      r="14"
                      fill="none"
                      stroke="rgba(255,255,255,0.12)"
                      strokeWidth="3"
                    />
                    <motion.circle
                      cx="18"
                      cy="18"
                      r="14"
                      fill="none"
                      stroke="var(--accent-cyan)"
                      strokeWidth="3"
                      strokeLinecap="round"
                      strokeDasharray={88}
                      strokeDashoffset={88 - (88 * (item.uploadProgress || 0)) / 100}
                      transform="rotate(-90 18 18)"
                    />
                  </svg>
                ) : (
                  <span
                    style={{
                      fontSize: 11,
                      fontWeight: 800,
                      fontFamily: 'var(--font-mono)',
                      color: ttlColor
                    }}
                  >
                    {(item.fileExt || 'DOC').slice(0, 4)}
                  </span>
                )}
              </div>
              <div style={{ flex: 1, minWidth: 0 }}>
                <div
                  style={{
                    fontSize: 13.5,
                    fontWeight: 600,
                    color: 'var(--text-primary)',
                    whiteSpace: 'nowrap',
                    overflow: 'hidden',
                    textOverflow: 'ellipsis'
                  }}
                >
                  {item.title}
                </div>
                <div
                  style={{
                    fontSize: 11.5,
                    color: 'var(--text-secondary)',
                    marginTop: 2,
                    display: 'flex',
                    alignItems: 'center',
                    gap: 8
                  }}
                >
                  <span style={{ fontFamily: 'var(--font-mono)', fontWeight: 600, whiteSpace: 'nowrap', flexShrink: 0 }}>
                    {formatMB(item.sizeMB)}
                  </span>
                  <span
                    style={{
                      whiteSpace: 'nowrap',
                      overflow: 'hidden',
                      textOverflow: 'ellipsis'
                    }}
                  >
                    {item.content}
                  </span>
                </div>
              </div>
            </div>
          ) : item.type === 'image' ? (
            <div>
              <div
                style={{
                  position: 'relative',
                  borderRadius: 13,
                  overflow: 'hidden',
                  border: '1px solid var(--glass-border)',
                  marginBottom: 7,
                  maxHeight: 152,
                  background: '#0b0e18'
                }}
              >
                <img
                  src={item.imageUrl}
                  alt={item.title}
                  style={{
                    width: '100%',
                    height: 146,
                    objectFit: 'cover',
                    display: 'block'
                  }}
                />
                <div
                  style={{
                    position: 'absolute',
                    right: 8,
                    bottom: 8,
                    padding: '2px 7px',
                    borderRadius: 999,
                    background: 'rgba(6, 9, 16, 0.72)',
                    backdropFilter: 'blur(8px)',
                    color: '#f8fafc',
                    fontSize: 10.5,
                    fontFamily: 'var(--font-mono)'
                  }}
                >
                  {formatMB(item.sizeMB)}
                </div>
              </div>
              <div style={{ fontSize: 13, fontWeight: 600, color: 'var(--text-primary)' }}>
                {item.title}
              </div>
              {item.content && (
                <div style={{ fontSize: 11.5, color: 'var(--text-secondary)', marginTop: 2 }}>
                  {item.content}
                </div>
              )}
            </div>
          ) : item.type === 'link' ? (
            <div style={{ display: 'flex', alignItems: 'flex-start', justifyContent: 'space-between', gap: 10 }}>
              <div style={{ minWidth: 0 }}>
                <div style={{ fontSize: 13.5, fontWeight: 600, color: 'var(--text-primary)', lineHeight: 1.35 }}>
                  {item.title}
                </div>
                <div
                  style={{
                    fontSize: 11.5,
                    color: 'var(--text-secondary)',
                    marginTop: 3,
                    lineHeight: 1.4
                  }}
                >
                  {item.subtitle || item.content}
                </div>
              </div>
              <span
                style={{
                  width: 30,
                  height: 30,
                  borderRadius: 10,
                  background: 'var(--pill-bg)',
                  color: 'var(--accent-cyan)',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  flexShrink: 0
                }}
              >
                <ExternalLink size={14} />
              </span>
            </div>
          ) : (
            <div>
              <div style={{ fontSize: 13.5, fontWeight: 600, color: 'var(--text-primary)', marginBottom: 4 }}>
                {item.title}
              </div>
              <div
                style={{
                  fontSize: 12.5,
                  color: 'var(--text-secondary)',
                  lineHeight: 1.5,
                  whiteSpace: 'pre-line',
                  display: '-webkit-box',
                  WebkitLineClamp: 3,
                  WebkitBoxOrient: 'vertical',
                  overflow: 'hidden'
                }}
              >
                {item.content}
              </div>
            </div>
          )}

          {/* Quick Inline Footer Actions for Expired Items */}
          {isExpired && (
            <div
              style={{
                display: 'flex',
                gap: 7,
                marginTop: 9,
                paddingTop: 8,
                borderTop: '1px solid var(--glass-border)'
              }}
            >
              <button
                onClick={(e) => {
                  e.stopPropagation();
                  onRenew(item.id);
                }}
                style={{
                  flex: 1,
                  border: '1px solid var(--glass-border-strong)',
                  background: 'var(--pill-bg)',
                  color: 'var(--text-primary)',
                  borderRadius: 10,
                  padding: '5px 0',
                  fontSize: 11.5,
                  fontWeight: 600,
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  gap: 4,
                  cursor: 'pointer'
                }}
              >
                <Clock size={12} style={{ color: 'var(--accent-cyan)' }} />
                续命 7 天
              </button>
              <button
                onClick={(e) => {
                  e.stopPropagation();
                  onDelete(item.id);
                }}
                style={{
                  flex: 1,
                  border: '1px solid rgba(255,46,147,0.4)',
                  background: 'var(--accent-magenta-soft)',
                  color: 'var(--accent-magenta)',
                  borderRadius: 10,
                  padding: '5px 0',
                  fontSize: 11.5,
                  fontWeight: 700,
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  gap: 4,
                  cursor: 'pointer'
                }}
              >
                <Flame size={12} />
                立即粉碎
              </button>
            </div>
          )}
        </div>

        {/* Razor-thin Bottom TTL Energy Decay Line */}
        <div
          style={{
            height: 2.5,
            width: '100%',
            background: 'rgba(255,255,255,0.05)',
            position: 'relative'
          }}
        >
          <motion.div
            initial={false}
            animate={{ width: `${Math.round(life.ratio * 100)}%` }}
            transition={{ type: 'spring', stiffness: 200, damping: 26 }}
            style={{
              height: '100%',
              background: isPinned
                ? 'linear-gradient(90deg, var(--accent-purple), var(--accent-cyan))'
                : ttlColor,
              boxShadow: `0 0 10px ${ttlColor}`
            }}
          />
        </div>
      </motion.div>
    </motion.div>
  );
}
