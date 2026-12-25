// Offers build/web to the browsers on this Mac:  bun web/serve.ts [port]
declare const Bun: any;
const root = new URL('../build/web/', import.meta.url).pathname;
const server = Bun.serve({
  port: Number(process.argv[2] ?? 4173),
  async fetch(request: Request) {
    const path = decodeURIComponent(new URL(request.url).pathname);
    const file = Bun.file(root + (path.endsWith('/') ? `${path}index.html` : path).replace(/\.\.+/g, '').replace(/^\/+/, ''));
    return await file.exists() ? new Response(file, { headers: { 'cache-control': 'no-cache' } }) : new Response('not here', { status: 404 });
  },
});
console.log(`http://localhost:${server.port}`);
declare const process: { argv: string[] };
