// R51 B line: battle-centre evidence on the real Web export.
//
// Headless Chromium with software rendering only (SwiftShader, --disable-gpu;
// the GPU stays with other work). Each scene opens one stage through the
// existing QA entry (?cv_r19_test=1&cv_r32_test=1&cv_start_stage=<id>) and
// plays it with a player's inputs only: WASD and Q on the desktop, the touch
// joystick and a tap on the formation button on the phone, taps on level-up
// cards. The bot walks to each open seal and holds the formation it asks for;
// in 時輪工坊 it carries each gear core to the far socket. Nothing is paused,
// edited or given HP. Shots are taken when the HUD probe reports the moment:
//   centre-<attack>  a seal wave warned or active with two or more centre layers
//   lance-stamp      the 刺中／擋下 word after a shadow lance (帷幕王庭)
//   bloom-bud / bloom-result / elite-plate   月華靈森
//   forge-carry / danger-hint                時輪工坊
// Usage: node tools/r51_clarity_capture.cjs [desktop] [phone] [short]
//   R51_URL   served Web export (default http://127.0.0.1:8154/)
//   R51_OUT   output folder (default docs/content/r51/b)
//   R51_SCENE_MINUTES  wall-clock minutes per scene (default 7)
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const R48 = require('./r48_forge_capture.cjs');
const { Driver, UA, read, chromium } = R48;
// desktop 1280x720 and phone 844x390 from R48, plus the 1366x600 short desktop
// of the R51 review shots 18 and 20
const VIEWS = { ...R48.VIEWS, short: { width: 1366, height: 600, dpr: 1, mobile: false } };
const BASE = process.env.R51_URL || 'http://127.0.0.1:8154/';
const OUT = path.resolve(process.env.R51_OUT || path.join(__dirname, '..', 'docs', 'content', 'r51', 'b'));
const SCENE_MS = Number(process.env.R51_SCENE_MINUTES || 7) * 60 * 1000;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const log = (...a) => console.log(new Date().toISOString().slice(11, 19), ...a);
// bot 'seal' walks onto the open seal and holds its formation; 'wander' loops
// wide and leaves the seal behind (lances hit the far member, buds open);
// 'forge' carries each core to the far socket and otherwise wanders.
const SCENES = [
	{ id: 'centre', stage: 'moon', bot: 'seal', minutes: 12, shots: ['centre-front', 'centre-pincer', 'centre-artillery'] },
	{ id: 'veil', stage: 'veil', bot: 'wander', shots: ['lance-stamp'] },
	{ id: 'bloom', stage: 'bloom', bot: 'wander', shots: ['bloom-bud', 'bloom-result', 'elite-plate'] },
	{ id: 'forge', stage: 'forge', bot: 'forge', shots: ['forge-carry', 'danger-hint'] },
];

const area = (r) => Math.max(0, r[2]) * Math.max(0, r[3]);
function cut(a, b) {
	const x = Math.max(a[0], b[0]), y = Math.max(a[1], b[1]);
	const w = Math.min(a[0] + a[2], b[0] + b[2]) - x, h = Math.min(a[1] + a[3], b[1] + b[3]) - y;
	return w > 0 && h > 0 ? w * h : 0;
}

// The runtime probe (window.__cvR32Runtime, refreshed with every stats change)
// carries r51: centre layers, bodies, lance stamps and plates in viewport px.
async function live(page) {
	return page.evaluate(() => {
		const r = window.__cvR32Runtime;
		return r && r.r51 ? { r51: r.r51, forge: r.forge_layout || {}, hud_areas: r.hud_areas || {} } : null;
	});
}

function measure(s, L) {
	const c = L.r51.clarity || {};
	const toast = s.hud.controls.toast;
	const unit = (c.viewport ? c.viewport[0] : s.hud.viewport_width) / Math.max(1, s.hud.viewport_width);
	const toastRect = toast && toast.visible ? [toast.x * unit, toast.y * unit, toast.width * unit, toast.height * unit] : null;
	const bodies = c.bodies || [];
	const plateOnBody = (c.plates || []).map((p) => Math.max(0, ...bodies.map((b) => cut(p, b))));
	const stampOnBanner = toastRect ? (c.stamps || []).map((st) => cut(st, toastRect)) : [];
	return {
		elapsed: L.r51.elapsed, layers: c.layers || [], bodies: bodies.length,
		plates: (c.plates || []).length, plate_on_body_px2: plateOnBody.length ? Math.round(Math.max(...plateOnBody)) : 0,
		stamps: (c.stamps || []).length, stamp_on_banner_px2: stampOnBanner.length ? Math.round(Math.max(...stampOnBanner)) : 0,
		banner: L.r51.banner, edge_hints: L.r51.edge_hints || 0, relay: L.r51.relay || {},
		mission: s.hud.flags.mission_text,
	};
}

