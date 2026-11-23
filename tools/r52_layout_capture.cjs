// R52 C line: photographs the portrait pages and results in a real Web export.
//
// Headless Chromium with software rendering only (SwiftShader; the GPU is kept
// for other work) opens the capture build (main scene ContentR52LayoutShowcase,
// see tools/r52_layout_capture.py) once per shot with ?r52=<mode>&ui=<size>,
// waits for window.__cvR52 (the text and button audit measured with the
// browser's own fonts), checks the renderer string and takes a screenshot.
// Clicks on the pinned map button and the pager are covered by
// scripts/debug/content_r52_layout_test.gd; this tool only photographs.
//
// Usage: node tools/r52_layout_capture.cjs
//   R52_URL         served capture build (default http://127.0.0.1:8159/)
//   R52_OUT         output folder (screenshots + r52-layout-capture.json)
//   R52_PLAYWRIGHT  node_modules holding playwright-core (read only)
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const PW = process.env.R52_PLAYWRIGHT || 'C:/Users/digimkt/Desktop/遊戲/pixel-idle-farm-skill/node_modules';
const { chromium } = require(path.join(PW, 'playwright-core'));
const BASE = process.env.R52_URL || 'http://127.0.0.1:8159/';
const OUT = path.resolve(process.env.R52_OUT || 'docs/content/r52/c');
const UA = 'Mozilla/5.0 (Linux; Android 15; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Mobile Safari/537.36';
const phone = (id, mode, width, height, ui = 1) => ({ id, mode, width, height, ui, dpr: 3, mobile: true });
const SHOTS = [
	phone('24-missions-320', 'missions', 320, 568),
	phone('24-missions-390', 'missions', 390, 844),
	phone('26-world-map-844', 'worldmap', 844, 390),
	phone('26-world-map-320', 'worldmap', 320, 568),
	phone('13-result-escort-320', 'result-escort', 320, 568),
	phone('13-result-escort-390', 'result-escort', 390, 844),
	phone('14-result-endless-390', 'result-defeat', 390, 844),
	phone('14-result-endless-844', 'result-defeat', 844, 390),
	phone('14b-result-details-320', 'result-records', 320, 568),
	phone('01-prep-crew-320-max', 'prep-crew', 320, 568, 2),
	phone('03-prep-spec-320', 'prep-spec', 320, 568),
	{ id: '03-prep-spec-1366', mode: 'prep-spec', width: 1366, height: 600, ui: 1, dpr: 2, mobile: false },
];
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const log = (...a) => console.log(new Date().toISOString().slice(11, 19), ...a);

async function shoot(browser, shot) {
	const context = await browser.newContext({ viewport: { width: shot.width, height: shot.height }, deviceScaleFactor: shot.dpr, hasTouch: shot.mobile, isMobile: shot.mobile, userAgent: shot.mobile ? UA : undefined, serviceWorkers: 'block' });
	const page = await context.newPage();
	const errors = [];
	page.on('pageerror', (e) => errors.push(String(e)));
	page.on('console', (m) => { if (m.type() === 'error' && !/invalid UID|resource_format_binary\.cpp|GDScript backtrace|^\s+\[\d+\]|Failed to load resource/.test(m.text())) errors.push(m.text()); });
	const external = [];
	page.on('request', (r) => { const u = new URL(r.url()); if (!['127.0.0.1', 'localhost'].includes(u.hostname) && u.protocol.startsWith('http')) external.push(r.url()); });
	try {
		const url = new URL(BASE);
		url.pathname = url.pathname.replace(/\/?$/, '/') + 'index.html';
		url.searchParams.set('r52', shot.mode);
		url.searchParams.set('ui', String(shot.ui));
		await page.goto(url.href, { timeout: 180000 });
		const renderer = await page.evaluate(() => {
			const c = document.createElement('canvas'), gl = c.getContext('webgl2') || c.getContext('webgl');
			const ext = gl && gl.getExtension('WEBGL_debug_renderer_info');
			return gl ? String(gl.getParameter(ext ? ext.UNMASKED_RENDERER_WEBGL : gl.RENDERER)) : 'none';
		});
		if (!/SwiftShader/i.test(renderer)) throw new Error('hardware renderer refused: ' + renderer);
		await page.waitForFunction(() => window.__cvR52 && window.__cvR52.ready, null, { timeout: 240000 });
		await sleep(1200);
		const state = await page.evaluate(() => window.__cvR52);
		const file = `${shot.id}.png`;
		fs.mkdirSync(OUT, { recursive: true });
		await page.screenshot({ path: path.join(OUT, file) });
		log(shot.id, 'boxes', state.text_boxes, 'buttons', state.buttons, 'issues', state.issues.length, 'smallest', state.smallest_px);
		const { ready, ...rest } = state;
		return { id: shot.id, file, viewport: [shot.width, shot.height], dpr: shot.dpr, input: shot.mobile ? 'phone (touch)' : 'desktop (mouse)', renderer, ...rest, page_errors: errors, external_requests: external };
	} finally {
		await context.close();
	}
}

async function main() {
	fs.mkdirSync(OUT, { recursive: true });
	const browser = await chromium.launch({ headless: true, args: ['--mute-audio', '--disable-gpu', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
	const report = { generated_utc: new Date().toISOString(), url: BASE, rendering: 'headless Chromium, --disable-gpu + SwiftShader', shots: [] };
	let failed = false;
	try {
		for (const shot of SHOTS) {
			try { report.shots.push(await shoot(browser, shot)); }
			catch (e) { failed = true; report.shots.push({ id: shot.id, error: String(e && e.stack || e) }); log(shot.id, 'failed', String(e)); }
		}
	} finally {
		await browser.close();
	}
	fs.writeFileSync(path.join(OUT, 'r52-layout-capture.json'), JSON.stringify(report, null, 1));
	const issues = report.shots.reduce((n, s) => n + (s.issues ? s.issues.length : 0), 0);
	console.log(`R52_LAYOUT_CAPTURE shots=${report.shots.length} issues=${issues} status=${failed ? 'INCOMPLETE' : 'CAPTURED'}`);
	process.exitCode = failed ? 1 : 0;
}

main().catch((e) => { console.error(e); process.exitCode = 2; });
