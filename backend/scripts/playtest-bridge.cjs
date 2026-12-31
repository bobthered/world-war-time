// Loopback bridge for an owner-only Dev Tunnel. Keep the private LAN key out of browser URLs.
const http = require('node:http');
const { readFileSync } = require('node:fs');
const { join } = require('node:path');

function bridge(dest, tunnel, key) {
  if (!/^[a-z0-9-]+\.\w+\.devtunnels\.ms$/.test(tunnel) || !/^[a-f0-9]{36}$/.test(key)) {
    throw Error('Expected a private Dev Tunnel hostname and playtest key');
  }
  const port = Number(tunnel.split('.')[0].split('-').at(-1));
  if (![43129,43130].includes(port)) throw Error('Expected a playtest port');
  const hosts = new Set(['localhost','127.0.0.1','[::1]',tunnel].flatMap(h=>[h,h+':'+port,h+':443',h+':80']));
  return (req,res) => {
    const fail = n => {res.writeHead(n);res.end()};
    if(!['127.0.0.1','::1','::ffff:127.0.0.1'].includes(req.socket.remoteAddress)||!hosts.has(req.headers.host)) return fail(403);
    const path=req.url.split('?')[0];
    if(!/^\/[a-zA-Z0-9.\/_-]*$/.test(path)||path.includes('..'))return fail(404);
    const post=req.method==='POST';
    const reset = path === '/api/development/reset';
    if(post && path !== '/api/quadrants/acquire' && !reset)return fail(404);
    // Dev Tunnels normally rewrites both Host and Origin to localhost.
    // Only accept that pair with a browser-confirmed same-origin request.
    const rewritten = req.headers['sec-fetch-site'] === 'same-origin' &&
      ['localhost','localhost:'+port].includes(req.headers.host) &&
      ['http://localhost','https://localhost','http://localhost:'+port,'https://localhost:'+port].includes(req.headers.origin);
    if(reset && post && ((!rewritten && req.headers.origin !== 'https://'+tunnel) ||
      !req.headers['x-wwt-world'] || req.headers['content-type']?.split(';')[0] !== 'application/json'))return fail(403);
    if(!post && !['GET','HEAD'].includes(req.method))return fail(405);
    if(req.headers['sec-fetch-site']==='cross-site' && post)return fail(403);
    const origin=req.headers.origin;
    if(post&&!origin)return fail(403);
    if(origin) {
      let url;
      try{url=new URL(origin)}catch{return fail(403)}
      if(!hosts.has(url.host)||url.origin!==origin)return fail(403);
    }
    const headers={};
    for(const h of ['accept','accept-encoding','content-length','content-type','x-wwt-level','x-wwt-world']){
      if(req.headers[h])headers[h]=req.headers[h];
    }
    const controls = path === '/controls.js';
    if(controls) delete headers['accept-encoding'];
    if(origin)headers.origin='http://'+dest;
    const proxy=http.request('http://'+dest+'/'+key+path,{method:req.method,headers},r=>{
      const out={};
      for(const k of ['content-type','content-length','content-encoding','cache-control','vary','etag','referrer-policy','x-content-type-options'])if(r.headers[k])out[k]=r.headers[k];
      if(controls && r.statusCode === 200){
        delete out['content-length'];
        delete out.etag;
        res.writeHead(200,out);
        res.write('window.wwtDevelopment = true;\n');
      } else {
        res.writeHead(r.statusCode,out);
      }
      r.pipe(res);
    });
    proxy.on('error',()=>res.headersSent?res.destroy():fail(502));
    req.pipe(proxy);
  };
}

module.exports = bridge;
if (require.main === module) {
  const [, , pid, dest, tunnel] = process.argv;
  const key = readFileSync(join(__dirname,'../../game/.godot/playtest-key'),'utf8').trim();
  const handler = bridge(dest,tunnel,key);
  const check = () => {
    try { process.kill(Number(pid),0); } catch { process.exit(0); }
  };
  check();
  setInterval(check,2000);
  const port = Number(tunnel.split('.')[0].split('-').at(-1));
  for (const ip of ['127.0.0.1','::1']) http.createServer(handler).listen(port,ip);
}