async function scene(browser, view, conf, def, rows) {
	const context = await browser.newContext({ viewport: { width: conf.width, height: conf.height }, deviceScaleFactor: conf.dpr, hasTouch: conf.mobile, isMobile: conf.mobile, userAgent: conf.mobile ? UA : undefined, serviceWorkers: 'block' });
	const page = await context.newPage();
	const errors = [];
	page.on('pageerror', (e) => errors.push(String(e)));
	page.on('console', (m) => {
		if (m.type() !== 'error') return;
		const t = m.text();
		if (/invalid UID|resource_format_binary\.cpp|GDScript backtrace|^\s+\[\d+\]/.test(t)) return;
		errors.push(t);
	});
	const cdp = await context.newCDPSession(page);
	const drive = new Driver(page, cdp, view, conf);
	const url = new URL(BASE);
	url.pathname = url.pathname.replace(/\/?$/, '/') + 'index.html';
	for (const [k, v] of Object.entries({ cv_r19_test: '1', cv_r32_test: '1', cv_start_stage: def.stage })) url.searchParams.set(k, v);
	await page.goto(url.href, { timeout: 120000 });
	const renderer = await page.evaluate(() => {
		const c = document.createElement('canvas'), gl = c.getContext('webgl2') || c.getContext('webgl');
		const ext = gl && gl.getExtension('WEBGL_debug_renderer_info');
		return gl ? String(gl.getParameter(ext ? ext.UNMASKED_RENDERER_WEBGL : gl.RENDERER)) : 'none';
	});
	if (!/SwiftShader/i.test(renderer)) throw new Error('hardware renderer refused: ' + renderer);
	await page.waitForFunction(() => window.__cvR19Controls && window.__cvR19Controls.main_menu, null, { timeout: 180000 });
	let s = await read(page);
	await drive.tap(s.menu, 'start', s);
	log(view, def.id, 'start pressed', renderer);
	const have = {};
	const t0 = Date.now();
	let lastElapsed = -1, stallSince = Date.now(), formationAt = 0;
	const shot = async (name, extra = {}) => {
		if (have[name] || !def.shots.includes(name)) return false;
		await drive.release();
		const before = await read(page);
		await sleep(200);
		const later = await read(page);
		const L2 = await live(page);
		if (!before.rt || !later.rt || later.rt.elapsed <= before.rt.elapsed || !later.hud || !L2) return false;
		const file = `${view}-${def.id}-${name}.png`;
		await page.screenshot({ path: path.join(OUT, file) });
		rows.push({ view, scene: def.id, stage: def.stage, shot: name, file, fps: later.rt.fps, measure: measure(later, L2), ...extra });
		have[name] = true;
		log(view, 'shot', file, JSON.stringify(rows[rows.length - 1].measure).slice(0, 300));
		return true;
	};
	const limit = def.minutes ? Math.max(SCENE_MS, def.minutes * 60 * 1000) : SCENE_MS;
	while (Date.now() - t0 < limit && def.shots.some((x) => !have[x])) {
		s = await read(page);
		if (s.rt && s.rt.elapsed !== lastElapsed) { lastElapsed = s.rt.elapsed; stallSince = Date.now(); }
		const stalled = Date.now() - stallSince > 1500;
		const open = (p) => p && p.flags && p.flags.visible && (stalled || !s.hud || p.timestamp_msec > s.hud.timestamp_msec);
		if (s.result && s.result.flags && s.result.flags.visible && s.hud && s.result.timestamp_msec > s.hud.timestamp_msec + 300) break;
		if (open(s.level)) { await drive.tap(s.level, 'card_0', s); await sleep(400); continue; }
		if (open(s.shop)) { await drive.tap(s.shop, 'skip', s); await sleep(400); continue; }
		if (open(s.guide)) { if (!(await drive.tap(s.guide, 'start', s))) await drive.tap(s.guide, 'skip', s); await sleep(400); continue; }
		if (open(s.contract)) { await drive.tap(s.contract, 'first_option', s); await sleep(400); continue; }
		if (!s.hud) { await sleep(200); continue; }
		const f = s.hud.flags;
		if (f.paused) { await drive.tap(s.hud, 'pause_resume', s); continue; }
		if (s.hud.controls.audio_prompt && s.hud.controls.audio_prompt.visible) { await drive.tap(s.hud, 'audio_prompt', s); continue; }
		if (Date.now() - stallSince > 25000) throw new Error('run stalled');
		const L = await live(page);
		if (!L) { await sleep(200); continue; }
		const c = L.r51.clarity || {};
		const relay = L.r51.relay || {};
		const fm = L.forge || {};
		// moments worth a picture
		if (def.id === 'centre' && ['warning', 'active'].includes(relay.phase) && (c.layers || []).length >= 2 && relay.distance >= 0 && relay.distance < 90) {
			if (await shot('centre-' + relay.pressure, { phase: relay.phase })) continue;
		}
		if ((c.stamps || []).length > 0 && await shot('lance-stamp')) continue;
		if (def.id === 'bloom') {
			if (L.r51.bloom_open && await shot('bloom-bud')) continue;
			if (L.r51.bloom_verdict_at >= 0 && L.r51.elapsed - L.r51.bloom_verdict_at < 1.0 && await shot('bloom-result')) continue;
			if ((c.plates || []).length > 0 && await shot('elite-plate')) continue;
		}
		if (def.id === 'forge') {
			if (fm.carried && await shot('forge-carry')) continue;
			if ((L.r51.edge_hints || 0) > 0 && await shot('danger-hint')) continue;
		}
		// steering: the far socket with a core in hand, the core, the open seal
		let target = null;
		const at = fm.at || {};
		if (fm.rects && fm.done === false && at.captain) target = fm.carried ? [at.far, at.captain] : [at.core, at.captain];
		else if (def.bot === 'seal' && relay.open && !relay.completed) target = [[relay.anchor_x, relay.anchor_y], [relay.captain_x, relay.captain_y]];
		let dir = null;
		if (target && target[0] && target[1]) {
			dir = [target[0][0] - target[1][0], target[0][1] - target[1][1]];
			if (Math.hypot(dir[0], dir[1]) < 14) dir = null;
		} else {
			const a = (L.r51.elapsed || 0) * 0.45;
			dir = [Math.cos(a) * 0.6, Math.sin(a) * 0.6];
		}
		// hold the formation the open seal asks for
		if (def.bot === 'seal' && relay.open && !relay.completed && L.r51.formation_id && relay.required && L.r51.formation_id !== relay.required && Date.now() - formationAt > 1500) {
			formationAt = Date.now();
			await drive.release();
			if (conf.mobile) await drive.tap(s.hud, 'formation', s);
			else await page.keyboard.press('q');
			continue;
		}
		await drive.steer(dir, s);
		await sleep(40);
	}
	await drive.release();
	await context.close();
	return { scene: def.id, missing: def.shots.filter((x) => !have[x]), errors, renderer };
}

