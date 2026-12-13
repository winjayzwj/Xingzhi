const {chromium,webkit}=require('playwright');
const assert=require('node:assert/strict');
const path=require('node:path');

async function check(browser,engine,width,dark) {
  const mobile=width<720;
  const page=await browser.newPage({isMobile:mobile,hasTouch:mobile,viewport:{width,height:width===320?568:844},
    locale:'zh-CN',colorScheme:dark?'dark':'light',timezoneId:'America/New_York',reducedMotion:'reduce'});
  page.setDefaultTimeout(4000);
  const errors=[];
  page.on('pageerror',e=>errors.push(e.message));
  const button=name=>page.getByRole('button',{name,exact:true});
  const tap=locator=>mobile?locator.tap():locator.click();
  const click=name=>tap(button(name));
  const tab=name=>tap(page.getByRole('tab',{name,exact:true}));
  const radio=name=>tap(page.getByRole('radio',{name,exact:true}));
  const stored=()=>page.evaluate(()=>JSON.parse(localStorage.getItem('xingzhi.web.v1')));
  const shot=async label=>{
    if(process.env.XZ_DIR && engine==='webkit' && ((width===390)||(!dark&&width===1280))) {
      await page.locator(".toast").waitFor({state:"hidden"});
      await page.waitForTimeout(400);
      await page.screenshot({path:path.join(process.env.XZ_DIR,label+'-'+width+(dark?'-dark':'')+'.png')});
    }
  };
  async function fits(name) {
    await page.waitForTimeout(130);
    const result=await page.evaluate(()=>{
      const modal=document.querySelector('dialog[open]');
      return [document.documentElement.scrollWidth-innerWidth,modal?modal.scrollWidth-modal.clientWidth:0];
    });
    assert.ok(result.every(n=>n<=1),name+' overflow '+result);
  }
  try {
    await page.addInitScript(()=>{
      const RealDate=Date;
      let base=RealDate.now();
      let offset=RealDate.parse('2028-03-01T11:00:00-05:00');
      window.advance=ms=>{offset+=ms;document.dispatchEvent(new Event('visibilitychange'));};
      window.Date=class extends RealDate{
        constructor(...args){super(...(args.length?args:[window.Date.now()]));}
        static now(){return RealDate.now()-base+offset;}
      };
    });
    await page.goto(process.env.XZ_URL||'http://127.0.0.1:4173/');
    await button('先做 5 分钟').waitFor();
    await fits('今日');
    if (width===390 && !dark) {
      await page.emulateMedia({reducedMotion:'no-preference'});
      const bar=page.getByRole('tablist',{name:'主导航'});
      for (const [w,h,inset,gap] of [[844,390,21,16],[414,852,34,20],[320,568,0,3],[390,844,0,3]]) {
        await page.setViewportSize({width:w,height:h});
        await page.evaluate(n=>document.documentElement.style.setProperty('--bottom-inset',n+'px'),inset);
        await tab('专注');
        await page.waitForTimeout(450);
        const r=await bar.boundingBox(), item=await bar.getByRole('tab',{name:'专注'}).boundingBox();
        const tint=await bar.locator('.lg-tab-tint').boundingBox();
        const plus=await button('新建习惯').boundingBox();
        for(const box of [r,plus]) assert.ok(Math.abs(h-box.y-box.height-gap)<1);
        assert.ok(item.width>=44 && item.height>=44 && Math.abs(item.x-tint.x)<2);
        await tab('今日');
      }
      await page.evaluate(()=>document.documentElement.style.removeProperty('--bottom-inset'));
      for(const name of ['统计','我的','专注','今日']) {
        await tab(name);
        await page.getByRole('main',{name,exact:true}).waitFor();
      }
      await page.emulateMedia({reducedMotion:'reduce'});
      await bar.getByRole('tab',{name:'今日'}).focus();
      await page.keyboard.press('ArrowRight');
      await page.getByRole('main',{name:'专注'}).waitFor();
      assert.equal(await page.locator('main').evaluate(e=>e.getAnimations().length),0);
      await page.keyboard.press('Home');
      await page.getByRole('main',{name:'今日'}).waitFor();
    }
    const navigation=page.getByRole('navigation');
    const add=navigation.getByRole('button',{name:'新建习惯'});
    assert.equal(await add.count(),1);
    assert.equal(await add.innerText(),'');
    const box=await add.boundingBox(), bar=await navigation.getByRole('tablist').boundingBox();
    assert.ok(bar.x+bar.width<=box.x-7 && bar.x+bar.width/2<width/2);
    assert.ok(box.width>=44 && box.height>=44 && box.x+box.width<=width-8);
    if (mobile) assert.ok(bar.y+bar.height>=page.viewportSize().height-6);
    for(const item of await navigation.getByRole('tab').all()){
      const rect=await item.boundingBox();
      assert.ok(rect.width>=44 && rect.height>=44);
    }
    const baseline=await stored();
    assert.equal(await page.locator('.rhythm-day').count(),7);
    const heights=await page.locator('.rhythm-day>span').evaluateAll(labels=>labels.map(l=>l.offsetHeight));
    assert.equal(new Set(heights).size,1);
    await radio('已完成');
    assert.equal(await page.locator('.habit-group').first().locator('.habit-card').count(),1);
    await radio('待完成');
    assert.equal(await page.locator('.habit-group').first().locator('.habit-card').count(),3);
    await tap(page.locator('.habit-group').first().getByRole('radio',{name:'全部'}));
    assert.deepEqual((await stored()).events,baseline.events);
    await click('倒数日');
    await page.getByLabel('倒数日名称').fill('考试');
    await page.getByLabel('重要日期').fill('2028-03-31');
    await fits('倒数日');
    await click('保存');
    await page.getByText('还有 30 天',{exact:true}).first().waitFor();
    await shot('today');
    await click('先做 5 分钟');
    await click('暂停');
    await click('+5 分钟');
    await page.waitForFunction(()=>JSON.parse(localStorage.getItem('xingzhi.web.v1')).planner.timer.duration===600);
    const current=await stored();
    assert.equal(current.planner.timer.duration,600);
    await page.reload();
    await click('继续');
    await click('结束');
    await click('结束计时');
    await button('开始专注').waitFor();
    assert.equal((await stored()).planner.sessions.length,0);
    await fits('专注');
    await shot('focus');
    await radio('番茄钟');
    await page.getByText('25:00').waitFor();
    await radio('自定义');
    await page.getByLabel('专注分钟').fill('5');
    await page.getByLabel('关联习惯',{exact:true}).selectOption({label:'阅读 20 分钟'});
    const goal=page.getByLabel('累计分钟数');
    assert.equal(await goal.inputValue(),'20');
    await goal.fill('');
    assert.ok(await button('开始专注').isDisabled());
    await goal.fill('5');
    await fits('累计');
    await click('开始专注');
    await button('暂停').waitFor();
    await page.evaluate(()=>window.advance(301000));
    await button('开始专注').waitFor();
    const result=await stored();
    assert.equal(result.planner.sessions.length,1);
    assert.equal(result.planner.sessions[0].recorded,true);
    assert.equal(result.events.length,current.events.length+1);
    await tab('今日');
    await click('查看记录 阅读 20 分钟');
    await click('撤销最近一次');
    await page.getByText('0 条记录',{exact:true}).waitFor();
    await page.getByLabel('记录备注').fill('阅读序言');
    await click('记录一次');
    await page.getByText('阅读序言',{exact:true}).waitFor();
    await fits('详情');
    await page.reload();
    for(let i=0;i<4 && !(await page.getByText(/超出 1 次/).count());i++) {
      const n=(await stored()).events.length;
      await click('记录消耗 外卖');
      await page.waitForFunction(n=>JSON.parse(localStorage.getItem('xingzhi.web.v1')).events.length>n,n);
    }
    await page.getByText(/超出 1 次/).first().waitFor();
    await tap(add);
    const template=page.getByLabel('习惯模板');
    const color=page.getByLabel('标识色');
    assert.equal(await color.locator('option').count(),8);
    for(let i=0;i<8;i++) {
      await color.selectOption({index:i});
      const token=await color.inputValue();
      await template.selectOption({index:i+1});
      assert.equal(await color.inputValue(),token);
      assert.ok((await page.getByLabel('习惯名称').inputValue()).length);
    }
    await template.selectOption({index:1});
    await page.getByLabel('习惯名称').fill('云山'.repeat(20));
    await page.getByLabel('新提醒时间').fill('08:45');
    await click('添加时间');
    await fits('编辑');
    await click('创建习惯');
    await button('云山'.repeat(20)).waitFor();
    await fits('长名称');
    await tab('统计');
    await page.locator('.focus-stats').waitFor();
    for(const n of ['30','90','365']) {
      if(await page.locator('.xz-range-select select').isVisible()) await page.locator('.xz-range-select select').selectOption(n);
      else await radio(n+' 天');
    }
    await radio('日历');
    await fits('全年统计');
    await tab('我的');
    await fits('我的');
    await click('打开管理');
    await click('下移 阅读 20 分钟');
    await page.waitForFunction(()=>JSON.parse(localStorage.getItem('xingzhi.web.v1')).habits[0].name!=='阅读 20 分钟');
    await page.getByLabel('搜索习惯').fill('阅读');
    await click('归档');
    await radio('已归档');
    await click('恢复');
    await page.waitForFunction(()=>JSON.parse(localStorage.getItem('xingzhi.web.v1')).habits.every(h=>!h.archivedAt));
    await page.keyboard.press('Escape');
    await button('打开管理').waitFor();
    await tab('统计');
    assert.equal(await page.locator('.xz-range-select select').inputValue(),'365');
    await tab('今日');
    if(width===390 && !dark) {
      await tab('专注');
      await page.getByLabel('关联习惯',{exact:true}).selectOption({label:'喝水 8 杯'});
      await tap(page.getByLabel('累计时长打卡'));
      await goal.fill('20');
      await click('开始专注');
      await click('结束');
      await button('结束计时').waitFor();
      await page.evaluate(()=>window.advance(301000));
      await button('开始专注').waitFor();
      await tab('今日');
      await tab('专注');
      assert.equal(await goal.inputValue(),'20');
      await click('开始专注');
      await button('暂停').waitFor();
      assert.equal(await button('结束计时').count(),0);
      assert.equal((await stored()).planner.timer.goalMinutes,20);
      await page.evaluate(()=>window.advance(301000));
      await button('开始专注').waitFor();
      assert.equal((await stored()).planner.sessions.at(-1).recorded,false);
    }
    if(width===320) {
      await page.evaluate(()=>document.documentElement.style.fontSize='130%');
      await fits('大字');
      await tab('专注');
      await fits('大字专注');
    }
    assert.deepEqual(errors,[]);
    console.log('PASS',engine,width,dark?'dark':'light');
  }catch(e) {
    console.error(engine,width,dark,(await page.locator('body').innerText()).slice(0,350),errors);
    if(process.env.XZ_DIR) await page.screenshot({path:path.join(process.env.XZ_DIR,'failure-'+engine+'.png')});
    throw e;
  }finally{ await page.close(); }
}
(async()=>{
  for(const name of process.argv.length>2?process.argv.slice(2):['chrome','webkit']) {
    const browser=await (name==='webkit'?webkit.launch({executablePath:process.env.WEBKIT_BIN}):chromium.launch({channel:'chrome'}));
    try {
      for(const w of [390,320,1280]) for(const dark of [false,true]) await check(browser,name,w,dark);
    }finally{await browser.close();}
  }
})().catch(e=>{console.error(e);process.exitCode=1;});
