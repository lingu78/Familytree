const { chromium } = require('playwright');
(async () => {
  const b = await chromium.launch();
  const pg = await b.newPage({ viewport: { width: 2622, height: 1475 }, deviceScaleFactor: 2 });
  for (const l of ['sv', 'no', 'en-US']) {
    await pg.goto('file:///tmp/hdr/out/' + l + '.html'); await pg.waitForTimeout(300);
    await pg.screenshot({ path: '/tmp/hdr/out/' + l + '.png' });
  }
  await b.close();
})();