async function main() {
	fs.mkdirSync(OUT, { recursive: true });
	const views = process.argv.slice(2).filter((v) => VIEWS[v]);
	const pick = views.length ? views : ['desktop', 'phone'];
	const browser = await chromium.launch({ headless: true, args: ['--mute-audio', '--disable-gpu', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
	const report = { generated_utc: new Date().toISOString(), url: BASE, rendering: 'headless Chromium, --disable-gpu + SwiftShader', input: { desktop: 'keyboard WASD + Q, mouse taps on cards', phone: 'touch joystick (CDP touch events) + taps' }, views: {} };
	const file = path.join(OUT, `clarity-capture-${pick.join('+')}.json`);
	try {
		for (const view of pick) {
			const conf = VIEWS[view];
			const rows = [], scenes = [];
			for (const def of SCENES) {
				try { scenes.push(await scene(browser, view, conf, def, rows)); }
				catch (e) { scenes.push({ scene: def.id, error: String(e && e.stack || e) }); log(view, def.id, 'failed', String(e)); }
				report.views[view] = { viewport: [conf.width, conf.height], dpr: conf.dpr, scenes, shots: rows };
				fs.writeFileSync(file, JSON.stringify(report, null, 1));
			}
		}
	} finally {
		await browser.close();
	}
	const missing = Object.values(report.views).flatMap((v) => v.scenes.flatMap((x) => (x.missing || []).map((m) => x.scene + '/' + m)));
	console.log(missing.length ? 'MISSING ' + missing.join(', ') : 'ALL SHOTS');
	console.log('R51_CLARITY_CAPTURE done ' + file);
}

if (require.main === module) main().catch((e) => { console.error(e); process.exitCode = 2; });
