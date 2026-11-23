// R51 C line: the first-seal lesson and the formation shapes on the real Web export.
//
// Opens the exported build in headless Chromium with software rendering only
// (SwiftShader; the GPU is kept for other work) and a fresh browser profile
// (a new save), starts 第八關珊潮遺都 through the existing QA entry
// (?cv_r19_test=1&cv_start_stage=tide) and plays with the game's own inputs.
// The squad stands still through the first seal wave so the lesson's timing is
// the game's: the bar is sampled every poll (game time, both lines, warning
// left). Shots: the lesson's first frame, the lesson with a tide (when an elite
// casts one inside the window), then the three formation shapes on the ground
// after switching with the formation button (touch) or Q (desktop), plus one
// frame in the middle of the 0.3 s morph.
//
// Usage: node tools/r51_teach_capture.cjs [phone] [desktop]
//   R51_URL         served Web export (default http://127.0.0.1:8155/)
//   R51_OUT         output folder (default docs/content/r51/c)
//   R48_PLAYWRIGHT  node_modules holding playwright-core (read only)
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const { Driver, UA, read, chromium } = require('./r48_forge_capture.cjs');
const BASE = process.env.R51_URL || 'http://127.0.0.1:8155/';
const OUT = path.resolve(process.env.R51_OUT || path.join(__dirname, '..', 'docs', 'content', 'r51', 'c'));
const VIEWS = {
	phone: { width: 844, height: 390, dpr: 3, mobile: true },
	desktop: { width: 1280, height: 720, dpr: 1, mobile: false },
};
const RUN_LIMIT_MS = 12 * 60 * 1000;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const log = (...a) => console.log(new Date().toISOString().slice(11, 19), ...a);

async function run(browser, view, conf) {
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
	for (const [k, v] of Object.entries({ cv_r19_test: '1', cv_r32_test: '1', cv_start_stage: 'tide' })) url.searchParams.set(k, v);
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
	log(view, 'start pressed; renderer', renderer);
	const shots = [], timeline = [];
	const have = {};
	// Battle shots wait for a running clock (no level-up, shop or guide on top);
	// the lesson's first frame is taken at once.
	const shot = async (name, extra = {}, settle = true) => {
		let now = await read(page);
		if (settle) {
			await sleep(250);
			const later = await read(page);
			const modal = [later.level, later.shop, later.guide, later.contract].some((p) => p && p.flags && p.flags.visible && later.hud && p.timestamp_msec > later.hud.timestamp_msec);
			if (!now.rt || !later.rt || later.rt.elapsed <= now.rt.elapsed || modal || (later.hud && later.hud.flags.paused)) return null;
			now = later;
		}
		const file = `${view}-${name}.png`;
		await page.screenshot({ path: path.join(OUT, file) });
		if (settle) {
			// A level-up or shop that opened while the (slow, software) shot was
			// taken voids it; the caller retries on a later frame.
			// The run clock must still move after the shot (a modal pauses it).
			const after = await read(page);
			await sleep(400);
			const after2 = await read(page);
			const opened = !after.rt || !after2.rt || after2.rt.elapsed <= after.rt.elapsed;
			if (opened || (after2.hud && after2.hud.flags.paused)) { fs.rmSync(path.join(OUT, file), { force: true }); log(view, 'shot', file, 'voided: a modal opened'); return null; }
		}
		const f = now.hud ? now.hud.flags : {};
		const relay = f.relay || {};
		// The camera follows the captain: the squad crop is the screen centre.
		const row = { shot: name, file, elapsed: f.elapsed, mission_text: f.mission_text, mission_fit: f.mission_fit, formation: f.formation_id, lesson: relay.lesson, template: relay.ground_template, crop_center: [conf.width * conf.dpr / 2, conf.height * conf.dpr / 2], crop_half: Math.round(conf.height * conf.dpr * 0.45), ...extra };
		shots.push(row);
		have[name] = true;
		log(view, 'shot', file, 't=' + (f.elapsed || 0).toFixed(2), JSON.stringify((f.mission_text || '').split('\n')));
		return row;
	};
	const t0 = Date.now();
	let lastElapsed = -1, stallSince = Date.now();
	let stage = 'lesson', switchAt = 0, order = ['ring', 'scatter'], morphShot = false;
	while (Date.now() - t0 < RUN_LIMIT_MS) {
		s = await read(page);
		if (s.rt && s.rt.elapsed !== lastElapsed) { lastElapsed = s.rt.elapsed; stallSince = Date.now(); }
		const stalled = Date.now() - stallSince > 1500;
		const open = (p) => p && p.flags && p.flags.visible && (stalled || !s.hud || p.timestamp_msec > s.hud.timestamp_msec);
		if (open(s.level)) { await drive.tap(s.level, 'card_0', s); await sleep(300); continue; }
		if (open(s.shop)) { await drive.tap(s.shop, 'skip', s); await sleep(300); continue; }
		if (open(s.guide)) { if (!(await drive.tap(s.guide, 'start', s))) await drive.tap(s.guide, 'skip', s); await sleep(300); continue; }
		if (open(s.contract)) { await drive.tap(s.contract, 'first_option', s); await sleep(300); continue; }
		if (!s.hud) { await sleep(150); continue; }
		const f = s.hud.flags;
		if (f.paused) { await drive.tap(s.hud, 'pause_resume', s); continue; }
		if (s.hud.controls.audio_prompt && s.hud.controls.audio_prompt.visible) { await drive.tap(s.hud, 'audio_prompt', s); continue; }
		if (Date.now() - stallSince > 30000) throw new Error('run stalled');
		const relay = f.relay || {};
		const lesson = relay.lesson || {};
		const lines = String(f.mission_text || '').split('\n');
		if (stage === 'lesson') {
			if (f.elapsed >= 8 && f.elapsed <= 18) timeline.push({ t: f.elapsed, active: lesson.active, warning_left: lesson.warning_left, phase: lesson.phase, line1: lines[0], line2: lines[1] || '', font: (f.mission_fit || {}).size });
			if (lesson.active && !have['lesson-start']) await shot('lesson-start', { warning_left: lesson.warning_left }, false);
			if (lesson.active && f.tide_required && !have['lesson-tide']) await shot('lesson-tide', { tide: f.tide_required }, false);
			if (lesson.until > 0 && f.elapsed > lesson.until + 0.5) { stage = 'wedge'; log(view, 'lesson over at', f.elapsed.toFixed(2)); }
			await sleep(60);
			continue;
		}
		// Formation shapes: let the morph finish, then shoot each shape.
		if (stage === 'wedge') {
			if (f.formation_id === 'wedge' && (relay.ground_template || {}).morph >= 1 && await shot('formation-wedge')) stage = 'switch';
			await sleep(100);
			continue;
		}
		if (stage === 'switch') {
			if (!order.length) break;
			const target = order[0];
			// Already there (an earlier press landed late): do not press again.
			if (f.formation_id === target) { switchAt = Date.now(); stage = 'morph'; morphShot = true; continue; }
			if (!f.formation_ready) { await sleep(150); continue; }
			if (conf.mobile) {
				await drive.tap(s.hud, 'formation', s);
				await sleep(250);
				const after = await read(page);
				await drive.tap(after.hud, 'formation_' + target, after);
			} else {
				await page.keyboard.press('q');
			}
			switchAt = Date.now();
			stage = 'morph';
			morphShot = false;
			continue;
		}
		if (stage === 'morph') {
			const tpl = relay.ground_template || {};
			if (!morphShot && tpl.shape === order[0] && tpl.morph > 0.15 && tpl.morph < 0.85) { await shot(`formation-${order[0]}-morph`, { morph: tpl.morph }, false); morphShot = true; }
			if (tpl.shape === order[0] && tpl.morph >= 1 && Date.now() - switchAt > 700 && await shot(`formation-${order[0]}`)) { order.shift(); stage = 'switch'; }
			else if (Date.now() - switchAt > 6000) { log(view, 'switch to', order[0], 'not seen; retry'); stage = 'switch'; }
			await sleep(30);
			continue;
		}
	}
	await drive.release();
	await context.close();
	return { renderer, errors, shots, timeline };
}

