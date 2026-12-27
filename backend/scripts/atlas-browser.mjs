import assert from 'node:assert/strict';
import { chromium } from 'playwright-core';

export async function exerciseAtlas(base, demo = false) {
	const browser = await chromium.launch({ channel: process.env.WWT_BROWSER || 'chrome', headless: true });
	try {
		const page = await browser.newPage({ viewport: { width: 1360, height: 1024 } });
		page.setDefaultTimeout(20000);
		const requests = [];
		const errors = [];
		page.on('pageerror', (error) => errors.push(error.name));
		page.on('request', (request) => {
			if (request.method() === 'POST') requests.push(request.postDataJSON().coordinates);
		});
		const button = (name) => page.getByRole('button', { name, exact: true });
		const generate = button('Generate missing quadrants');
		await page.goto(base + '/world', { waitUntil: 'networkidle' });
		await page.getByText('No quadrants generated yet.').waitFor();
		assert.equal(await page.getByText(/Temporary demo/).count(), demo ? 1 : 0);
		assert.equal(await page.getByText(/permanently saves/).count(), demo ? 0 : 1);
		await button('Zoom in').click();
		await page.getByText('3×3', { exact: true }).waitFor();
		await button('Zoom out').click();
		await page.getByText('5×5', { exact: true }).waitFor();
		assert.equal(requests.length, 0);
		await generate.click();
		await page.getByText('Boundaries match', { exact: true }).waitFor();
		assert.equal(requests[0].length, 9);
		assert.equal(await generate.isDisabled(), true);
		const canvas = page.locator('canvas');
		const pixel = () => canvas.evaluate((c) => [...c.getContext('2d').getImageData(c.width / 2, c.height / 2, 1, 1).data]);
		const color = await pixel();
		assert.equal(color[3], 255);
		await page.getByRole('link', { name: 'Elevation' }).click();
		await page.getByText('8 m', { exact: false }).first().waitFor();
		assert.notDeepEqual(await pixel(), color);
		await button('Toggle overlays').click();
		assert.equal(await button('Toggle overlays').getAttribute('aria-pressed'), 'false');
		await button('Toggle overlays').click();
		const box = await canvas.boundingBox();
		const x = box.x + box.width / 2, y = box.y + box.height / 2;
		await page.mouse.move(x, y);
		await page.mouse.down();
		await page.mouse.move(x - box.width / 5, y, { steps: 8 });
		await page.mouse.up();
		await page.getByText(/Generate 3 missing/).waitFor();
		assert.equal(requests.length, 1);
		await generate.click();
		await page.getByText(/12 quadrants/).waitFor();
		assert.deepEqual(requests[1], [{ x: 2, y: -1 }, { x: 2, y: 0 }, { x: 2, y: 1 }]);
		await button('West').click();
		await page.waitForURL(/x=0&y=0/);
		await page.getByRole('link', { name: 'Inspect quadrant 0, 0' }).click();
		await page.getByText('Terrain at center').waitFor();
		await page.getByRole('link', { name: 'Center atlas here' }).click();
		await page.waitForURL(/layer=elevation/);
		await page.locator('#center-x').fill('-1');
		await button('Go').click();
		await page.waitForURL(/x=-1/);
		await page.setViewportSize({ width: 390, height: 844 });
		assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth));
		assert.equal(requests.length, 2);
		assert.deepEqual(errors, []);
		console.log('Browser passed: zoom, layers, drag, 9 then 3, inspector, form, narrow layout.');
	} finally { await browser.close(); }
}
