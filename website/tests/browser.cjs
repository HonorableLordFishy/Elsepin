/* Development-only browser regression checks. No browser dependency is exported. */
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { createRequire } = require('node:module');
const qaRequire = process.env.ELSEPIN_QA_MODULES
  ? createRequire(path.resolve(process.env.ELSEPIN_QA_MODULES, '..', 'package.json')) : require;
const { chromium, webkit } = qaRequire('playwright');
const { AxeBuilder } = qaRequire('@axe-core/playwright');
const base = process.env.ELSEPIN_PREVIEW_URL || 'http://127.0.0.1:8770/';
const output = path.resolve(process.env.ELSEPIN_QA_OUTPUT || '.build/website-qa/verified');
const report = { checks: [], accessibility: [], requests: [], errors: [], metrics: {} };
const documentRoutes = ['guide.html', 'privacy.html', 'licenses.html', '404.html'];
const siteIcon = 'img[data-site-icon]';
const iconPreference = 'elsepin.siteIcon';
let activeBrowser;
fs.mkdirSync(output, { recursive:true });

async function check(name, work) {
  try { await work(); report.checks.push({name,pass:true}); console.log('PASS ' + name); }
  catch (error) { report.checks.push({name,pass:false,error:error.stack}); console.error('FAIL ' + name + ': ' + error.message); }
}
async function settled(page) {
  await page.evaluate(async () => {
    await document.fonts.ready;
    await Promise.all(document.getAnimations().filter(animation => animation.timeline === document.timeline).map(animation => animation.finished.catch(() => {})));
  });
}
async function layout(page) {
  const problems = await page.evaluate(() => {
    const elements = [...document.querySelectorAll('body *')].filter(element => {
      if (!(element instanceof HTMLElement) || element.matches('.skip,.sr-only') || element.closest('[aria-hidden="true"]')) return false;
      const rect = element.getBoundingClientRect();
      return rect.width > 0 && (rect.right > innerWidth + 1 || rect.left < -1);
    });
    return { viewport:innerWidth, width:document.documentElement.scrollWidth,
      elements:elements.slice(0,10).map(element => element.tagName + '.' + element.className) };
  });
  assert(problems.width <= problems.viewport + 1 && !problems.elements.length, JSON.stringify(problems));
}
async function accessibility(page, name, scope) {
  let scan = new AxeBuilder({page}).withTags(['wcag2a','wcag2aa','wcag21aa']);
  if (scope) scan = scan.include(scope);
  const result = await scan.analyze();
  const violations = result.violations.map(item => ({id:item.id,impact:item.impact,nodes:item.nodes.map(node => ({target:node.target,summary:node.failureSummary}))}));
  report.accessibility.push({name,violations});
  assert.equal(violations.length,0,JSON.stringify(violations));
}
async function newPage(browser, options={}) {
  const context = await browser.newContext(options);
  const page = await context.newPage();
  page.on('pageerror', error => report.errors.push({url:page.url(),message:error.message}));
  page.on('response', response => {
    if (response.status() >= 400) report.errors.push({url:response.url(),status:response.status()});
  });
  page.on('request', request => report.requests.push(request.url()));
  return {context,page};
}
async function go(page, route='index.html') {
  const response = await page.goto(new URL(route,base).href,{waitUntil:'networkidle'});
  assert([200,304].includes(response.status()),`Unexpected HTTP ${response.status()} for ${route}`);
  await settled(page);
}
async function capture(page, name, selector) {
  if (selector) await page.locator(selector).screenshot({path:path.join(output,name+'.png')});
  else await page.screenshot({path:path.join(output,name+'.png'),fullPage:true});
}
async function tapInViewport(page, target) {
  const point = await target.evaluate(node => {
    const box = node.getBoundingClientRect();
    const x = box.left + box.width / 2, y = box.top + box.height / 2;
    return {x,y,visible:box.top >= 0 && box.bottom <= innerHeight && node.contains(document.elementFromPoint(x,y))};
  });
  assert(point.visible,`Expected a visible touch target without scrolling: ${target}`);
  await page.touchscreen.tap(point.x,point.y);
}

