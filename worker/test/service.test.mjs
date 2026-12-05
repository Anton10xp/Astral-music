import { test } from 'node:test';
import assert from 'node:assert/strict';
import worker from '../src/index.mjs';

function fixture() {
  let reads = 0;
  const bytes = new TextEncoder().encode('0123456789');
  const env = { DEVICE_TOKEN: 'a-private-test-token', MUSIC: { async get(key, options) {
    reads++;
    const range = options?.range;
    const body = range ? bytes.slice(range.offset, range.offset + range.length) : bytes;
    return { body, size: 10, httpEtag: '"test"' };
  } }, CATALOG: [{ id: 'test', key: 'test.mp3', title: 'Test', size: 10 }] };
  return { env, reads: () => reads };
}
async function call(f, path, options = {}) {
  return worker.fetch(new Request('https://music.example'+path, { ...options, headers: { Authorization: 'Bearer a-private-test-token', ...options.headers } }), f.env);
}
test('invalid authentication never reads storage', async () => {
  const f=fixture(); const response=await call(f,'/tracks/test',{headers:{Authorization:'Bearer wrong'}});
  assert.equal(response.status,401); assert.equal(f.reads(),0);
});
test('catalog and missing tracks do not read storage',async()=>{
  const f=fixture(); assert.equal((await call(f,'/catalog')).status,200);
  assert.equal((await call(f,'/tracks/missing')).status,404); assert.equal(f.reads(),0);
});
test('full stream and range bytes match with one read each',async()=>{
  const f=fixture(); const full=await call(f,'/tracks/test'); assert.equal(await full.text(),'0123456789');
  const partial=await call(f,'/tracks/test',{headers:{Range:'bytes=2-5'}});
  assert.equal(partial.status,206); assert.equal(await partial.text(),'2345'); assert.equal(partial.headers.get('Content-Range'),'bytes 2-5/10'); assert.equal(f.reads(),2);
});
test('suffix, open range and invalid ranges',async()=>{
  const f=fixture(); assert.equal(await (await call(f,'/tracks/test',{headers:{Range:'bytes=-2'}})).text(),'89');
  assert.equal(await (await call(f,'/tracks/test',{headers:{Range:'bytes=8-'}})).text(),'89');
  for(const range of ['bytes=10-','bytes=5-2','bytes=-0','bytes=0-1,4-5']) assert.equal((await call(f,'/tracks/test',{headers:{Range:range}})).status,416);
  assert.equal(f.reads(),2);
});
test('HEAD and rejected methods avoid reads',async()=>{
  const f=fixture(); assert.equal((await call(f,'/tracks/test',{method:'HEAD'})).headers.get('Content-Length'),'10');
  assert.equal((await call(f,'/tracks/test',{method:'POST'})).status,405); assert.equal(f.reads(),0);
});
