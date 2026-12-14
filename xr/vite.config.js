import { defineConfig } from 'vite';
import basicSsl from '@vitejs/plugin-basic-ssl';

// `npm run dev:phone` serves over HTTPS on the local network, because phones open WebXR only
// on secure pages. The certificate is self-signed, so the phone asks once to trust it.
export default defineConfig(({ mode }) => ({
  base: './',
  plugins: mode === 'phone' ? [basicSsl()] : [],
  build: { outDir: 'dist', chunkSizeWarningLimit: 1200 },
}));