async function main() {
	fs.mkdirSync(OUT, { recursive: true });
	const pick = process.argv.slice(2).filter((v) => VIEWS[v]);
	const views = pick.length ? pick : Object.keys(VIEWS);
	const browser = await chromium.launch({ headless: true, args: ['--mute-audio', '--disable-gpu', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
	const report = { generated_utc: new Date().toISOString(), url: BASE, rendering: 'headless Chromium, --disable-gpu + SwiftShader', views: {} };
	let failed = false;
	try {
		for (const view of views) {
			const conf = VIEWS[view];
			try {
				const result = await run(browser, view, conf);
				const timeline = result.timeline;
				const shown = timeline.filter((row) => row.active);
				const first = shown[0] || null;
				// The lesson line is the one carrying 封得快 (the plain-words lesson).
				const lessonLine = (shown.find((row) => row.line1.includes('封得快')) || { line1: '' }).line1;
				const replaced = shown.filter((row) => row.line1 !== lessonLine);
				report.views[view] = {
					viewport: [conf.width, conf.height], dpr: conf.dpr, input: conf.mobile ? 'touch (CDP touch events)' : 'keyboard Q',
					lesson: first ? { line: lessonLine, first_sample_line: first.line1, first_seen_at: first.t, warning_left_at_first_sample: first.warning_left, last_seen_at: shown[shown.length - 1].t, shown_seconds: Math.round((shown[shown.length - 1].t - first.t) * 100) / 100, samples: shown.length, samples_with_other_first_line: replaced.length, tide_on_second_line: shown.some((row) => /^潮/.test(row.line2)) } : null,
					...result,
				};
				const missing = ['lesson-start', 'formation-wedge', 'formation-ring', 'formation-scatter'].filter((n) => !result.shots.some((row) => row.shot === n));
				if (missing.length) { failed = true; report.views[view].missing = missing; }
			} catch (e) {
				failed = true;
				report.views[view] = { error: String(e && e.stack || e) };
				log(view, 'failed', String(e));
			}
			fs.writeFileSync(path.join(OUT, 'teach-capture.json'), JSON.stringify(report, null, 1));
		}
	} finally {
		await browser.close();
	}
	fs.writeFileSync(path.join(OUT, 'teach-capture.json'), JSON.stringify(report, null, 1));
	console.log(failed ? 'R51_TEACH_CAPTURE status=INCOMPLETE' : 'R51_TEACH_CAPTURE status=CAPTURED');
	process.exitCode = failed ? 1 : 0;
}

main().catch((e) => { console.error(e); process.exitCode = 2; });
