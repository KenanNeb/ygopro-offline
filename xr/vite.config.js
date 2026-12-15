import { defineConfig } from 'vite';
import basicSsl from '@vitejs/plugin-basic-ssl';
import { offlinePackage } from './tools/pwa.js';

// `npm run dev:phone` serves over HTTPS on the local network, because phones open WebXR only
// on secure pages. The certificate is self-signed, so the phone asks once to trust it.
// A build also writes dist/sw.js, which keeps every file on the device for offline play.
export default defineConfig(({ mode }) => ({
  base: './',
  plugins: [...(mode === 'phone' ? [basicSsl()] : []), offlinePackage()],
  build: { outDir: 'dist', chunkSizeWarningLimit: 1200 },
}));
