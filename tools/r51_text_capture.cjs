// R51 A line: photographs the R51 text fixtures in a real Web export.
//
// Headless Chromium with software rendering only (SwiftShader; the GPU is kept
// for other work) opens the capture build (main scene ContentR51TextShowcase,
// see tools/r51_text_capture.py) once per screen with ?r51=<mode>, waits for
// the page to publish window.__cvR51 (the text audit measured with the
// browser's own fonts), checks the renderer string and takes a screenshot.
// The world map is tapped on the 01 card with a real touch (plus the
// compatibility mouse move a phone browser sends after a tap) and shot 1.6 s
// later, which is when the old hover hint used to appear (review picture 26).
//
// Usage: node tools/r51_text_capture.cjs
//   R51_URL         served capture build (default http://127.0.0.1:8153/)
//   R51_OUT         output folder (screenshots + r51-text-capture.json)
//   R51_LABEL       before | after (file name prefix)
//   R51_PLAYWRIGHT  node_modules holding playwright-core (read only)
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const PW = process.env.R51_PLAYWRIGHT || 'C:/Users/digimkt/Desktop/遊戲/pixel-idle-farm-skill/node_modules';
const { chromium } = require(path.join(PW, 'playwright-core'));
const BASE = process.env.R51_URL || 'http://127.0.0.1:8153/';
const OUT = path.resolve(process.env.R51_OUT || 'docs/content/r51/a');
const LABEL = process.env.R51_LABEL || 'after';
const UA = 'Mozilla/5.0 (Linux; Android 15; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Mobile Safari/537.36';
const SHOTS = [
	{ id: '14-result-endless-defeat', mode: 'result-defeat', width: 844, height: 390, dpr: 3, mobile: true },
	{ id: '14b-result-records', mode: 'result-records', width: 844, height: 390, dpr: 3, mobile: true },
	{ id: '13-result-escort-portrait', mode: 'result-escort', width: 390, height: 844, dpr: 3, mobile: true },
	{ id: '12-result-one-page', mode: 'result-single', width: 844, height: 390, dpr: 3, mobile: true },
	{ id: '25-hud-endless-timer', mode: 'hud-endless', width: 844, height: 390, dpr: 3, mobile: true },
	{ id: '24-missions-portrait', mode: 'missions', width: 430, height: 932, dpr: 3, mobile: true },
	{ id: '03-preparation-desktop', mode: 'prep-spec', width: 1366, height: 600, dpr: 2, mobile: false },
	{ id: '26-world-map-after-touch', mode: 'worldmap', width: 844, height: 390, dpr: 3, mobile: true, tap: 'card' },
];
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const log = (...a) => console.log(new Date().toISOString().slice(11, 19), ...a);

async function shoot(browser, shot) {
	const context = await browser.newContext({ viewport: { width: shot.width, height: shot.height }, deviceScaleFactor: shot.dpr, hasTouch: shot.mobile, isMobile: shot.mobile, userAgent: shot.mobile ? UA : undefined, serviceWorkers: 'block' });
	const page = await context.newPage();
	const errors = [];
	page.on('pageerror', (e) => errors.push(String(e)));
	page.on('console', (m) => { if (m.type() === 'error' && !/invalid UID|resource_format_binary\.cpp|GDScript backtrace|^\s+\[\d+\]|Failed to load resource/.test(m.text())) errors.push(m.text()); });
	// The capture build skips the PWA finalizer, so its manifest/icon links 404.
	const missing = [];
	page.on('response', (r) => { if (r.status() >= 400) missing.push(`${r.status()} ${new URL(r.url()).pathname}`); });
	try {
		const url = new URL(BASE);
		url.pathname = url.pathname.replace(/\/?$/, '/') + 'index.html';
		url.searchParams.set('r51', shot.mode);
		await page.goto(url.href, { timeout: 180000 });
		const renderer = await page.evaluate(() => {
			const c = document.createElement('canvas'), gl = c.getContext('webgl2') || c.getContext('webgl');
			const ext = gl && gl.getExtension('WEBGL_debug_renderer_info');
			return gl ? String(gl.getParameter(ext ? ext.UNMASKED_RENDERER_WEBGL : gl.RENDERER)) : 'none';
		});
		if (!/SwiftShader/i.test(renderer)) throw new Error('hardware renderer refused: ' + renderer);
		await page.waitForFunction(() => window.__cvR51 && window.__cvR51.ready, null, { timeout: 240000 });
		await sleep(1200);
		let state = await page.evaluate(() => window.__cvR51);
		let tapped = null;
		if (shot.tap) {
			const r = state.targets[shot.tap];
			if (!r) throw new Error('no tap target ' + shot.tap);
			tapped = [r[0] + r[2] / 2, r[1] + r[3] / 2];
			await page.touchscreen.tap(tapped[0], tapped[1]);
			// Chrome on a phone follows a tap with compatibility mouse events at
			// the same point; the engine then treats the pointer as resting there.
			await page.mouse.move(tapped[0], tapped[1]);
			await sleep(1600);
			state = await page.evaluate(() => window.__cvR51);
		}
		const file = `${LABEL}/${shot.id}.png`;
		fs.mkdirSync(path.join(OUT, LABEL), { recursive: true });
		await page.screenshot({ path: path.join(OUT, file) });
		log(shot.id, 'boxes', state.text_boxes, 'issues', state.issues.length, 'tooltip', state.tooltip || '-');
		return { id: shot.id, mode: shot.mode, file, viewport: [shot.width, shot.height], dpr: shot.dpr, input: shot.mobile ? 'phone (touch)' : 'desktop (mouse)', renderer, tapped, text_boxes: state.text_boxes, issues: state.issues, tooltip: state.tooltip, selected: state.selected, gold_font: state.gold_font, gold: state.gold, pages: state.pages, pager_disabled: state.pager_disabled, timer: state.timer, page_errors: errors, missing_files: missing };
	} finally {
		await context.close();
	}
}

async function main() {
	fs.mkdirSync(OUT, { recursive: true });
	const browser = await chromium.launch({ headless: true, args: ['--mute-audio', '--disable-gpu', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
	const report = { generated_utc: new Date().toISOString(), label: LABEL, url: BASE, rendering: 'headless Chromium, --disable-gpu + SwiftShader', shots: [] };
	let failed = false;
	try {
		for (const shot of SHOTS) {
			try { report.shots.push(await shoot(browser, shot)); }
			catch (e) { failed = true; report.shots.push({ id: shot.id, error: String(e && e.stack || e) }); log(shot.id, 'failed', String(e)); }
		}
	} finally {
		await browser.close();
	}
	fs.writeFileSync(path.join(OUT, `${LABEL}/r51-text-capture.json`), JSON.stringify(report, null, 1));
	const issues = report.shots.reduce((n, s) => n + (s.issues ? s.issues.length : 0), 0);
	console.log(`R51_TEXT_CAPTURE label=${LABEL} shots=${report.shots.length} issues=${issues} status=${failed ? 'INCOMPLETE' : 'CAPTURED'}`);
	process.exitCode = failed ? 1 : 0;
}

main().catch((e) => { console.error(e); process.exitCode = 2; });
