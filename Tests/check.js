async function smoke(){
try{
 await ready
 if(draft.disabled)throw Error('startup failure')
 const assert=(x,s)=>{if(!x)throw Error(s)}
 const tick=()=>new Promise(r=>setTimeout(r,220))
 state.quiet='session'
 if(window.notebookQA)return await notebookTest(assert,tick)
 if(window.editorQA)return await editorTest(assert)
 if(window.literaryQA)return await literaryTest(assert)
 const sampleWord='I heard the sound of dry leaves behind me.'
 let aScene=current,bScene=scene('Second',sampleWord)
 chapterNow.scenes.push(bScene)
 draft.value=sampleWord;update()
 const selectWord=()=>draft.setSelectionRange(8,31)
 selectWord()
 const local=inference
 let resolveLate
 inference=()=>new Promise(r=>resolveLate=r)
 const delayed=wordFinder()
 go(bScene.id)
 resolveLate('{"choices":[{"word":"rustling","gain":"soft","loss":"dryness"}]}')
 await delayed;await command('useWord','0')
 assert(current.text===sampleWord&&!wordOptions.length,'late B')
 go(aScene.id);selectWord()
 const shifted=wordFinder()
 draft.value='Now '+sampleWord;update()
 resolveLate('{"choices":[{"word":"rustling","gain":"soft","loss":"dryness"}]}')
 await shifted;await command('useWord','0')
 assert(current.text==='Now '+sampleWord,'shifted A')
 draft.value=sampleWord;update();selectWord()
 inference=local
 await wordFinder()
 assert(wordOptions.length>=2,'word alternatives '+$('toast').textContent)
 assert(wordOptions.every(p=>p.loss&&p.reason)&&wordStyles.every(v=>sheet.textContent.includes(v)),'word directions and trade-offs')
 const choice=wordOptions[0].replacement
 inference=async()=>{throw Error('unexpected repeat inference')}
 await command('close');selectWord();await command('wordFinder')
 assert(sheet.open&&wordOptions[0]?.replacement===choice,'word cache')
 inference=local
 await command('useWord','0')
 assert(current.text==='I heard '+choice+' behind me.','word apply '+current.text)
 document.execCommand('undo');assert(current.text===sampleWord,'word undo')
 // Test the six regressions independently of model wording.
 assert(!bookNow.past.length,'undo left a word choice in Memory')
 await flush()
 assert(!JSON.parse(await send('load')).books[0].past.length,'undo persisted a vote')
 document.execCommand('redo')
 assert(bookNow.past.length===1&&current.text.includes(choice),'redo vote')
 document.execCommand('undo')
 assert(!bookNow.past.length&&current.text===sampleWord,'second undo')
 assert(wordStyles.every(v=>['One precise word','More literary','More restrained','More sensory','Keep my voice'].includes(v)),'style labels')
 const originalText='I saw a train. It left before midnight. I waited for another.'
 const newText='I saw a bus. It left before midnight. I waited for a friend.'
 draft.value=originalText;update();snapshot()
 draft.value=newText;update();compare(0)
 assert(comparison.parts.length===2&&comparison.parts[0].text==='bus','word diff')
 await command('previewPiece','0');await command('restorePiece','0')
 assert(current.text===newText.replace('bus','train'),'only one word restored')
 document.execCommand('undo');assert(current.text===newText,'undo word restore')
 for(const [old,now] of [['A bright light.','A light.'],['A light.','A red light.'],['🚉\nThe colour.','🚉\nThe color!']]){
  let result=now
  for(const part of changes(old,now).reverse())result=result.slice(0,part.start)+part.old+result.slice(part.start+part.text.length)
  assert(result===old,'word alignment')
 }
 draft.value='İstanbul. '+('midnight [a]. '.repeat(120));update()
 await command('find');$('search').value='midnight';$('search').oninput()
 assert($('hitCount').textContent.includes('120')&&$('nextHits'),'search total')
 $('nextHits').click();assert($('found').children.length===20,'next results')
 $('found').lastElementChild.click()
 assert(draft.selectionStart===draft.value.lastIndexOf('midnight')&&draft.value.slice(draft.selectionStart,draft.selectionEnd)==='midnight','Unicode match')
 await command('find');$('search').value='[a].';$('search').oninput()
 assert($('hitCount').textContent.includes('120'),'literal search')
 await command('close')
 // A rapid pair of decisions must never absorb surrounding typing.
 draft.value='We walks and we talks.';update();draft.focus()
 draft.setSelectionRange(draft.value.length,draft.value.length)
 document.execCommand('insertText',false,' Rain.')
 const typedBefore=current.text
 panel('review')
 proposals=['walks','talks'].map(s=>({id:current.id,source:current.text,start:current.text.indexOf(s),original:s,replacement:s.slice(0,-1),reason:'agreement'}))
 decide('accept',0);decide('accept',0)
 draft.setSelectionRange(draft.value.length,draft.value.length)
 document.execCommand('insertText',false,' More.')
 document.execCommand('undo')
 assert(current.text==='We walk and we talk. Rain.'&&bookNow.past.length===2,'following typing merged')
 document.execCommand('undo')
 assert(current.text==='We walk and we talks. Rain.'&&bookNow.past.length===1,'grouped decisions')
 document.execCommand('undo')
 assert(current.text===typedBefore&&!bookNow.past.length,'previous typing merged')
 closePanel();state=fresh();switchTo();state.quiet='session'
 // Repeated text must not shift a resolved TK to the newly inserted one.
 for(const mode of ['block','keys','identical','unicode','adjacent']){
  newScene(chapterNow,mode,'TK red. TK blue.')
  await command('resolveTK',current.id+':0');await command('close')
  let start=0,prefix=mode==='identical'?'TK red. ':mode==='unicode'?'🌧️ 你好 ':'TK new. '
  if(mode==='adjacent'){
   await command('resolveTK',current.id+':8');await command('close');start=8
  }
  draft.focus();draft.setSelectionRange(start,start)
  for(const t of mode==='keys'?[...prefix]:[prefix])document.execCommand('insertText',false,t)
  const offsets=mode==='adjacent'?[0,8+prefix.length]:[prefix.length]
  assert(String(current.resolved)===String(offsets),'TK insertion '+mode)
  await command('loose')
  const ids=Array.from(sheet.querySelectorAll('[data-c="resolveTK"]'),el=>el.dataset.id)
  assert(offsets.every(i=>!ids.includes(current.id+':'+i)),'TK status '+mode)
  if(mode!=='unicode')assert(ids.includes(current.id+':'+start),'TK new marker '+mode)
  await command('close')
  if(mode!=='keys'){
   document.execCommand('undo');assert(current.text==='TK red. TK blue.'&&current.resolved[0]===0,'TK undo '+mode)
   document.execCommand('redo');assert(String(current.resolved)===String(offsets),'TK redo '+mode)
  }
 }
 await flush()
 const persisted=JSON.parse(await send('load'))
 assert(String(persisted.books.at(-1).chapters[0].scenes.at(-1).resolved)==='0,16','TK saved offsets')
 state=fresh();switchTo();state.quiet='session'
 const marker='TK on the platform.\nShe went to TK.'
 draft.value=marker;update()
 for(const n of [0,marker.lastIndexOf('TK')])await command('resolveTK',current.id+':'+n)
 await command('close');draft.setSelectionRange(20,20)
 const firstScene=current
 await command('split');$('nameForm').requestSubmit()
 assert(firstScene.resolved[0]===0&&current.resolved[0]===current.text.indexOf('TK'),'split resolved offsets')
 await command('loose');assert(!sheet.querySelector('[data-c=resolveTK]'),'split reopened TK')
 await command('close');left.hidden=true
 state=fresh();switchTo();state.quiet='session'
 const long='Words along the river. '.repeat(3300)
 draft.value=long;update()
 assert(sessionParts().map(p=>p.text).join('')===long,'session missing text')
 state=fresh();switchTo();state.quiet='session'
 const line='Unchanged before.\nWe wait here.\nUnchanged below.'
 current.text=draft.value=line
 draft.value=line.replace('wait','waited');update()
 const first= current
 newScene(chapterNow,'South')
 draft.value='They leave.';update()
 assert(sessionParts().length===2&&sessionParts()[0].text.trim()==='We waited here.','edited paragraphs')
 let calls=0
 inference=async()=>{calls++;return '{"notes":[]}'}
 await command('reviewSession');await command('runSession')
 assert(calls===2&&sessionParts().length===0&&pending.includes('2/2'),'session review')
 draft.value+=' More.';update()
 inference=async()=>{throw Error('test failure')}
 await command('reviewSession');await command('runSession')
 assert(sessionParts().length===1,'failed review lost edits')
 inference=local
 proposals=[{id:first.id,source:first.text,start:line.indexOf('We'),original:'We waited',replacement:'We lingered',reason:'test'}]
 await command('accept','0');assert(current===first&&current.text.includes('lingered'),'cross scene apply')
 document.execCommand('undo')
 assert(current.text.includes('waited')&&!bookNow.past.length,'cross scene undo')
 closePanel();state=fresh();switchTo();state.quiet='session'
 draft.value='One.\nTwo.\nThree.';update();snapshot()
 draft.value='ONE.\nTwo.\nTHREE.';update()
 compare(0);assert(comparison.parts.length===2,'diff')
 await command('previewPiece','1');await command('restorePiece','1')
 assert(current.text==='ONE.\nTwo.\nThree.','restore')
 document.execCommand('undo');assert(current.text==='ONE.\nTwo.\nTHREE.','restore undo')
 draft.value='TK TKfoo ATK TK1 _TK éTK tk (TK)';update();looseEnds()
 assert(sheet.querySelectorAll('[data-c=resolveTK]').length===2,'TK count')
 await command('resolveTK',current.id+':0');await command('close')
 draft.value='abc '+draft.value;update();assert(current.resolved[0]===4&&current.text.includes('TK'),'TK moved')
 draft.value='A short line.\n'.repeat(100);update();draft.setSelectionRange(125,125);draft.scrollTop=255;capturePosition()
 const y0=draft.scrollTop;await flush();state=JSON.parse(await send('load'));switchTo()
 assert(y0>0&&draft.scrollTop===y0&&draft.selectionStart===125,'resume')
 readToggle();assert(ink.querySelector('b'),'speech highlight');readToggle();assert(reading.paused,'pause');readToggle();stopReading()
 assert(!reading&&!ink.querySelector('b'),'speech stop')
 draft.value='One. Two.';update();draft.setSelectionRange(0,0)
 readToggle();$('speed').value='1.3';$('speed').onchange()
 for(let step=0;step<28&&reading;step++)await tick()
 assert(!reading,'speech completion')
 assert(!liveAllowed(),'quiet session')
 state.quiet='paragraph';draft.value='Something';update();assert(!liveAllowed(),'quiet typing')
 draft.value+='\n';update();assert(liveAllowed(),'paragraph')
 state.quiet='';resetLive()
 inference=()=>new Promise(r=>resolveLate=r)
 const delayedReview=runLive();toggleZen()
 resolveLate('{"notes":[{"kind":"word","original":"Something","replacement":"Nothing","reason":"sample"}]}')
 await delayedReview;assert(!marks.length&&!ink.children.length,'late zen')
 toggleZen();inference=local
 const decision={original:'A',replacement:'B'}
 logChoice('Rejected',decision,'B');assert(!learned(decision),'one rejection')
 logChoice('Rejected',decision,'B');assert(learned(decision),'two rejections')
 stylebook();await command('toggleRule','0');assert(!learned(decision),'disable')
 await command('editRule','0');$('reach').value='all';$('policy').value='prefer';await command('saveRule','0')
 assert(state.rules[0].mode==='prefer'&&!learned(decision),'global override')
 await command('deleteRule','0');await command('close')
 state=fresh();switchTo()
 draft.value='He walk to the river yesterday. The boat had already gone.';update()
 await tick();await send('preview','main')
 await command('outline');await command('review')
 const stopped=generate(true);await tick();await command('unload')
 const retry=generate(true)
 await Promise.all([stopped,retry])
 assert(!busy&&pending.startsWith('1/1'),'immediate retry after stop '+pending)
 await tick();await send('preview','edit')
 if(!proposals.some(p=>p.replacement))throw Error('no edits '+pending+JSON.stringify(proposals))
 let p=proposals.findIndex(p=>p.replacement)
 const reviewBefore=current.text
 decide('accept',p)
 const reviewAfter=current.text
 assert(reviewBefore!==reviewAfter&&document.execCommand('undo')&&current.text===reviewBefore&&!bookNow.past.length,'manual review undo')
 assert(document.execCommand('redo')&&current.text===reviewAfter&&bookNow.past.length===1,'manual review redo')
 if(!current.versions.length)throw Error('no snapshot')
 panel('ask')
 assert(scope==='Scene' && !$('status').textContent,'selection or review status carried over')
 question='Was the boat still there? Answer in one word.';await generate(false)
 if(!bookNow.chats.length)throw Error('no chat '+pending)
 const sentence='He said, "I dont know what to say"'
 draft.value=sentence;update()
 draft.setSelectionRange(0,sentence.length)
 closePanel();await command('ask')
 assert(scope==='Selection'&&context().at(0).text===sentence,'missing selection')
 bookNow.chats.push({q:'Check',key:'Selection:'+current.id+':0:'+sentence.length,scope:'Selection',a:'Please provide the **Book instructions** and the **Current passage**.'})
 $('question').value='Check';$('question').dispatchEvent(new Event('input'))
 await command('send')
 const reply=bookNow.chats.at(-1).a
 assert(!missingDraft(reply)&&/don['’]t know what to say\.[”"]/.test(reply),'proofread failed '+pending+' '+reply)
 assert(draft.value===sentence && $('conversation').textContent.includes(bookNow.chats.at(-1).edit?.replacement||reply),'draft or reply display')
 await tick();await send('preview','edit')
 const realInference=inference
 let attempts=0,nChats=bookNow.chats.length
 try{
  inference=async()=>{attempts++;return 'Please provide the passage to check.'}
  question='Check';await command('send')
  assert(attempts===3&&pending.startsWith('Incomplete')&&bookNow.chats.length===nChats,'invalid answer recorded as success')
 }finally{inference=realInference}

 // Verify actual short-form chat suggestions and the anchored Apply action.
 const last=bookNow.chats.at(-1)
 assert(last.edit,'Missing actionable chat correction')
 await command('chatAccept',String(bookNow.chats.length-1))
 assert(draft.value===last.edit.replacement,'Applying a verified chat edit')
 closePanel();left.hidden=true
 const sample='She walk to the garden yesterday. He raised his shoulders to show that he did not know. It was due to the fact that it was raining that the match was cancelled. I saw the the red kite.'
 draft.value=sample;update();resetLive()
 await runLive()
 const realKinds=marks.map(m=>m.kind)
 assert(marks.some(m=>m.kind==='grammar'),'no live grammar · '+liveMessage)
 const fixtures=[
  {kind:'grammar',original:'walk',replacement:'walked',reason:'The action took place yesterday.'},
  {kind:'word',original:'raised his shoulders to show that he did not know',replacement:'shrugged',reason:'One verb conveys both the movement and the uncertainty.'},
  {kind:'flow',original:'It was due to the fact that it was raining that the match was cancelled.',replacement:'The rain cancelled the match.',reason:'The repeated clauses obscure the cause.'},
  {kind:'echo',original:'the the',replacement:'the',reason:'Repeated article.'}]
 const fixture=()=>readNotes({notes:fixtures},{text:sample,start:0})
 marks=fixture();paint()
 assert(marks.length===4&&ink.children.length>=4,'marks '+ink.children.length)
 await tick();await send('preview','main')
 const press=async p=>{
  const r=p.boxes[0];draft.dispatchEvent(new MouseEvent('contextmenu',{bubbles:true,cancelable:true,button:2,clientX:r.left+3,clientY:r.top+4}))
  assert(sheet.open&&activeMark.kind===p.kind,'context menu')
 }
 await press(marks[1]);await command('rejectMark')
 assert(ignored.length===1&&fixture().length===3,'dismissed')
 resetLive();marks=fixture();paint();await press(marks[1]);await command('rejectMark')
 resetLive();assert(fixture().length===3,'learned reject')
 await command('forget','0');assert(fixture().length===4,'forgot')
 closePanel();marks=fixture();paint()
 await press(marks[3]);await command('protect');await command('keepIt')
 assert(bookNow.keep.includes('the the')&&fixture().length===3,'protect')
 await press(marks[0]);await command('take')
 assert(current.text.startsWith('She walked')&&current.versions.some(v=>v.text===sample),'inline apply')
 const before=draft.value
 const sample2='Some words. '.repeat(80)+sample
 draft.value=sample2;update();resetLive()
 marks=readNotes({notes:fixtures},{text:sample,start:sample2.length-sample.length})
 paint()
 const y=marks[0].boxes[0].top;draft.scrollTop=322;paint()
 assert(Math.abs(y-marks[0].boxes[0].top-draft.scrollTop)<1.5,'scroll alignment')
 resetLive();let release
 inference=()=>new Promise(r=>release=r)
 const waiting=runLive()
 draft.value=before;update()
 release(JSON.stringify({notes:fixtures}));await waiting
 inference=realInference
 assert(!ink.children.length,'stale note')
 await command('zen');assert(ink.children.length===0,'no zen marks');await command('zen')
 await flush()
 assert(JSON.parse(await send('load')).books[0].keep.includes('the the'),'stored word')
 window.results='model categories: '+realKinds.join(',')+' · all four colour and position fixtures / right click / reject twice / forget / keep / apply / stale / scroll'


 await command('zen'); assert(zen&&getComputedStyle(left).display==='none','zen')
 await command('zen');await command('scene');$('nameForm').requestSubmit()
 assert(allScenes().length===2,'new scene')
 draft.value='one two three';update();draft.setSelectionRange(4,4)
 await command('split');$('nameForm').requestSubmit()
 assert(current.text==='two three','split')
 await command('chapter');$('nameForm').requestSubmit()
 assert(bookNow.chapters.length===2,'chapter')
 await command('archive',current.id);assert(allScenes().length===3,'archive')
 await command('find');$('search').value='two';$('search').oninput();assert($('found').querySelector('button'),'find')
 await command('frags');$('noteText').value='thought';await command('capture');assert(bookNow.fragments[0]==='thought','fragment')
 await command('memory');$('project').value='Keep fragments';$('project').dispatchEvent(new Event('input'))
 await command('music');await command('pin');$('label').value=' test';$('url').value='spotify:playlist:1234567890123456789012';$('pin').requestSubmit()
 assert(state.lists.length===1,'playlist')
 await command('spotify',state.lists[0].id);music()
 assert(sheet.textContent.includes('✓'),'playlist indicator')
 await command('close');await flush()
 let copy=JSON.parse(await send('load'))
 assert(copy.playlist===state.lists[0].id,'playlist persistence')
 if(!copy.books[0].past.length)throw Error('Persistence')
 await send('test','PASS 1.3 repeated markers / word cache / stop and retry / undo+redo & Memory / paged Unicode search / TK split / word restore / session coverage / flow / selected Check / recovery / panel status / review / acceptance / snapshot / conversation / persist / zen / navigation / split / archive / search / fragments / pinning / memory '+window.results)
}catch(e){await send('test','FAIL '+(e.message||e)+' '+e.stack)}
}
async function literaryTest(assert){
 const a=current,b=scene('Arrival','No train came. Mira was Dev’s only sister. The station clock was a blind white eye. The answer was ZEBRA.')
 a.name='Departure'
 bookNow.chapters.push(chapter('Two',b))
 draft.value='On Tuesday, Mira waited at Puri station. Dev was her father. The clock stared down like a white eye. No train came.';update()
 draft.setSelectionRange(0,a.text.length)
 await command('commands');$('filter').value='fingerprint';$('filter').oninput()
 assert($('matches').querySelector('button').dataset.c==='fingerprint','palette')
 $('matches').querySelector('button').click();sheet.querySelector('[data-c=addSample]').click()
 assert($('samples').value===a.text,'designate')
 $('feedback').value='Keep fragments and plain words.';$('feedback').oninput({target:$('feedback')})
 await command('derive')
 assert(/fragment|plain|simple/i.test($('profile')?.value||'')&&!fingerprintPrompt(),'preview '+sheet.textContent)
 const log=[$('profile').value]
 await command('activateVoice');assert(stylePrompt().includes(log[0]),'active')
 await flush();assert(JSON.parse(await send('load')).books[0].fingerprint.samples===a.text,'saved')
 await command('fingerprint');await command('pauseVoice');assert(!fingerprintPrompt(),'pause')
 await command('fingerprint');await command('clearVoice');await command('forgetVoice');assert(!bookNow.fingerprint,'forget')
 await command('echoes');await command('findEcho');assert(sheet.textContent.includes('Possible refrain'),'echo '+sheet.textContent)
 await command('openSource',String(sources.findIndex(p=>p.s===b&&p.text==='No train came')))
 assert(current===b&&draft.value.slice(draft.selectionStart,draft.selectionEnd)==='No train came','jump')
 draft.setSelectionRange(0,b.text.indexOf('The answer'))
 assert(!readerText().includes('ZEBRA')&&readerText().includes('Tuesday'),'boundary')
 for(const k of ['reader','continuity','echoes']){
  await command(k);await command('readBook',k)
  log.push(sheet.textContent)
  if(k==='continuity')assert(sheet.textContent.includes('PlaceOn Tuesday')&&sheet.textContent.includes('TimeOn Tuesday')&&sheet.textContent.includes('Possible conflict')&&sources.slice(0,2).every(p=>/father|sister/.test(p.text)),sheet.textContent)
  assert(k==='reader'?sheet.querySelectorAll('h3').length===4&&!sheet.textContent.includes('ZEBRA'):sources.length>=2&&sources.every(p=>p.s.text.startsWith(p.text,p.start)),log.join(' / '))
 }
 await send('test','PASS '+log.join(' / '))
}

// Small end-to-end editor check for local model changes.
async function editorTest(assert){
 const text='She walk to the station yesterday. The last train had gone.'
 draft.focus();document.execCommand('insertText',false,text)
 await command('reviewSession');await command('runSession')
 assert(proposals.some(p=>text.includes(p.original)&&p.replacement),'session review '+pending+JSON.stringify(proposals))
 await command('unload')
 closePanel();draft.setSelectionRange(0,0)
 document.querySelector('header [data-c=ask],button[data-c=ask]').click()
 const ask=async q=>{
  const n=bookNow.chats.length
  $('question').value=q;$('question').dispatchEvent(new Event('input'))
  await command('send')
  assert(bookNow.chats.length===n+1&&bookNow.chats.at(-1).editor==='Ozan','chat '+pending)
  return bookNow.chats.at(-1).a
 }
 const sceneReply=await ask('Where did she go? Answer briefly.')
 assert(/station/i.test(sceneReply),'scene '+sceneReply)
 $('scope').value='General';$('scope').dispatchEvent(new Event('change'))
 const generalReply=await ask('What is the plural of goose?')
 assert(/geese/i.test(generalReply),'general '+generalReply)
 assert(draft.value===text,'unsolicited edit')
 await command('unload')
 await send('test','PASS session review, unload, reload, Ask Ozan, general chat, unchanged draft, unload · '+sceneReply+' · '+generalReply)
}

async function notebookTest(assert,tick){
 const b=bookNow,s=current,next=scene('The crossing')
 b.name='The Ferry Home';chapterNow.name='Part One';chapterNow.scenes.push(next)
 s.name='Low tide';s.notes='Keep the tide low until the ferry returns.'
 b.notes='The whole story takes place between two crossings.\n\nWhat does Leela know about the letter? Let her carry it for a while before we see the handwriting.\n\nCheck the distance from the jetty to the tea stall. It should be close enough to hear the cups being washed.'
 b.fragments=['A bell beneath the water','The colour of wet rope'];b.scratch='The boatman'
 draft.value='By the time Leela reached the jetty, the river had given back the steps. She counted seven of them. In July there had been three.\n\nThe ferry was still on the other bank. A boy in a school shirt stood on the last step, rinsing a pair of white shoes.\n\n“Will it come?” she asked.\n\nHe held one shoe up by the laces and waited for the water to run out.\n\n“Eventually,” he said.'
 update();headings();draft.setSelectionRange(53,53);await flush();await tick()
 await send('preview','main')
 $('bar').querySelector('[data-c=notes]').click()
 const field=()=>$('noteText')
 assert(field().value===s.notes,'scene notes')
 $('noteList').querySelector('[data-id=book]').click()
 assert(field().value===b.notes&&field().clientWidth>600,'book notes')
 await flush();await tick();await send('preview','notebook')
 const before=b.notes
 field().setSelectionRange(before.length,before.length)
 document.execCommand('insertText',false,' Later.')
 assert(b.notes===before+' Later.'&&document.execCommand('undo')&&b.notes===before,'native note undo')
 await command('notePage',next.id);document.execCommand('insertText',false,'Clouds')
 await command('frags');assert(field().value==='The boatman','scratch')
 field().setSelectionRange(11,11);document.execCommand('insertText',false,' waits.')
 await command('capture')
 assert(b.fragments[0]==='The boatman waits.'&&b.fragments.length===3,'capture')
 await tick();await tick()
 const savedBook=JSON.parse(await send('load')).books[0]
 assert(savedBook.chapters[0].scenes[1].notes==='Clouds'&&savedBook.fragments[0]===b.fragments[0]&&savedBook.notes===before,'autosave')
 const original=s.text
 await command('insert','0');assert(s.text===original.slice(0,53)+b.fragments[0]+original.slice(53),'insert')
 assert(document.execCommand('undo')&&s.text===original,'insert undo')
 const status=value=>{$('sceneStage').value=value;$('sceneStage').dispatchEvent(new Event('change'))}
 const scene3=scene('The letter'),scene4=scene('After the rain')
 next.status='explore';scene3.status='revisit';scene4.status='locked'
 b.chapters.push(chapter('Part Two',scene3));b.chapters[1].scenes.push(scene4)
 const earlier=original.replace('given back the steps','receded').replace('seven of them','each one').replace('white shoes','school shoes')
 const oldVersion={label:'Manual',date:'28/12/2026, 09:30',text:earlier.slice(0,105)}
 s.versions=[{label:'Before suggestion',date:'30/12/2026, 18:40',text:earlier},{label:'First crossing',named:true,date:'30/12/2026, 12:15',text:earlier.slice(0,220)},oldVersion]
 $('bar').querySelector('[data-c=history]').click()
 assert($('sceneStage').value==='none','unmarked')
 status('draft');await command('namePoint');$('nameEntry').value='Opening revised';$('nameForm').requestSubmit()
 assert(s.versions[0].named&&s.versions.includes(oldVersion),'named + legacy')
 await command('inspectVersion','1')
 assert(sheet.querySelector('.removed strong')&&sheet.querySelector('.added strong'),'real diff')
 await tick();await send('preview','history')
 next.versions=[{date:'Yesterday',label:'Manual',text:'At sea.'}]
 await command('inspectScene',next.id);assert(current===s&&sheet.querySelector('.removed').textContent.includes('At sea.'),'inspect other scene')
 await command('inspectScene',s.id);status('locked')
 assert(!draft.readOnly,'premature lock')
 await command('lockScene');await command('close')
 draft.focus();document.execCommand('insertText',false,'Forbidden')
 assert(draft.readOnly&&s.text===original&&!replaceRange(0,1,'!'),'locked')
 await command('split');assert(!sheet.open&&s.text===original,'locked split')
 await flush();assert(JSON.parse(await send('load')).books[0].chapters[0].scenes[0].status==='locked','saved lock')
 await command('history');await command('unlockScene');await command('close')
 assert(!draft.readOnly&&s.status==='draft','unlock')
 await command('history');await command('inspectVersion','1');await command('previewPiece','0')
 assert(s.text===original,'no automatic restore')
 await command('restorePiece','0')
 assert(s.text!==original&&document.execCommand('undo')&&s.text===original,'history restore undo')
 for(let i=0;i<32;i++){next.text='Page '+i;snapshot('Before writing',next)}
 assert(next.versions.length===31,'rolling')
 draft.value=original.repeat(12);update();draft.setSelectionRange(710,724,'backward');draft.scrollTop=680;await tick()
 const y=draft.scrollTop
 await command('notes');await command('notePage',next.id)
 document.dispatchEvent(new KeyboardEvent('keydown',{key:'Escape'}));await tick()
 assert(notebook.hidden&&document.activeElement===draft&&current===s&&draft.selectionStart===710&&draft.selectionEnd===724&&draft.scrollTop===y&&y>0,'return '+draft.scrollTop+' '+draft.selectionStart)
 await command('lens');await command('inspectScene',next.id);await command('close');await tick()
 assert(draft.selectionStart===710&&draft.selectionEnd===724&&draft.scrollTop===y,'history return '+draft.scrollTop)
 await command('notes');await command('scene');$('nameForm').requestSubmit()
 assert(notebook.hidden&&current!==s&&document.activeElement===draft,'new scene')
 await command('select',s.id);assert(current===s&&draft.value===original.repeat(12),'select')
 await send('test','PASS history status, lock, diff, checkpoint, return, Notebook pages, private edits, undo, scratch, fragment insert/undo, autosave, exact selection and scroll, create/select')
}
