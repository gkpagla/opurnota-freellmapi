// Builds FreeLLMAPI settings from Render env vars, then starts the server.
// APP_SECRET: the /v1 API key and the dashboard password (Render generates it).
// KEY_<PLATFORM>: a provider key, e.g. KEY_GOOGLE, KEY_GROQ, KEY_OPENROUTER.
import crypto from 'node:crypto';

const secret = process.env.APP_SECRET?.trim();
if (!secret || secret.length < 24) {
  console.error('APP_SECRET is missing or shorter than 24 characters.');
  process.exit(1);
}
process.env.ENCRYPTION_KEY ||= crypto.createHash('sha256').update('enc:' + secret).digest('hex');
process.env.FREEAPI_UNIFIED_API_KEY ||= secret;

if (!process.env.FREEAPI_CONFIG_JSON) {
  const keys = Object.entries(process.env)
    .filter(([name, value]) => name.startsWith('KEY_') && value?.trim())
    .map(([name, value]) => ({
      platform: name.slice(4).toLowerCase().replace(/_/g, '-'),
      key: value.trim(),
      label: 'render-env',
    }));
  process.env.FREEAPI_CONFIG_JSON = JSON.stringify({
    admin: { email: process.env.ADMIN_EMAIL?.trim() || 'admin@opurnota.app', password: secret },
    keys,
  });
  console.log(`[start] ${keys.length} provider key(s) loaded: ${keys.map((k) => k.platform).join(', ') || 'none'}`);
}

await import('./server/dist/index.js');
