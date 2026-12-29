const database = 'https://desapego-pmmg-default-rtdb.firebaseio.com';
const publicOrigin = 'https://www.desapegopmmg.com.br';

const escapeHtml = (value) => String(value).replace(/[&<>"']/g, (char) => ({
  '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;',
})[char]);

function imageType(bytes) {
  if (bytes.length < 12) return null;
  if (bytes[0] === 0xff && bytes[1] === 0xd8) return 'image/jpeg';
  if (bytes.subarray(0, 8).equals(Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]))) return 'image/png';
  if (bytes.toString('ascii', 0, 3) === 'GIF') return 'image/gif';
  if (bytes.toString('ascii', 0, 4) === 'RIFF' && bytes.toString('ascii', 8, 12) === 'WEBP') return 'image/webp';
  return null;
}

function descriptionFor(product) {
  const price = product.isFree ? 'Grátis' : product.priceNegotiable ? 'Preço a combinar'
    : Number.isFinite(product.price) ? product.price.toLocaleString('pt-BR', { style: 'currency', currency: 'BRL' }) : '';
  const description = String(product.description || '').replace(/\s+/g, ' ').trim();
  return [price, product.category, product.city, description].filter(Boolean).join(' · ').slice(0, 220);
}

module.exports = async function handler(req, res) {
  if (req.method !== 'GET' && req.method !== 'HEAD') {
    res.setHeader('Allow', 'GET, HEAD');
    return res.status(405).end();
  }
  const id = req.query.produto;
  if (typeof id !== 'string' || !/^[A-Za-z0-9_-]{1,128}$/.test(id)) {
    return res.status(400).send('Anúncio inválido.');
  }
  const image = req.query.image === '1';
  try {
    const path = image ? `products/${id}/imageBase64` : `products/${id}`;
    const response = await fetch(`${database}/${path}.json`, { signal: AbortSignal.timeout(8000) });
    if (!response.ok) throw new Error('Database unavailable');
    const data = await response.json();
    if (image) {
      if (typeof data !== 'string' || !data) return res.status(404).end();
      const bytes = Buffer.from(data, 'base64');
      const type = imageType(bytes);
      if (!type) return res.status(404).end();
      res.setHeader('Content-Type', type);
      res.setHeader('X-Content-Type-Options', 'nosniff');
      res.setHeader('Cache-Control', 'public, s-maxage=300, stale-while-revalidate=600');
      return res.status(200).send(req.method === 'HEAD' ? undefined : bytes);
    }
    const product = data && typeof data === 'object' ? data : null;
    const title = product ? String(product.title || 'Anúncio') : 'Desapego PMMG';
    const description = product ? descriptionFor(product) : 'Compra, venda e desapego entre policiais.';
    const url = `${publicOrigin}/?produto=${encodeURIComponent(id)}`;
    const imageUrl = product && product.imageBase64
      ? `${publicOrigin}/api/product-preview?produto=${encodeURIComponent(id)}&image=1&v=${encodeURIComponent(product.imagesRevision || 0)}`
      : `${publicOrigin}/favicon.png`;
    const html = `<!DOCTYPE html><html lang="pt-BR"><head>
<base href="/"><meta charset="UTF-8"><meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>${escapeHtml(title)} | Desapego PMMG</title>
<meta name="description" content="${escapeHtml(description)}">
<meta property="og:type" content="website"><meta property="og:site_name" content="Desapego PMMG">
<meta property="og:title" content="${escapeHtml(title)}"><meta property="og:description" content="${escapeHtml(description)}">
<meta property="og:url" content="${escapeHtml(url)}"><meta property="og:image" content="${escapeHtml(imageUrl)}">
<meta name="twitter:card" content="summary_large_image"><meta name="twitter:title" content="${escapeHtml(title)}">
<meta name="twitter:description" content="${escapeHtml(description)}"><meta name="twitter:image" content="${escapeHtml(imageUrl)}">
<link rel="icon" type="image/png" href="/favicon.png"><link rel="manifest" href="/manifest.json">
</head><body><script src="/flutter_bootstrap.js" async></script></body></html>`;
    res.setHeader('Content-Type', 'text/html; charset=utf-8');
    res.setHeader('Cache-Control', 'public, s-maxage=60, stale-while-revalidate=120');
    return res.status(200).send(req.method === 'HEAD' ? undefined : html);
  } catch (_) {
    res.setHeader('Cache-Control', 'no-store');
    return res.status(503).send('Prévia temporariamente indisponível.');
  }
};
