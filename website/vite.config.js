import { fileURLToPath } from 'node:url';
import react from '@vitejs/plugin-react';
import { defineConfig } from 'vite';

export default defineConfig({
  base: '/omarchy-bar-scroll/',
  plugins: [react()],
  server: {
    fs: {
      // The site uses the same screenshots and manifest as the plugin.
      allow: [fileURLToPath(new URL('..', import.meta.url))],
    },
  },
});
