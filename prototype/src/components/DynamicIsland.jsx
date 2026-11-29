import React from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { Sparkles, Flame, Lock, Check, UploadCloud, Clock } from 'lucide-react';

const ICON_MAP = {
  pin: Lock,
  burn: Flame,
  send: UploadCloud,
  copy: Check,
  renew: Clock,
  info: Sparkles
};

const COLOR_MAP = {
  pin: '#b47cff',
  burn: '#ff2e93',
  send: '#00f0ff',
  copy: '#2cf59b',
  renew: '#00f0ff',
  info: '#00f0ff'
};

export default function DynamicIsland({ toast }) {
  const active = Boolean(toast);
  const Icon = toast ? ICON_MAP[toast.kind] || Sparkles : Sparkles;
  const accent = toast ? COLOR_MAP[toast.kind] || '#00f0ff' : '#00f0ff';

  return (
    <div className="dynamic-island-anchor">
      <motion.div
        className="dynamic-island"
        initial={false}
        animate={{
          width: active ? Math.min(286, Math.max(180, (toast?.text?.length || 8) * 13 + 64)) : 112,
          height: active ? 36 : 30,
          boxShadow: active
            ? `0 10px 28px rgba(0, 0, 0, 0.55), 0 0 0 1px ${accent}55, 0 0 18px ${accent}33`
            : '0 6px 18px rgba(0, 0, 0, 0.4), 0 0 0 1px rgba(255,255,255,0.06)'
        }}
        transition={{ type: 'spring', stiffness: 440, damping: 30, mass: 0.75 }}
      >
        <AnimatePresence mode="wait">
          {active ? (
            <motion.div
              key={toast.id}
              initial={{ opacity: 0, scale: 0.84, y: 3 }}
              animate={{ opacity: 1, scale: 1, y: 0 }}
              exit={{ opacity: 0, scale: 0.85, y: -3 }}
              transition={{ duration: 0.18 }}
              style={{
                display: 'flex',
                alignItems: 'center',
                gap: 7,
                padding: '0 14px',
                fontSize: 12.5,
                fontWeight: 600,
                letterSpacing: '-0.01em'
              }}
            >
              <span
                style={{
                  width: 20,
                  height: 20,
                  borderRadius: 999,
                  background: `${accent}24`,
                  color: accent,
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  flexShrink: 0
                }}
              >
                <Icon size={12} strokeWidth={2.5} />
              </span>
              <span style={{ color: '#f8fafc' }}>{toast.text}</span>
            </motion.div>
          ) : (
            <motion.div
              key="idle"
              initial={{ opacity: 0 }}
              animate={{ opacity: 1 }}
              exit={{ opacity: 0 }}
              style={{
                width: '100%',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'flex-end',
                paddingRight: 11
              }}
            >
              <span
                style={{
                  width: 9,
                  height: 9,
                  borderRadius: 999,
                  background: 'radial-gradient(circle at 35% 35%, #2a3450, #0b0e18 70%)',
                  border: '1px solid rgba(255,255,255,0.12)'
                }}
              />
            </motion.div>
          )}
        </AnimatePresence>
      </motion.div>
    </div>
  );
}
