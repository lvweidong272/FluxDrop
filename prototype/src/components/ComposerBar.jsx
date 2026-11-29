import React, { useRef, useState } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import {
  Plus,
  ArrowUp,
  FileUp,
  ImagePlus,
  ClipboardPaste,
  Zap,
  Lock
} from 'lucide-react';
import { TTL_PRESETS } from '../data/mockItems';

export default function ComposerBar({
  defaultTtl,
  setDefaultTtl,
  onSendText,
  onSendFile,
  onSendImage,
  onPasteClipboard
}) {
  const [text, setText] = useState('');
  const [trayOpen, setTrayOpen] = useState(false);
  const fileInputRef = useRef(null);
  const imgInputRef = useRef(null);

  const handleSubmit = (e) => {
    e?.preventDefault();
    if (!text.trim()) return;
    onSendText(text, defaultTtl);
    setText('');
    setTrayOpen(false);
  };

  const handleKeyDown = (e) => {
    if (e.key === 'Enter' && !e.shiftKey) {
      e.preventDefault();
      handleSubmit();
    }
  };

  const handleFileChange = (e) => {
    const file = e.target.files?.[0];
    if (file) {
      onSendFile(file, defaultTtl);
      setTrayOpen(false);
    }
    e.target.value = '';
  };

  const handleImageChange = (e) => {
    const file = e.target.files?.[0];
    if (file) {
      onSendImage(file, defaultTtl);
      setTrayOpen(false);
    }
    e.target.value = '';
  };

  const activeTtlObj = TTL_PRESETS.find((t) => t.id === defaultTtl) || TTL_PRESETS[0];
  const isForever = defaultTtl === 'forever';

  return (
    <div
      style={{
        position: 'absolute',
        left: 0,
        right: 0,
        bottom: 0,
        zIndex: 35,
        padding: '0 12px 22px',
        background:
          'linear-gradient(to top, var(--phone-bg) 52%, transparent 100%)',
        pointerEvents: 'none'
      }}
    >
      {/* Hidden Real OS Pickers */}
      <input
        ref={fileInputRef}
        type="file"
        onChange={handleFileChange}
        style={{ display: 'none' }}
      />
      <input
        ref={imgInputRef}
        type="file"
        accept="image/*"
        onChange={handleImageChange}
        style={{ display: 'none' }}
      />

      <div style={{ pointerEvents: 'auto' }}>
        {/* Elastic Frosted Attachment + TTL Tray */}
        <AnimatePresence>
          {trayOpen && (
            <motion.div
              initial={{ opacity: 0, y: 18, scale: 0.94 }}
              animate={{ opacity: 1, y: 0, scale: 1 }}
              exit={{ opacity: 0, y: 14, scale: 0.95 }}
              transition={{ type: 'spring', stiffness: 420, damping: 28 }}
              className="glass-panel"
              style={{
                borderRadius: 22,
                padding: 12,
                marginBottom: 8,
                boxShadow: 'var(--shadow-card)'
              }}
            >
              {/* Action Tiles */}
              <div
                style={{
                  display: 'grid',
                  gridTemplateColumns: 'repeat(3, 1fr)',
                  gap: 8,
                  marginBottom: 10
                }}
              >
                <motion.button
                  whileTap={{ scale: 0.93 }}
                  onClick={() => fileInputRef.current?.click()}
                  style={{
                    border: '1px solid var(--glass-border-strong)',
                    background: 'var(--accent-cyan-soft)',
                    borderRadius: 15,
                    padding: '10px 6px',
                    display: 'flex',
                    flexDirection: 'column',
                    alignItems: 'center',
                    gap: 5,
                    cursor: 'pointer',
                    color: 'var(--text-primary)'
                  }}
                >
                  <FileUp size={18} style={{ color: 'var(--accent-cyan)' }} />
                  <span style={{ fontSize: 11.5, fontWeight: 600 }}>传文件</span>
                </motion.button>

                <motion.button
                  whileTap={{ scale: 0.93 }}
                  onClick={() => imgInputRef.current?.click()}
                  style={{
                    border: '1px solid var(--glass-border-strong)',
                    background: 'var(--accent-purple-soft)',
                    borderRadius: 15,
                    padding: '10px 6px',
                    display: 'flex',
                    flexDirection: 'column',
                    alignItems: 'center',
                    gap: 5,
                    cursor: 'pointer',
                    color: 'var(--text-primary)'
                  }}
                >
                  <ImagePlus size={18} style={{ color: 'var(--accent-purple)' }} />
                  <span style={{ fontSize: 11.5, fontWeight: 600 }}>传图片</span>
                </motion.button>

                <motion.button
                  whileTap={{ scale: 0.93 }}
                  onClick={() => {
                    onPasteClipboard(defaultTtl);
                    setTrayOpen(false);
                  }}
                  style={{
                    border: '1px solid var(--glass-border-strong)',
                    background: 'var(--pill-bg)',
                    borderRadius: 15,
                    padding: '10px 6px',
                    display: 'flex',
                    flexDirection: 'column',
                    alignItems: 'center',
                    gap: 5,
                    cursor: 'pointer',
                    color: 'var(--text-primary)'
                  }}
                >
                  <ClipboardPaste size={18} style={{ color: 'var(--accent-amber)' }} />
                  <span style={{ fontSize: 11.5, fontWeight: 600 }}>剪贴板速存</span>
                </motion.button>
              </div>

              {/* Lifespan / TTL Selector */}
              <div
                style={{
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'space-between',
                  gap: 6,
                  paddingTop: 8,
                  borderTop: '1px solid var(--glass-border)'
                }}
              >
                <span style={{ fontSize: 11, color: 'var(--text-secondary)', fontWeight: 600 }}>
                  自动过期：
                </span>
                <div style={{ display: 'flex', gap: 4 }}>
                  {TTL_PRESETS.map((preset) => {
                    const active = defaultTtl === preset.id;
                    return (
                      <button
                        key={preset.id}
                        onClick={() => setDefaultTtl(preset.id)}
                        style={{
                          position: 'relative',
                          border: active
                            ? `1px solid ${preset.id === 'forever' ? 'rgba(180,124,255,0.5)' : 'rgba(0,240,255,0.45)'}`
                            : '1px solid transparent',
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
                          borderRadius: 999,
                          padding: '4px 9px',
                          fontSize: 11,
                          fontWeight: 600,
                          cursor: 'pointer'
                        }}
                      >
                        {preset.id === 'forever' ? '💎 永久' : `⚡ ${preset.label}`}
                      </button>
                    );
                  })}
                </div>
              </div>
            </motion.div>
          )}
        </AnimatePresence>

        {/* Main Floating Frosted Pill Composer */}
        <form
          onSubmit={handleSubmit}
          style={{
            background: 'var(--input-bg)',
            backdropFilter: 'blur(28px) saturate(180%)',
            WebkitBackdropFilter: 'blur(28px) saturate(180%)',
            border: '1px solid var(--glass-border-strong)',
            borderRadius: 26,
            padding: '6px 7px 6px 8px',
            display: 'flex',
            alignItems: 'center',
            gap: 8,
            boxShadow: '0 14px 36px rgba(0, 0, 0, 0.28)'
          }}
        >
          {/* Rotating + Attachment Trigger */}
          <motion.button
            type="button"
            whileTap={{ scale: 0.88 }}
            animate={{ rotate: trayOpen ? 45 : 0 }}
            transition={{ type: 'spring', stiffness: 450, damping: 24 }}
            onClick={() => setTrayOpen(!trayOpen)}
            aria-label="添加文件或设置寿命"
            style={{
              width: 34,
              height: 34,
              borderRadius: 999,
              border: '1px solid var(--glass-border-strong)',
              background: trayOpen ? 'var(--accent-cyan-soft)' : 'var(--pill-bg)',
              color: trayOpen ? 'var(--accent-cyan)' : 'var(--text-primary)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              cursor: 'pointer',
              flexShrink: 0
            }}
          >
            <Plus size={18} />
          </motion.button>

          {/* Text Input */}
          <input
            value={text}
            onChange={(e) => setText(e.target.value)}
            onKeyDown={handleKeyDown}
            placeholder="发灵感、链接、验证码，或点 + 传文件..."
            style={{
              flex: 1,
              minWidth: 0,
              border: 'none',
              outline: 'none',
              background: 'transparent',
              color: 'var(--text-primary)',
              fontSize: 13.5,
              fontFamily: 'var(--font-sans)'
            }}
          />

          {/* Compact TTL Mode Pill */}
          <motion.button
            type="button"
            whileTap={{ scale: 0.92 }}
            onClick={() => setTrayOpen(!trayOpen)}
            title="切换默认保质期"
            style={{
              border: 'none',
              background: isForever ? 'var(--accent-purple-soft)' : 'var(--accent-cyan-soft)',
              color: isForever ? 'var(--accent-purple)' : 'var(--accent-cyan)',
              borderRadius: 999,
              padding: '4px 8px',
              fontSize: 10.5,
              fontWeight: 700,
              display: 'flex',
              alignItems: 'center',
              gap: 3,
              cursor: 'pointer',
              flexShrink: 0
            }}
          >
            {isForever ? <Lock size={10} /> : <Zap size={10} />}
            {activeTtlObj.label}
          </motion.button>

          {/* Neon Launch Send Button */}
          <motion.button
            type="submit"
            whileTap={{ scale: 0.86 }}
            animate={{
              scale: text.trim() ? 1 : 0.92,
              opacity: text.trim() ? 1 : 0.45
            }}
            style={{
              width: 34,
              height: 34,
              borderRadius: 999,
              border: 'none',
              background: text.trim()
                ? 'linear-gradient(135deg, var(--accent-cyan), var(--accent-purple))'
                : 'var(--pill-bg)',
              color: text.trim() ? '#04070f' : 'var(--text-tertiary)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              cursor: text.trim() ? 'pointer' : 'default',
              flexShrink: 0,
              boxShadow: text.trim() ? 'var(--shadow-glow-cyan)' : 'none'
            }}
          >
            <ArrowUp size={17} strokeWidth={2.8} />
          </motion.button>
        </form>
      </div>
    </div>
  );
}
