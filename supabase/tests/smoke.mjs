// Run: set -a; . ~/.config/hackathon/.env; set +a; node supabase/tests/smoke.mjs
// Every HTTP request uses curl. Tokens remain in memory and are never printed.
import { spawnSync } from 'node:child_process';
import assert from 'node:assert/strict';
const base = 'https://luthcffqhdpepsezzaqp.supabase.co';
const key = process.env.SUPABASE_PUBLISHABLE_KEY;
assert.ok(key, 'SUPABASE_PUBLISHABLE_KEY is required');
function request(path, body, token, method = 'POST') {
  const args = ['-sS', '-X', method, `${base}${path}`, '-H', `apikey: ${key}`, '-H', 'Content-Type: application/json', '-H', 'Prefer: return=representation'];
  if (token) args.push('-H', `Authorization: Bearer ${token}`);
  if (body !== undefined) args.push('-d', JSON.stringify(body));
  args.push('-w', '\n%{http_code}');
  const out = spawnSync('curl', args, {encoding: 'utf8'});
  assert.equal(out.status, 0, out.stderr);
  const split = out.stdout.lastIndexOf('\n');
  return {status: Number(out.stdout.slice(split + 1)), data: JSON.parse(out.stdout.slice(0, split) || 'null')};
}
function ok(result) {
  assert.ok(result.status >= 200 && result.status < 300, JSON.stringify(result));
  return result.data;
}
const signup = ok(request('/auth/v1/signup', {}));
assert.ok(signup.access_token);
const token = signup.access_token;
const rpc = (name, body, auth = token) => request(`/rest/v1/rpc/${name}`, body, auth);
const event = ok(rpc('join_event', {p_code: 'SAL', p_name: 'Test'}));
assert.match(event, /^[a-f0-9-]{36}$/);
const available = ok(rpc('swag_available', {p_event: event}));
assert.ok(Array.isArray(available));
const counts = ok(rpc('series_counts', {p_series: '00000000-0000-0000-0000-0000000b0d10'}));
assert.equal(counts.length, 14);
assert.ok(counts.find(row => row.join_code === 'SAL').members >= 1);
console.log('PASS anonymous signup, join_event SAL/Test, swag_available, series_counts (14 cities)');
for (const table of ['events', 'series']) {
  assert.equal(request(`/rest/v1/${table}?select=organizer_code`, undefined, token, 'GET').status, 403);
}
assert.equal(request('/rest/v1/members', {event_id:event, user_id:signup.user.id, display_name:'Bad', role:'organizer'}, token).status, 403);
assert.equal(rpc('organizer_code', {p_event:event}).status, 400);
console.log('PASS organizer-code privacy, direct membership write denied, organizer RPC denied');
const own = ok(rpc('create_event', {p_city:'Smoke', p_name:'Backend smoke test', p_series:null, p_display:'Test Organizer'}));
const code = ok(rpc('organizer_code', {p_event:own}));
assert.ok(code.length > 20);
assert.equal(ok(rpc('add_swag', {p_event:own, p_label:'Test swag', p_qty:2, p_codes:''})), 2);
const rows = ok(request(`/rest/v1/swag?event_id=eq.${own}&select=id,pickup_code`, undefined, token, 'GET'));
assert.equal(rpc('mark_picked_up',{p_event:own,p_code:rows[0].pickup_code}).data.message, 'No está reservado');
const claimed = ok(rpc('claim_swag',{p_event:own,p_label:'Test swag'}));
assert.equal(rpc('claim_swag',{p_event:own,p_label:'Test swag'}).data.message,'Ya reservaste este artículo');
assert.equal(ok(rpc('mark_picked_up',{p_event:own,p_code:claimed.pickup_code})).name,'Test Organizer');
assert.match(rpc('mark_picked_up',{p_event:own,p_code:claimed.pickup_code}).data.message,/^Ya fue entregado a las \d\d:\d\d$/);
assert.equal(ok(rpc('add_swag',{p_event:own,p_label:'Digital',p_qty:99,p_codes:'ONE\nTWO\n'})),2);
const digital=ok(rpc('claim_swag',{p_event:own,p_label:'Digital'}));
assert.equal(ok(rpc('release_unclaimed',{p_event:own})),1);
const released=ok(request(`/rest/v1/swag?id=eq.${digital.id}&select=pickup_code,reserved_for`,undefined,token,'GET'))[0];
assert.equal(released.reserved_for,null);
assert.notEqual(released.pickup_code,digital.pickup_code);
const raffle=ok(request('/rest/v1/raffles',{event_id:own,prize:'Smoke prize'},token))[0];
assert.equal(ok(rpc('enter_raffle',{p_raffle:raffle.id})),true);
assert.equal(ok(rpc('draw_raffle',{p_raffle:raffle.id})).winner_user_id,signup.user.id);
assert.equal(rpc('draw_raffle',{p_raffle:raffle.id}).data.message,'El sorteo ya terminó');
console.log('PASS event creation, organizer access, swag claim/pickup/release, digital codes, raffle entry/draw-once');
// Clean up only the isolated event made by this run, through the management endpoint.
const cleanup=spawnSync('curl',['-sS','--fail-with-body','-X','POST',`https://api.supabase.com/v1/projects/${process.env.SUPABASE_PROJECT_REF}/database/query`,'-H',`Authorization: Bearer ${process.env.SUPABASE_ACCESS_TOKEN}`,'-H','Content-Type: application/json','-d',JSON.stringify({query:`delete from public.events where id='${own}'::uuid;`})],{encoding:'utf8'});
assert.equal(cleanup.status,0,cleanup.stdout);
console.log('PASS isolated test event cleaned up; SAL/Test check-in retained');