(async()=>{
  for (const engine of ['chromium','webkit']) {
    const type = engine === 'chromium' ? chromium : webkit;
    activeBrowser = await type.launch({headless:true,...(engine === 'chromium' && process.env.CHROMIUM_EXECUTABLE ? {executablePath:process.env.CHROMIUM_EXECUTABLE} : {})});
    const {context,page} = await newPage(activeBrowser,{viewport:{width:1440,height:1000}});
    await go(page);
    await check(engine + ': skip link transfers keyboard focus to main',async()=>{
      await page.keyboard.press('Tab');
      assert(await page.locator('.skip').evaluate(node=>node===document.activeElement));
      await page.keyboard.press('Enter');
      assert.equal(await page.evaluate(()=>document.activeElement.id),'main');
    });
    await check(engine + ': initial preview matches native defaults', async()=>{
      assert.equal(await page.getAttribute('body','data-preview-ready'),'true');
      assert.equal(await page.locator('[data-theme][aria-pressed=true]').getAttribute('data-theme'),'afterhours');
      assert.equal(await page.locator('[data-icon][aria-pressed=true]').count(),1);
      assert.equal(await page.locator('#mode, #surface, #mode-help, #demo-teleport').count(),0);
      assert.equal(await page.locator('#studio select').count(),0);
      assert.equal(await page.locator('#preview-route-card button, #preview-route-card a').count(),0);
      assert(await page.locator('#phone').evaluate(node=>node.classList.contains('glass')));
      const pickers = await page.locator('#studio-body').evaluate(node => {
        const icon = node.querySelector('#icons');
        const theme = node.querySelector('#themes');
        return Boolean(icon.compareDocumentPosition(theme) & Node.DOCUMENT_POSITION_FOLLOWING);
      });
      assert(pickers,'The app icon picker appears before the theme picker');
    });
    await check(engine + ': preview dialog opens from every entry, restores state and keyboard focus',async()=>{
      const triggers=page.locator('[data-open-preview]');
      for(let i=0;i<await triggers.count();i++) {
        const trigger=triggers.nth(i); await trigger.click(); await settled(page);
        assert(await page.locator('#preview-dialog').isVisible());
        assert.equal(await page.locator('#dialog-body #studio-body').count(),1);
        assert.equal(await page.locator('#phone').count(),1);
        await page.locator('[data-theme=ion]').click();
        await page.locator('[data-place=gardens]').click();
        assert.equal(await page.locator('#tray-title').innerText(),'Garden Gate');
        assert.equal(await page.locator('#phone [data-place=gardens]').getAttribute('aria-pressed'),'true');
        assert.equal(await page.locator('#preview-route-card button').count(),0);
        await page.keyboard.press('Escape');
        await page.waitForFunction(()=>document.querySelector('#studio-slot #studio-body'));
        assert(await trigger.evaluate(node=>node===document.activeElement));
        assert.equal(await page.locator('#theme-name').innerText(),'Ion');
        await page.locator('#reset-preview').click();
      }
      await page.locator('.hero [data-open-preview]').focus(); await page.keyboard.press('Enter');
      await accessibility(page,engine+'-dialog');
      await capture(page,engine+'-dialog','#preview-dialog');
      await page.locator('#close-preview').click();
      await page.waitForFunction(()=>document.querySelector('#studio-slot #studio-body'));
    });
    await check(engine + ': photos open inline and close in the same spot at phone and desktop widths',async()=>{
      const originalSize = page.viewportSize();
      try {
        assert.deepEqual(await page.locator('#experience .capture-tile h3').allTextContents(),
          ['Pick a location','Plan your route','Keep your favorites','Follow the trip']);
        for (const width of [390, 1440]) {
          await page.setViewportSize({width, height: 844});
          const cards = page.locator('#experience .capture-photo');
          await page.locator('.hero-photo summary').click();
          for (const [key, index] of [['ArrowRight', 1], ['ArrowLeft', 0], ['ArrowLeft', 3], ['ArrowRight', 0]]) {
            await page.keyboard.press(key);
            await cards.nth(index).locator('.photo-close').waitFor();
            assert.equal(await page.locator('.photo-viewer[open]').count(), 1);
            assert(await cards.nth(index).locator('summary').evaluate(el => el === document.activeElement));
          }
          await page.keyboard.press('Escape');
          for (const viewer of await page.locator('.photo-viewer').all()) {
            const toggle = viewer.locator('summary');
            await toggle.scrollIntoViewIfNeeded();
            const url = page.url();
            const top = await page.evaluate(() => window.scrollY);
            const initial = await viewer.boundingBox();
            await toggle.click();
            await viewer.locator('.photo-close').waitFor();
            assert.equal(page.url(), url);
            const expanded = await viewer.boundingBox();
            assert(Math.abs(initial.height - expanded.height) < 2);
            const photo = viewer.locator('.photo-scroll img');
            await photo.evaluate(el => el.decode());
            assert.deepEqual(await photo.evaluate(el => [el.naturalWidth,el.naturalHeight]),[720,1420]);
            const scroller = viewer.locator('.photo-scroll');
            assert(await scroller.evaluate(el => el.scrollHeight > el.clientHeight));
            await scroller.evaluate(el => { el.scrollTop = el.scrollHeight; });
            await viewer.locator('.photo-close').click();
            assert.equal(await viewer.evaluate(el => el.open), false);
            assert(Math.abs(await page.evaluate(() => window.scrollY) - top) < 2);
            await toggle.focus();
            await page.keyboard.press('Enter');
            await viewer.locator('.photo-close').waitFor();
            assert.equal(await scroller.evaluate(el => el.scrollTop), 0);
            await page.keyboard.press('Escape');
            assert.equal(await viewer.evaluate(el => el.open), false);
            assert(await toggle.evaluate(el => el === document.activeElement));
          }
        }
        const library = page.locator('.library-tile details');
        await library.locator('summary').click();
        await page.locator('#capture-title').click();
        assert.equal(await library.evaluate(el => el.open), false);
        await page.locator('#experience').scrollIntoViewIfNeeded();
        await capture(page,engine+'-native-gallery','#experience');
      } finally { await page.setViewportSize(originalSize); }
    });
    await check(engine + ': phone touch opens both previews and keeps Close reachable',async()=>{
      const {context,page} = await newPage(activeBrowser,{viewport:{width:320,height:480},isMobile:true,hasTouch:true,deviceScaleFactor:2});
      try {
        await go(page);
        const dialog = page.locator('#preview-dialog');
        const close = page.locator('#close-preview');
        for (const trigger of await page.locator('[data-open-preview]').all()) {
          await trigger.scrollIntoViewIfNeeded();
          const position = await page.evaluate(()=>scrollY);
          await tapInViewport(page,trigger);
          await dialog.waitFor();
          const scroller = dialog.locator('.dialog-scroll');
          assert(await scroller.evaluate(node=>{
            node.scrollTop = node.scrollHeight;
            return node.scrollTop > 0;
          }));
          await tapInViewport(page,close);
          await page.waitForFunction(()=>document.querySelector('#studio-slot #studio-body'));
          assert(await trigger.evaluate(node=>node===document.activeElement));
          assert(Math.abs(await page.evaluate(()=>scrollY)-position)<2);
        }
        for (const viewer of await page.locator('.photo-viewer').all()) {
          const summary = viewer.locator('summary');
          const edge = await summary.evaluate(node=>{
            scrollTo({top:scrollY+node.getBoundingClientRect().top-innerHeight+60,behavior:'instant'});
            const rect = node.getBoundingClientRect();
            return {x:rect.left+rect.width/2,y:rect.top+30,scroll:scrollY};
          });
          await page.touchscreen.tap(edge.x,edge.y);
          const closePhoto = viewer.locator('.photo-close');
          await closePhoto.waitFor();
          await viewer.locator('.photo-scroll').evaluate(node=>{node.scrollTop=node.scrollHeight;});
          await tapInViewport(page,closePhoto);
          assert.equal(await viewer.evaluate(node=>node.open),false);
          assert(await summary.evaluate(node=>node===document.activeElement));
          assert(Math.abs(await page.evaluate(()=>scrollY)-edge.scroll)<2);
        }
      } finally { await context.close(); }
    });
    await check(engine + ': screenshots, pricing and setup work with WebGL unavailable',async()=>{
      const {context: fallback, page: plain}=await newPage(activeBrowser,{viewport:{width:390,height:844},isMobile:true,hasTouch:true});
      try {
        await plain.addInitScript(()=>{
          const getContext=HTMLCanvasElement.prototype.getContext;
          HTMLCanvasElement.prototype.getContext=function(kind,...args){
            return kind.startsWith('webgl')?null:getContext.call(this,kind,...args);
          };
        });
        await go(plain);
        assert(['fallback','opaque'].includes(await plain.locator('#route-atlas').getAttribute('data-elsepin-glass')));
        assert(await plain.locator('.hero-capture').evaluate(img=>img.complete&&img.naturalWidth===720));
        assert(await plain.locator('.route-lens').isVisible());
        await tapInViewport(plain,plain.locator('.hero-preview'));
        assert(await plain.locator('#preview-dialog').isVisible());
        await tapInViewport(plain,plain.locator('#close-preview'));
        await plain.waitForFunction(()=>document.querySelector('#studio-slot #studio-body'));
        const cards = plain.locator('#pricing .plan-card');
        const names = await cards.locator('h3').allTextContents();
        assert.deepEqual(names.map(name=>name.trim()),['Vanish Mobile','Ghost Me','Elsepin']);
        assert.equal(await cards.nth(2).evaluate(node=>node.classList.contains('plan-card--featured')),true);
        assert.equal(await plain.locator('#pricing .plan-card--featured').count(),1);
        assert.deepEqual(await cards.locator('.plan-rate').allTextContents().then(values=>values.map(value=>value.trim().match(/\$[\d.]+/)?.[0])),['$74.99','$69.95','$0']);
        for (const [position, minimum] of [6,8,12].entries()) {
          const list = cards.nth(position).locator('.plan-features li');
          assert(await list.count() >= minimum);
          assert(await list.last().isVisible());
        }
        const sources = await plain.locator('#pricing a').evaluateAll(links => links.map(link => new URL(link.href).hostname.replace(/^www\./,'')));
        for (const domain of ['getvanish.app','getghostme.com']) assert(sources.includes(domain));
        const release = new URL(await plain.locator('.hero .button').getAttribute('href'));
        assert.equal(release.hostname, 'github.com');
        assert.match(release.pathname, /^\/N3moStudio\/Elsepin-Releases\/releases\/tag\/v[\d.]+$/);
        await plain.locator('.nav-toggle').click();
        await plain.locator('.site-header a[href="guide.html"]').click();
        assert.match(await plain.title(),/Setup guide/);
      } finally { await fallback.close(); }
    });
    await check(engine + ': competitor plans open separate tabs and keep the comparison in place',async()=>{
      const {context,page} = await newPage(activeBrowser,{viewport:{width:1440,height:900}});
      try {
        const destinations = ['https://getvanish.app/mobile','https://www.getghostme.com/pricing'];
        for (const url of destinations) {
          await context.route(url,route=>route.fulfill({body:'<!doctype html><title>External plan</title>',contentType:'text/html'}));
        }
        await go(page);
        const original = page.url();
        for (const url of destinations) {
          const link = page.locator(`#pricing .plan-action[href="${url}"]`);
          await link.scrollIntoViewIfNeeded();
          const position = await page.evaluate(()=>scrollY);
          const [popup] = await Promise.all([page.waitForEvent('popup'),link.click()]);
          await popup.waitForLoadState();
          assert.equal(popup.url(),url);
          assert(await popup.evaluate(()=>window.opener===null && document.referrer===''));
          assert.equal(page.url(),original);
          assert(Math.abs(await page.evaluate(()=>scrollY)-position)<2);
          await popup.close();
        }
      } finally { await context.close(); }
    });
    await check(engine + ': every theme updates the preview palette',async()=>{
      await page.emulateMedia({colorScheme:'light'});
      for (const id of await page.locator('#themes [data-theme]').evaluateAll(nodes=>nodes.map(node=>node.dataset.theme))) {
        await page.locator(`#themes [data-theme=${id}]`).click();
        await settled(page);
        const palette = await page.evaluate(id=>{
          const theme = window.ELSEPIN_CATALOG.themes.find(item=>item.id===id);
          const phone = document.querySelector('#phone');
          return {
            actual:phone.style.getPropertyValue('--accent'),
            expected:theme[theme.mode==='dark'?'dark':'light'].accent
          };
        },id);
        assert.equal(palette.actual,palette.expected);
        assert.equal(await page.locator('#themes [aria-pressed=true]').getAttribute('data-theme'),id);
        if (engine === 'chromium') await accessibility(page,id,'#phone');
      }
    });
    await check(engine + ': tabs show one screen at a time with stacked icons and labels',async()=>{
      for (const screen of ['map','library','settings']) {
        const tab = page.locator(`#phone .phone-tabs [data-screen=${screen}]`);
        await tab.click();
        assert.equal(await tab.getAttribute('aria-pressed'),'true');
        assert.equal(await page.locator('#phone .phone-tabs [aria-pressed=true]').count(),1);
        const iconAboveLabel = await tab.evaluate(button => {
          const icon = button.querySelector('svg').getBoundingClientRect();
          const range = document.createRange();
          const label = [...button.childNodes].find(node => node.textContent.trim() && node.nodeName.toLowerCase() !== 'svg');
          range.selectNodeContents(label);
          const text = range.getBoundingClientRect();
          return icon.bottom <= text.top + 2 && Math.abs((icon.x + icon.width / 2) - (text.x + text.width / 2)) < 5;
        });
        assert(iconAboveLabel,screen + ' icon and label should be stacked');
        assert(await page.locator('#screen-'+screen).isVisible());
        assert.equal(await page.locator('#phone .phone-screen:visible').count(),1);
        if (engine === 'chromium') await accessibility(page,'screen-'+screen,'#phone');
        await capture(page,engine+'-'+screen,'#phone');
      }
      await page.locator('#reset-preview').click();
    });
    await check(engine + ': Glacier follows the system and fixed palettes retain their appearance',async()=>{
      await page.locator('[data-theme=glacier]').click();
      for (const colorScheme of ['dark','light']) {
        await page.emulateMedia({colorScheme});
        await page.waitForFunction(expected=>document.querySelector('#phone').style.colorScheme===expected,colorScheme);
      }
      await page.emulateMedia({colorScheme:'dark'});
      await page.locator('[data-theme=bloom]').click();
      assert.equal(await page.locator('#phone').evaluate(node=>node.style.colorScheme),'light');
      await page.emulateMedia({colorScheme:'light'});
    });
    await check(engine + ': all thirteen approved icons update the preview and site branding',async()=>{
      const buttons=page.locator('[data-icon]');
      assert.equal(await buttons.count(),13);
      for(let i=0;i<await buttons.count();i++){
        const button=buttons.nth(i); const name=await button.getAttribute('aria-label');
        await button.click(); await settled(page);
        assert.equal(await page.locator('#icon-name').innerText(),name);
        assert.equal(await page.locator('#selected-icon-label').innerText(),name);
        const icon = await page.locator('#preview-icon').evaluate(node=>node.src);
        assert.equal(icon,await page.locator('#phone-icon').evaluate(node=>node.src));
        const defaultIcon = await page.evaluate(()=>window.ELSEPIN_CATALOG.defaults.icon);
        const brand = await button.getAttribute('data-icon') === defaultIcon ? new URL('assets/prism.png',base).href : icon;
        assert(await page.locator(siteIcon).evaluateAll((nodes,src)=>nodes.length>0&&nodes.every(node=>node.src===src),brand));
        assert.equal(await page.locator('[data-icon][aria-pressed=true]').count(),1);
      }
      assert(await buttons.locator('img').evaluateAll(images=>images.every(image=>image.complete&&image.naturalWidth>0)));
    });
    await check(engine + ': route example, library filters and reset remain interactive',async()=>{
      await page.locator('#phone [data-screen=map]').click();
      const route = page.locator('#preview-route');
      const before = await route.getAttribute('d');
      await page.locator('#phone [data-place=riverside]').click();
      assert.equal(await page.locator('#tray-title').innerText(),'Riverside');
      assert.notEqual(await route.getAttribute('d'),before);
      assert.equal(await page.locator('#preview-route-card button, #preview-route-card a').count(),0);
      await page.locator('#phone [data-screen=library]').click();
      await page.locator('#phone [data-collection=routes]').click();
      assert.deepEqual(await page.locator('#phone [data-item]:visible').evaluateAll(items=>items.map(item=>item.dataset.item)),['routes']);
      await page.locator('[data-theme=ion]').click();
      await page.locator('#reset-preview').click();
      await settled(page);
      assert.equal(await page.locator('#phone').getAttribute('data-screen'),'map');
      assert.equal(await page.locator('#tray-title').innerText(),'Waterfront');
      assert.equal(await page.locator('#icon-name').innerText(),'Prism Jumpgate');
      assert.equal(await page.locator('#theme-name').innerText(),'Afterhours');
      await capture(page,engine+'-studio','#studio');
    });
    await check(engine + ': the selected icon follows the guide, privacy page, credits and home',async()=>{
      const icon = page.locator('#icons [data-icon]').nth(1);
      const selected = await icon.getAttribute('data-icon');
      const chosen = new URL(`assets/${selected}.png`,base).href;
      await icon.click();
      for (const route of [...documentRoutes,'index.html']) {
        await go(page,route);
        assert(await page.locator(siteIcon).evaluateAll((nodes,src)=>nodes.length>0&&nodes.every(node=>node.src===src),chosen),route);
        assert.equal(await page.locator('link[rel=icon][data-site-icon]').evaluate(node=>node.href),chosen);
      }
      assert.equal(await page.locator('#icons [aria-pressed=true]').getAttribute('data-icon'),selected);
      assert.deepEqual(await page.evaluate(key=>[Object.keys(localStorage),localStorage.getItem(key)],iconPreference),[[iconPreference],selected]);
      await page.locator('#reset-preview').click();
      assert.equal(await page.evaluate(key=>localStorage.getItem(key),iconPreference),null);
      await go(page,'licenses.html');
      assert(await page.locator(siteIcon).evaluateAll((nodes,src)=>nodes.length>0&&nodes.every(node=>node.src!==src),chosen));
      await go(page);
      assert.notEqual(await page.locator('#icons [aria-pressed=true]').getAttribute('data-icon'),selected);
    });
    await check(engine + ': changing icons works with browser storage blocked',async()=>{
      const {context,page} = await newPage(activeBrowser);
      try {
        await page.addInitScript(()=>{
          Object.defineProperty(window,'localStorage',{get(){ throw new DOMException('Storage disabled','SecurityError'); }});
        });
        await go(page);
        const icon = page.locator('#icons [data-icon]').nth(1);
        await icon.click();
        const expected = new URL(`assets/${await icon.getAttribute('data-icon')}.png`,base).href;
        assert(await page.locator(siteIcon).evaluateAll((nodes,src)=>nodes.length>0&&nodes.every(node=>node.src===src),expected));
        await page.locator('#reset-preview').click();
        assert.equal(await page.locator('#icon-name').innerText(),'Prism Jumpgate');
      } finally { await context.close(); }
    });
    await check(engine + ': an unrecognized stored icon resets to the approved default without requesting that URL',async()=>{
      const {context,page} = await newPage(activeBrowser);
      try {
        await go(page,'privacy.html');
        await page.evaluate(key=>localStorage.setItem(key,'https://example.invalid/unknown.png'),iconPreference);
        await page.reload({waitUntil:'networkidle'});
        const url = new URL('assets/prism.png',base).href;
        assert(await page.locator(siteIcon).evaluateAll((nodes,src)=>nodes.length>0&&nodes.every(node=>node.src===src),url));
        await go(page);
        assert.equal(await page.locator('#icon-name').innerText(),'Prism Jumpgate');
      } finally { await context.close(); }
    });
    await check(engine + ': rapid changes remain responsive and keyboard focus is visible',async()=>{
      for(const theme of ['ion','ember','bloom','afterhours','bloom']) await page.locator(`[data-theme=${theme}]`).click();
      await settled(page); assert.equal(await page.locator('#theme-name').innerText(),'Bloom');
      await page.locator('[data-theme=ion]').focus(); await page.keyboard.press('Enter');
      assert.equal(await page.locator('[data-theme=ion]').getAttribute('aria-pressed'),'true');
      assert.notEqual(await page.locator('[data-theme=ion]').evaluate(node=>getComputedStyle(node).outlineStyle),'none');
      await capture(page,engine+'-keyboard-focus','#themes');
      await page.locator('#reset-preview').click();
    });
    await check(engine + ': reduced motion disables transitions',async()=>{
      await page.emulateMedia({reducedMotion:'reduce'});
      await page.locator('#phone [data-place=gardens]').click();
      assert.equal(await page.locator('#tray-title').innerText(),'Garden Gate');
      assert.equal(await page.evaluate(()=>getComputedStyle(document.documentElement).scrollBehavior),'auto');
      await page.locator('[data-theme=ion]').click();
      assert.equal(await page.evaluate(()=>document.getAnimations().length),0);
      await page.locator('#reset-preview').click(); await page.emulateMedia({reducedMotion:'no-preference'});
    });
    await check(engine + ': menu, Escape, same-page links and FAQ work at 320px',async()=>{
      await page.setViewportSize({width:320,height:800}); await page.evaluate(()=>scrollTo({top:0,behavior:'instant'}));
      const menu=page.getByRole('button',{name:'Menu',exact:true});
      await menu.focus(); await page.keyboard.press('Enter'); assert.equal(await menu.getAttribute('aria-expanded'),'true');
      await page.keyboard.press('Tab'); assert.equal(await page.evaluate(()=>document.activeElement.textContent),'Inside the app');
      await page.keyboard.press('Escape'); assert.equal(await menu.getAttribute('aria-expanded'),'false');
      assert(await menu.evaluate(node=>node===document.activeElement));
      await menu.click(); await capture(page,engine+'-mobile-menu','.site-header');
      await page.locator('#navigation a[href="#studio"]').click(); assert.equal(await menu.getAttribute('aria-expanded'),'false');
      assert.equal(new URL(page.url()).hash,'#studio');
      for(const item of await page.locator('.faq details').all()) { await item.locator('summary').click(); assert(await item.getAttribute('open') !== null); await item.locator('summary').click(); }
      await layout(page);
    });
    await check(engine + ': mobile preview closes, restores position and supports large text',async()=>{
      await page.evaluate(()=>scrollTo({top:0,behavior:'instant'}));
      await page.locator('.hero [data-open-preview]').click(); await settled(page); await layout(page);
      await page.locator('[data-place=riverside]').click();
      assert.equal(await page.locator('#tray-title').innerText(),'Riverside');
      await page.locator('[data-theme=afterhours]').click();
      await page.addStyleTag({content:'html {font-size:200% !important;scroll-behavior:auto !important}'});
      await layout(page); await page.locator('button[data-screen=library]').click(); await layout(page);
      const rows = await page.locator('.studio-collections button').evaluateAll(buttons=>buttons.map(button=>button.offsetTop));
      assert(rows.every((row,index)=>!index||row>rows[index-1]),'Library controls should use separate rows at large text sizes');
      assert(await page.locator('#preview-dialog').evaluate(node=>node.getBoundingClientRect().width>=innerWidth-20));
      await page.screenshot({path:path.join(output,engine+'-dialog-large.png')});
      await page.locator('#close-preview').click();
      await page.waitForFunction(()=>!document.body.classList.contains('preview-open'));
      assert.equal(await page.locator('#studio-slot #studio-body').count(),1);
    });
    await context.close();
    await check(engine + ': setup steps and supporting pages share functional navigation',async()=>{
      const {context,page} = await newPage(activeBrowser,{viewport:{width:1440,height:900}});
      try {
        await go(page);
        const positions = await page.locator('#pricing .plan-card').evaluateAll(cards=>
          cards.map(card=>[card.offsetLeft,card.offsetTop])
        );
        assert.equal(positions.length,3);
        assert(positions.every(([x,y],index)=>y===positions[0][1]&&(!index||x>positions[index-1][0])),
          'The three cards should form a row with Elsepin at the right');
        if (engine === 'chromium') await capture(page,'pricing-desktop','#pricing');
        const setup = page.locator('#setup');
        assert.doesNotMatch(await setup.innerText(),/Back up an existing installation/i);
        await setup.getByRole('link',{name:/setup guide/i}).click();
        assert.match(await page.title(),/Setup guide/);
        assert.match(await page.locator('#install').innerText(),/FlareStore/i);
        assert(await page.locator('#check-connection').isVisible());
        await page.locator('footer').getByRole('link',{name:'Website privacy'}).click();
        assert.match(await page.title(),/privacy/i);
        await page.locator('footer').getByRole('link',{name:'Licenses & credits'}).click();
        assert(await page.locator('main a[href$="licenses.txt"]').count());
        await page.locator('header').getByRole('link',{name:'Inside the app'}).click();
        assert.equal(new URL(page.url()).hash,'#experience');
        assert(await page.locator('#experience').isVisible());
      } finally { await context.close(); }
    });
    for(const width of [1440,320]) for(const route of ['index.html', ...documentRoutes]) {
      await check(`${engine}: ${route} ${width}px layout and accessibility`,async()=>{
        const {context,page}=await newPage(activeBrowser,{viewport:{width,height:1000}});
        try {
          await go(page,route); await layout(page);
          if(route==='index.html') { await page.locator('#icons').scrollIntoViewIfNeeded(); await page.waitForFunction(()=>[...document.querySelectorAll('#icons img')].every(image=>image.complete&&image.naturalWidth)); }
          if(engine==='chromium') await accessibility(page,route+'-'+width);
          await page.evaluate(()=>scrollTo({top:0,behavior:'instant'}));
          await capture(page,`${engine}-${route}-${width}`);
          if(route==='index.html' && width===1440) await page.screenshot({path:path.join(output,'hero-desktop.png')});
          if(width===320) {
            await page.addStyleTag({content:'html {font-size:200% !important;scroll-behavior:auto !important}'});
            await layout(page); await capture(page,`${engine}-${route}-200pct`);
            if(route==='index.html'){
              await page.locator('[data-theme=ion]').click(); await page.locator('button[data-screen=library]').click(); await layout(page);
              await page.locator('button[data-screen=settings]').click(); await layout(page);
              await page.locator('#reset-preview').click(); await layout(page);
              await capture(page,engine+'-phone-200pct','#phone');
            }
          }
        } finally { await context.close(); }
      });
    }
    await check(engine + ': usable without JavaScript',async()=>{
      const {context,page}=await newPage(activeBrowser,{viewport:{width:320,height:800},javaScriptEnabled:false});
      try {
        await go(page);
        assert(await page.locator('#navigation').isVisible());
        assert(await page.locator('noscript').isVisible());
        await layout(page);
        await page.locator('.hero-preview').click();
        await page.waitForURL(url=>url.hash==='#studio');
        assert.equal(await page.locator('#theme-name').innerText(),'Afterhours');
        assert.equal(await page.locator('#phone').evaluate(node=>getComputedStyle(node).getPropertyValue('--accent').trim()),'#d1b4ff');
        const photo = page.locator('.library-tile .photo-viewer');
        await photo.locator('summary').click();
        await photo.locator('.photo-close').click();
        assert.equal(await photo.evaluate(element => element.open), false);
        await page.locator('#navigation a[href="guide.html"]').click();
        assert.match(await page.title(),/Setup guide/);
      }
      finally { await context.close(); }
    });
    await check(engine + ': unavailable modal opens the inline studio from Preview the app',async()=>{
      const {context,page} = await newPage(activeBrowser,{viewport:{width:390,height:844},isMobile:true,hasTouch:true});
      try {
        await page.addInitScript(()=>{HTMLDialogElement.prototype.showModal=undefined;});
        await go(page);
        await tapInViewport(page,page.locator('.hero-preview'));
        await page.waitForURL(url=>url.hash==='#studio');
        assert.equal(await page.locator('#studio-slot #studio-body').count(),1);
        assert.equal(await page.locator('#preview-dialog').isVisible(),false);
        assert.equal(await page.locator('.preview-jump').isVisible(),false);
        assert.equal(await page.locator('body.preview-open').count(),0);
        await page.locator('[data-theme=ion]').tap();
        assert.equal(await page.locator('#theme-name').innerText(),'Ion');
      } finally { await context.close(); }
    });
    await check(engine + ': failed preview catalog leaves navigation and recovery usable',async()=>{
      const {context,page}=await newPage(activeBrowser,{viewport:{width:320,height:800}});
      try {
        await page.route('**/catalog.js',route=>route.fulfill({status:200,body:'/* intentionally missing catalog */',contentType:'text/javascript'}));
        await go(page);
        assert.match(await page.locator('#studio-status').innerText(),/could not load|unavailable/i);
        assert(await page.locator('#phone [data-place=waterfront]').isDisabled());
        await page.getByRole('button',{name:'Menu',exact:true}).click();
        assert(await page.locator('#navigation').isVisible());
      } finally { await context.close(); }
    });
    if(engine==='chromium') {
      await check('Chromium: forced colors preserves selected controls',async()=>{
        const {context,page}=await newPage(activeBrowser,{viewport:{width:320,height:800},forcedColors:'active'});
        try { await go(page); await page.locator('[data-theme=ion]').click(); assert.equal(await page.locator('[data-theme=ion]').evaluate(node=>getComputedStyle(node).outlineStyle),'solid'); await layout(page); await capture(page,'forced-colors','#themes'); }
        finally { await context.close(); }
      });
      await check('Chromium: loading and privacy observations',async()=>{
        const {context,page}=await newPage(activeBrowser,{viewport:{width:1440,height:1000}});
        try {
          await page.addInitScript(()=>{window.siteCLS=0;new PerformanceObserver(list=>list.getEntries().forEach(entry=>{if(!entry.hadRecentInput)window.siteCLS+=entry.value;})).observe({type:'layout-shift',buffered:true});});
          await go(page);
          report.metrics=await page.evaluate(()=>({domContentLoadedMs:performance.getEntriesByType('navigation')[0].domContentLoadedEventEnd,layoutShift:window.siteCLS,loadedResourceBytes:performance.getEntriesByType('resource').reduce((sum,entry)=>sum+entry.decodedBodySize,0),localStorage:localStorage.length,sessionStorage:sessionStorage.length}));
          assert.equal(report.metrics.localStorage,0); assert.equal(report.metrics.sessionStorage,0); assert.equal((await context.cookies()).length,0);
          assert(report.metrics.layoutShift<.1,JSON.stringify(report.metrics));
        } finally { await context.close(); }
      });
    }
    await activeBrowser.close(); activeBrowser=undefined;
  }
  await check('No external preview requests or browser errors',async()=>{
    assert.equal(report.errors.length,0,JSON.stringify(report.errors));
    const origin=new URL(base).origin;
    assert(report.requests.every(url=>new URL(url).origin===origin),JSON.stringify(report.requests.filter(url=>new URL(url).origin!==origin)));
  });
})().catch(error=>{report.errors.push({fatal:error.stack});console.error(error);}).finally(async()=>{
  await activeBrowser?.close();
  report.requests=[...new Set(report.requests)];
  fs.writeFileSync(path.join(output,'browser-report.json'),JSON.stringify(report,null,2));
  const failed=report.checks.filter(item=>!item.pass);
  console.log(JSON.stringify({passed:report.checks.length-failed.length,failed:failed.length,browserErrors:report.errors.length,accessibilityScans:report.accessibility.length,metrics:report.metrics,output}));
  if(failed.length || report.errors.length) process.exitCode=1;
});
