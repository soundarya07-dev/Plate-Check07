// Cloudflare Worker: keeps the Anthropic API key secret.
// Set the secret with:  npx wrangler secret put ANTHROPIC_API_KEY
// Optionally set ALLOWED_ORIGIN to your GitHub Pages URL.
export default {
  async fetch(req, env) {
    const origin = env.ALLOWED_ORIGIN || '*';
    const cors = { 'Access-Control-Allow-Origin': origin, 'Access-Control-Allow-Methods': 'POST, OPTIONS', 'Access-Control-Allow-Headers': 'content-type' };
    if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
    if (req.method !== 'POST') return new Response('POST only', { status: 405, headers: cors });
    const { prompt, image } = await req.json();
    if (!prompt || !image || image.length > 4_000_000) return new Response('Bad request', { status: 400, headers: cors });
    const r = await fetch('https://api.anthropic.com/v1/messages', {
      method: 'POST',
      headers: { 'x-api-key': env.ANTHROPIC_API_KEY, 'anthropic-version': '2023-06-01', 'content-type': 'application/json' },
      body: JSON.stringify({
        model: 'claude-sonnet-5-5', max_tokens: 2000,
        messages: [{ role: 'user', content: [
          { type: 'image', source: { type: 'base64', media_type: 'image/jpeg', data: image } },
          { type: 'text', text: prompt } ] }]
      })
    });
    if (!r.ok) return new Response(await r.text(), { status: 502, headers: cors });
    const d = await r.json();
    const text = (d.content || []).map(c => c.text || '').join('');
    return new Response(JSON.stringify({ text }), { headers: { ...cors, 'content-type': 'application/json' } });
  }
};
