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
  assert.equal(response.status(),200); await settled(page);
}
async function capture(page, name, selector) {
  if (selector) await page.locator(selector).screenshot({path:path.join(output,name+'.png')});
  else await page.screenshot({path:path.join(output,name+'.png'),fullPage:true});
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
      assert.equal(await page.locator('[data-theme][aria-pressed=true]').getAttribute('data-theme'),'bloom');
      assert.equal(await page.locator('[data-icon][aria-pressed=true]').count(),1);
      assert(await page.locator('#mode').isDisabled());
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
        await page.locator('#demo-teleport').click();
        assert.equal(await page.locator('#phone').getAttribute('data-demo-active'),'true');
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
        for (const width of [390, 1440]) {
          await page.setViewportSize({width, height: 844});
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
    await check(engine + ': screenshots, pricing and setup work with WebGL unavailable',async()=>{
      const {context: fallback, page: plain}=await newPage(activeBrowser,{viewport:{width:390,height:844}});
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
        const comparison = plain.locator('#pricing table');
        const headings = await comparison.getByRole('columnheader').allTextContents();
        assert(headings.some(name => /Vanish/.test(name)));
        assert.equal(headings[2].trim(), 'Elsepin');
        assert(headings.some(name => /GeoPort/.test(name)));
        assert(await comparison.locator('tbody tr').count() >= 7);
        const sources = await plain.locator('#pricing a').evaluateAll(links => links.map(link => new URL(link.href).hostname));
        for (const domain of ['getvanish.app','geoport.me']) assert(sources.includes(domain));
        const release = new URL(await plain.locator('.hero .button').getAttribute('href'));
        assert.equal(release.hostname, 'github.com');
        assert.match(release.pathname, /^\/N3moStudio\/Elsepin-Releases\/releases\/tag\/v[\d.]+$/);
        await plain.locator('.nav-toggle').click();
        await plain.locator('.site-header a[href="guide.html"]').click();
        assert.match(await plain.title(),/Get started/);
      } finally { await fallback.close(); }
    });
    await check(engine + ': every theme, surface, and visible state',async()=>{
      for (const id of await page.locator('[data-theme]').evaluateAll(nodes=>nodes.map(node=>node.dataset.theme))) {
        await page.locator(`[data-theme=${id}]`).click();
        for (const surface of ['solid','glass']) {
          await page.locator('#surface').selectOption(surface); await settled(page);
          assert.equal(await page.locator('#phone').evaluate(node=>node.classList.contains('glass')),surface === 'glass');
          const palette = await page.evaluate(id=>{
            const theme=window.ELSEPIN_CATALOG.themes.find(item=>item.id===id);
            return {actual:document.querySelector('#phone').style.getPropertyValue('--accent'),expected:theme[theme.mode==='dark'?'dark':'light'].accent};
          },id);
          assert.equal(palette.actual,palette.expected);
          if (engine === 'chromium') await accessibility(page,`${id}-${surface}`,'#phone');
        }
      }
    });
    await check(engine + ': Solid and Liquid visibly change each screen and the tabs match the iPhone layout',async()=>{
      await page.locator('#reset-preview').click();
      await settled(page);
      const phone = page.locator('#phone');
      for (const screen of ['map','library','settings']) {
        const tab = phone.locator('button[data-screen=' + screen + ']');
        await tab.click();
        assert.equal(await tab.getAttribute('aria-pressed'),'true');
        const iconAboveLabel = await tab.evaluate(button => {
          const icon = button.querySelector('svg').getBoundingClientRect();
          const range = document.createRange();
          const label = [...button.childNodes].find(node => node.textContent.trim() && node.nodeName.toLowerCase() !== 'svg');
          range.selectNodeContents(label);
          const text = range.getBoundingClientRect();
          return icon.bottom <= text.top + 2 && Math.abs((icon.x + icon.width / 2) - (text.x + text.width / 2)) < 5;
        });
        assert(iconAboveLabel, screen + ' icon and label should be stacked');
        const pictures = [];
        const tabMaterials = [];
        for (const surface of ['solid','glass']) {
          await page.selectOption('#surface',surface);
          await settled(page);
          const material = await phone.locator('.phone-tabs').evaluate(bar => {
            const style = getComputedStyle(bar);
            return [style.background, style.boxShadow];
          });
          tabMaterials.push(material);
          pictures.push((await phone.screenshot({animations:'disabled'})).toString('base64'));
        }
        assert.notDeepEqual(tabMaterials[0],tabMaterials[1],screen + ' tab capsule must change its visible material');
        const fractionChanged = await page.evaluate(async images => {
          const pixels = await Promise.all(images.map(async encoded => {
            const image = new Image();
            image.src = 'data:image/png;base64,' + encoded;
            await image.decode();
            const canvas = document.createElement('canvas');
            canvas.width = image.width;
            canvas.height = image.height;
            const context = canvas.getContext('2d');
            context.drawImage(image,0,0);
            return context.getImageData(0,0,canvas.width,canvas.height).data;
          }));
          const [before,after] = pixels;
          let changed = 0;
          for (let i = 0; i < before.length; i += 4) {
            const red = Math.abs(before[i] - after[i]);
            const green = Math.abs(before[i+1] - after[i+1]);
            const blue = Math.abs(before[i+2] - after[i+2]);
            if (Math.max(red, green, blue) > 16) changed++;
          }
          return changed / (before.length / 4);
        },pictures);
        assert(fractionChanged >= 0.015, screen + ': only ' + (fractionChanged * 100).toFixed(2) + '% of preview pixels visibly changed');
      }
      await page.locator('#reset-preview').click();
    });
    await check(engine + ': Glacier follows device setting and changes live',async()=>{
      await page.locator('[data-theme=glacier]').click(); assert(await page.locator('#mode').isEnabled());
      for(const mode of ['dark','light']) {
        await page.locator('#mode').selectOption(mode); await settled(page);
        assert.equal(await page.locator('#phone').evaluate(node=>node.style.colorScheme),mode);
      }
      await page.locator('#mode').selectOption('system');
      await page.emulateMedia({colorScheme:'dark'}); await page.waitForFunction(()=>document.querySelector('#phone').style.colorScheme==='dark');
      await page.locator('[data-theme=bloom]').click(); assert(await page.locator('#mode').isDisabled());
      assert.equal(await page.locator('#phone').evaluate(node=>node.style.colorScheme),'light');
      await page.emulateMedia({colorScheme:'light'});
    });
    await check(engine + ': all thirteen approved icons update both preview locations',async()=>{
      const buttons=page.locator('[data-icon]');
      for(let i=0;i<await buttons.count();i++){
        const button=buttons.nth(i); const name=await button.getAttribute('aria-label');
        await button.click(); await settled(page);
        assert.equal(await page.locator('#icon-name').innerText(),name);
        assert.equal(await page.locator('#selected-icon-label').innerText(),name);
        assert.equal(await page.locator('#preview-icon').getAttribute('src'),await page.locator('#phone-icon').getAttribute('src'));
        assert.equal(await page.locator('[data-icon][aria-pressed=true]').count(),1);
      }
      assert(await buttons.locator('img').evaluateAll(images=>images.every(image=>image.complete&&image.naturalWidth>0)));
    });
    await check(engine + ': screens, simulated action, and complete reset',async()=>{
      for(const screen of ['library','settings','map']){
        await page.locator(`button[data-screen=${screen}]`).click(); await settled(page);
        assert(await page.locator('#screen-'+screen).isVisible());
        assert.equal(await page.locator('.phone-screen:visible').count(),1);
        if(engine==='chromium') await accessibility(page,'screen-'+screen,'#phone');
        await capture(page,engine+'-'+screen,'#phone');
      }
      await page.locator('#demo-teleport').click();
      assert.match(await page.locator('#demo-status').innerText(),/no real location changed/);
      await page.locator('#demo-teleport').click(); assert.equal(await page.locator('#phone').getAttribute('data-demo-active'),'false');
      await page.locator('#demo-teleport').click(); await page.locator('button[data-screen=settings]').click();
      await page.locator('#reset-preview').click(); await settled(page);
      assert.equal(await page.locator('#phone').getAttribute('data-screen'),'map');
      assert.equal(await page.locator('#phone').getAttribute('data-demo-active'),'false');
      assert.equal(await page.locator('#surface').inputValue(),'solid');
      assert.equal(await page.locator('#mode').inputValue(),'system');
      assert.equal(await page.locator('#icon-name').innerText(),'Prism Jumpgate');
      assert.equal(await page.locator('#theme-name').innerText(),'Bloom');
      await capture(page,engine+'-studio','#studio');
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
    await check(engine + ': reduced motion cancels movement',async()=>{
      await page.emulateMedia({reducedMotion:'reduce'});
      await page.locator('#demo-teleport').click();
      assert.equal(await page.locator('.demo-dot').evaluate(node=>getComputedStyle(node).transitionDuration),'0s');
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
      assert(await page.locator('#preview-dialog').evaluate(node=>node.getBoundingClientRect().width>=innerWidth-20));
      await page.locator('#preview-dialog').evaluate(node=>{node.scrollTop=0;});
      await page.screenshot({path:path.join(output,engine+'-dialog-large.png')});
      await page.locator('#close-preview').click();
      await page.waitForFunction(()=>!document.body.classList.contains('preview-open'));
      assert.equal(await page.locator('#studio-slot #studio-body').count(),1);
    });
    await context.close();
    for(const width of [1440,320]) for(const route of ['index.html','guide.html','privacy.html','404.html']) {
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
        const photo = page.locator('.library-tile .photo-viewer');
        await photo.locator('summary').click();
        await photo.locator('.photo-close').click();
        assert.equal(await photo.evaluate(element => element.open), false);
        await page.locator('#navigation a[href="guide.html"]').click();
        assert.match(await page.title(),/Get started/);
      }
      finally { await context.close(); }
    });
    await check(engine + ': failed preview catalog leaves navigation and recovery usable',async()=>{
      const {context,page}=await newPage(activeBrowser,{viewport:{width:320,height:800}});
      try {
        await page.route('**/catalog.js',route=>route.fulfill({status:200,body:'/* intentionally missing catalog */',contentType:'text/javascript'}));
        await go(page); assert.match(await page.locator('#mode-help').innerText(),/could not load/);
        assert(await page.locator('#demo-teleport').isDisabled()); await page.getByRole('button',{name:'Menu',exact:true}).click(); assert(await page.locator('#navigation').isVisible());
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
