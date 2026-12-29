const fs = require('node:fs');
const path = require('node:path');

// Keep the root URL available for the product preview rewrite on Vercel.
const web = path.join('build', 'web');
fs.renameSync(path.join(web, 'index.html'), path.join(web, 'app.html'));

// Flutter versions that generate a service worker may reference index.html.
const worker = path.join(web, 'flutter_service_worker.js');
if (fs.existsSync(worker)) {
  const source = fs.readFileSync(worker, 'utf8');
  fs.writeFileSync(worker, source.replaceAll('index.html', 'app.html'));
}
