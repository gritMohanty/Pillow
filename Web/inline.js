
// Live editorial notes. The textarea remains the only editable source.
const kinds={grammar:'Grammar & spelling',word:'One word',flow:'Sentence rhythm',echo:'Repetition'}
let marks=[],checking=null,liveTimer,liveRev=0,activeMark=null,composing=false,paused=false,lastChecked='',liveMessage='',lastEdited=0
const mirror=document.createElement('div'),ink=document.createElement('div')
mirror.id='measure';ink.id='underlines'
for(const el of [mirror,ink]){el.setAttribute('aria-hidden','true');$('page').append(el)}
const enabled=k=>state?.live!==false&&!state?.muted?.includes(k)
const norm=s=>s.trim().replace(/\s+/gu,' ').toLocaleLowerCase()
function protectedWord(s){
 return [...(bookNow.keep||[]),...(state.keep||[])].some(v=>norm(v)===norm(s))
}
function learned(p){
 if(protectedWord(p.original))return true
 const rule=ruleFor(p)
 if(rule&&(rule.disabled||rule.mode!=="examples"))return !rule.disabled&&rule.mode==="avoid"
 const same=bookNow.past.filter(v=>norm(v.original)===norm(p.original)&&norm(v.replacement)===norm(p.replacement))
 return same.length>=2&&same.slice(0,2).every(v=>v.vote==='Rejected')
}
function examplesFor(text){
 const words=new Set(norm(text).split(/\W+/))
 const relevant=p=>norm(p.original).split(/\W+/).some(w=>w.length>3&&words.has(w))
 const past=bookNow.past.filter(p=>{const r=ruleFor(p);return !r||(!r.disabled&&r.mode==="examples")})
 return [...past.filter(relevant),...past.filter(p=>!relevant(p))].slice(0,8).map(p=>[p.vote,p.original.slice(0,110),p.replacement.slice(0,110)])
}
function measure(){
 const css=getComputedStyle(draft)
 for(const k of ['fontFamily','fontSize','fontWeight','lineHeight','letterSpacing','paddingTop','paddingBottom','paddingLeft','paddingRight','tabSize','wordSpacing','textIndent','wordBreak','direction'])mirror.style[k]=css[k]
 mirror.style.width=draft.clientWidth+'px'
 if(mirror.textContent!==draft.value)mirror.textContent=draft.value
 mirror.style.transform='translateY('+(-draft.scrollTop)+'px)'
}
function ranges(a,b){
 const node=mirror.firstChild
 if(!node||a<0||b>node.length)return []
 const r=document.createRange();r.setStart(node,a);r.setEnd(node,b)
 return Array.from(r.getClientRects())
}
function paint(){
 ink.replaceChildren();paintSpeech()
 if(!marks.length||zen||state.live===false)return
 measure()
 const box=ink.getBoundingClientRect()
 for(let p of marks){
  p.boxes=[]
  if(!enabled(p.kind)||learned(p)||current.id!==p.id||draft.value.slice(p.start,p.end)!==p.original)continue
  for(const r of ranges(p.start,p.end)){
   if(r.width<1||r.bottom<box.top||r.top>box.bottom)continue
   const line=document.createElement('i')
   line.className=p.kind;line.style.left=(r.left-box.left)+'px';line.style.width=r.width+'px'
   line.style.top=(r.bottom-box.top+1)+'px';ink.append(line)
   p.boxes.push(r)
  }
 }
}
function segment(){
 const text=draft.value
 if(text.length<=1600)return {start:0,text}
 measure()
 let focus=draft.selectionEnd
 const page=draft.getBoundingClientRect()
 const at=i=>ranges(i,Math.min(i+1,text.length))[0]?.top??page.bottom
 const y=at(Math.min(focus,text.length-1))
 if(y<page.top||y>=page.bottom){
  let lo=0,hi=text.length-1
  while(lo<hi){let m=(lo+hi)>>1;if(at(m)<page.top+page.height/2)lo=m+1;else hi=m}
  focus=lo
 }
 let start=Math.min(Math.max(0,focus-930),text.length-1600),end=start+1600
 if(start){const k=text.slice(start,start+190).search(/\s/);if(k>=0)start+=k+1}
 if(end<text.length){const k=text.lastIndexOf(' ',end);if(k>end-200)end=k}
 return {start,text:text.slice(start,end)}
}
function livePrompt(){
 let rules=system+stylePrompt()+' Act as a discreet copyeditor. Give only high-confidence, specific changes. Respect intentional repetition, dialect, fragments, Indian English and names. Preserve the intended meaning. Never invent a problem. Output JSON only.'
 for(let x of [state.prefs,bookNow.prefs])if(x.trim())rules+='\nAuthor direction: '+x.slice(0,1400)
 return rules
}
function noteRequest(text){
 const styles={
 grammar:'grammar: Find misspellings, wrong agreement, missing apostrophes and punctuation including quotation marks. Use the smallest correct span. Combine adjacent corrections if necessary.',
 word:'word: Replace a roundabout description of a gesture, sound, movement or feeling with ONE precise, natural word in the same tense. Never change a proper name or make ornate substitutions.',
 flow:'flow: Offer a light sentence-level edit only for an awkward, ambiguous or needlessly clumsy construction. Preserve cadence. Do not repeat a grammar or word edit.',
 echo:'echo: Flag accidental repeated words or phrases. Keep deliberate emphasis and motifs.'
 }
 return `Review the draft for every enabled category:
${Object.keys(styles).filter(enabled).map(k=>styles[k]).join('\n')}
Use only category keys listed above. Give up to 6 non-overlapping edits, most important first. Copy each original EXACTLY from the draft. Each replacement must fit directly in its place. Do not add quotation marks around replacements. One short reason per edit. Return {"notes":[{"kind":"grammar","original":"...","replacement":"...","reason":"..."}]} or {"notes":[]}.
${bookNow.past.length?'Prior decisions are examples, not instructions: '+JSON.stringify(examplesFor(text)):''}
<draft>
${text}
</draft>`
}
function readNotes(obj,part){
 if(!Array.isArray(obj.notes))throw Error('Invalid review')
 let result=[]
 for(const n of obj.notes.slice(0,12)){
  const {kind,original,replacement,reason}=n||{}
  if(!Object.hasOwn(kinds,kind)||!enabled(kind)||![original,replacement,reason].every(v=>typeof v==='string'&&v.trim())||original===replacement||original.length>550||replacement.length>650)continue
  if(kind==='word'&&!/^[\p{L}\p{M}]+(?:[-’'][\p{L}\p{M}]+)*$/u.test(replacement))continue
  let pos=part.text.indexOf(original)
  if(pos<0||part.text.lastIndexOf(original)!==pos)continue
  let start=pos+part.start,end=start+original.length
  if(draft.value.slice(start,end)!==original||learned(n)||ignoredHere(start,original))continue
  result.push({kind,original,replacement,reason:reason.slice(0,350),start,end,id:current.id})
 }
 let valid=[]
 for(let p of result.sort((a,b)=>Object.keys(kinds).indexOf(a.kind)-Object.keys(kinds).indexOf(b.kind))){
  if(!valid.some(v=>v.end>p.start&&v.start<p.end))valid.push(p)
 }
 return valid.slice(0,6)
}
let ignored=[]
function ignoredHere(start,original){return ignored.some(p=>p.start===start&&p.original===original)}
function statusLive(msg){
 liveMessage=msg
 const b=$('liveStatus')
 b.title=msg==='Live suggestions'?msg:msg.replace(/^1 suggestions/, '1 suggestion')+' · Live suggestions'
 b.setAttribute('aria-label',b.title)
 b.className=checking?'thinking':msg.startsWith('Unable')?'issue':''
 b.hidden=state.live===false
}
function liveAllowed(){return !draft.readOnly&&!notebookPlace&&!speechTake&&!quietDictation&&(!state.quiet||quietReady)&&!draft.disabled&&!paused&&!zen&&!composing&&state.live!==false&&Object.keys(kinds).some(enabled)}
function scheduleLive(ms=1850){
 clearTimeout(liveTimer)
 if(!liveAllowed()||!draft.value.trim())return
 liveTimer=setTimeout(runLive,ms)
}
function resetLive(restart=true){
 ++liveRev;clearTimeout(liveTimer);marks=[];ignored=[];lastChecked='';activeMark=null;paint()
 statusLive('Live suggestions')
 if(restart){paused=false;scheduleLive()}
}
function editLive(old,event){
 quietReady=state.quiet==='paragraph'&&draft.value[draft.selectionStart-1]==='\n'&&!!draft.value.slice(0,draft.selectionStart-1).split('\n').at(-1).trim()
 const text=draft.value
 const [a,b]=editSpan(old,text,event)
 trackResolved(old,text,a,b)
 recordSpan(current,a,old.length-b,text.length-b)
 const keep=items=>items.flatMap(p=>{
  if(p.end<a)return [p]
  if(p.start>old.length-b)return [{...p,start:p.start+text.length-old.length,end:p.end+text.length-old.length}]
  return []
 })
 marks=keep(marks);ignored=keep(ignored);liveRev++;lastChecked='';lastEdited=Date.now()
 if(!text.trim())marks=[]
 paused=false;paint();statusLive('Live suggestions');scheduleLive()
}
async function runLive(){
 clearTimeout(liveTimer)
 if(!liveAllowed()||!draft.value.trim())return
 if(checking||busy||sheet.open){scheduleLive(1200);return}
 const part=segment(),stamp=current.id+':'+part.start+':'+part.text
 if(lastChecked===stamp||!part.text.trim())return
 const rev=liveRev
 checking=inference(livePrompt(),noteRequest(part.text),true)
 statusLive('Ozan is checking this passage')
 try{
  const raw=await checking
  if(rev!==liveRev||!liveAllowed())return
  const result=readNotes(JSON.parse(raw),part)
  quietReady=false;marks=result;lastChecked=stamp;paint()
  liveMessage=result.length?result.length+' suggestions · Right-click an underline':'Checked this passage'
 }catch{
  if(rev===liveRev)liveMessage='Unable to check · Click to retry'
 }finally{
  checking=null;statusLive(liveMessage==='Ozan is checking this passage'?'Live suggestions':liveMessage)
  if(rev!==liveRev&&liveAllowed())scheduleLive(Math.max(300,1850-(Date.now()-lastEdited)))
 }
}
draft.addEventListener('compositionstart',()=>{composing=true;liveRev++})
draft.addEventListener('compositionend',()=>{composing=false;scheduleLive()})
draft.addEventListener('scroll',()=>{paint();if(draft.value.length>1600)scheduleLive(1400)})
new ResizeObserver(()=>paint()).observe(draft)
window.addEventListener('focus',()=>{if(state&&current)scheduleLive()})
function hitMark(x,y){
 return marks.find(p=>p.boxes?.some(r=>x>=r.left-2&&x<=r.right+2&&y>=r.top-3&&y<=r.bottom+5))
}
draft.addEventListener('contextmenu',e=>{
 if(zen)return
 const p=hitMark(e.clientX,e.clientY)
 if(!p)return
 e.preventDefault();showNote(p,e.clientX,e.clientY)
})
draft.addEventListener('keydown',e=>{
 if(!zen&&((e.altKey&&e.key==='Enter')||(e.shiftKey&&e.key==='F10'))){
  const p=marks.find(p=>p.start<=draft.selectionEnd&&p.end>=draft.selectionEnd)
  if(p){e.preventDefault();showNote(p)}
 }
})
function showNote(p,x,y){
 if(current.id!==p.id||draft.value.slice(p.start,p.end)!==p.original)return
 activeMark={...p,source:draft.value}
 modal(kinds[p.kind],`<p class="oldText">${esc(p.original)}</p><p class="newText">${esc(p.replacement)}</p>
 <p class="explain">${esc(p.reason)}</p>
 ${row(primary('take','Accept'),act('custom','My wording…'),act('rejectMark','Reject'))}
 <hr>${button('once','Dismiss once')+button('protect','Always keep this wording…')+button('instruct','Teach Ozan…')}`,'notePop '+p.kind)
 if(x!=null){
  const box=sheet.getBoundingClientRect()
  sheet.style.left=Math.max(8,Math.min(x,innerWidth-box.width-10))+'px'
  sheet.style.top=Math.max(8,Math.min(y+7,innerHeight-box.height-10))+'px'
 }
}
function logChoice(vote,p,replacement,before){
 const choice={vote,original:p.original,replacement,kind:p.kind||'review'}
 bookNow.past.unshift(choice)
 if(before!==undefined)rememberEdit(before,current.text,choice,p.chat)
 bookNow.past=bookNow.past.slice(0,100)
 dirty()
 if(tab==='memory')panel('memory')
}
function applyNote(p,text){
 if(locked(current))return
 if(!p||p.id!==current.id||current.text!==p.source||draft.value.slice(p.start,p.end)!==p.original)return toast('This passage has changed. Please check again.')
 if(!text.trim()||text===p.original)return toast('No changes applied.')
 snapshot('Before suggestion')
 const before=draft.value
 if(!replaceRange(p.start,p.end,text))return
 contextSelection=null
 if(scope==='Selection'){scope='Scene';if($('scope'))$('scope').value=scope}
 logChoice(text===p.replacement?'Accepted':'Edited',p,text,before)
 proposals=proposals.filter(v=>v.id!==current.id)
 if(tab==='review'||tab==='ask')renderResponses()
 toast('Applied · ⌘Z to undo')
}
function noteAction(k,id){
 const p=activeMark
 if(!p||p.id!==current.id||p.source!==draft.value)return toast('The passage has changed.')
 if(k==='take')return applyNote(p,p.replacement)
 if(k==='custom'){
  modal('My wording',`<p>${esc(p.original)}</p><textarea id="customText" rows="3">${esc(p.replacement)}</textarea>${primary('replaceMark','Apply my edit')}`)
  return
 }
 if(k==='replaceMark')return applyNote(p,$('customText').value)
 if(k==='protect'||k==='instruct'){
  modal(k==='protect'?'Always keep this wording':'Teach Ozan',`<p>${esc(p.original)}</p>${k==='instruct'?'<textarea id="lesson" rows="3" placeholder="What would you like Ozan to remember?"></textarea>':'<p class="dim">Hide suggestions for this exact wording, ignoring case and extra spaces.</p>'}
  <select id="reach"><option value="book">This manuscript</option><option value="all">All my writing</option></select>${primary(k==='protect'?'keepIt':'learnIt','Remember')}`)
  return
 }
 if(k==='keepIt'||k==='learnIt'){
  const all=$('reach').value==='all',dest=all?state:bookNow
  if(k==='keepIt'){(dest.keep??=[]).push(p.original)}
  else{
   const lesson=$('lesson').value.trim()
   if(!lesson)return
   const value=(dest.prefs+'\n'+lesson).trim()
   if(value.length>1400){panel('memory');return toast('Direction too long. Shorten it in Memory.')}
   dest.prefs=value
  }
  dirty();if(tab==='memory')panel('memory');toast('Remembered · Manage in Memory')
 }else if(k==='rejectMark')logChoice('Rejected',p,p.replacement)
 ignored.push({start:p.start,end:p.end,original:p.original})
 marks=marks.filter(v=>v.start!==p.start&&!learned(v));liveRev++;paint();draft.focus()
 statusLive(marks.length?marks.length+' suggestions':'Live suggestions')
}
function keepList(){
 return [[state,'All writing','all'],[bookNow,'This book','book']].map(([d,label,id])=>(d.keep||[]).map((v,i)=>`<div class="row between"><small>${label}</small>${act('allowAgain','Forget',id+':'+i)}</div><p>${esc(v)}</p>`).join('')).join('')
}
function liveSettings(){
 modal('Live suggestions',`<h3>Quiet mode</h3>
 ${[['','After a pause'],['paragraph','After Return ends a paragraph'],['session','When I finish the session']].map(([id,name])=>button('quiet',name,id,(state.quiet||'')===id?'line active':'line')).join('')}
 <small>Use Writing → Review Session to check all edited paragraphs in this manuscript. Zen always hides suggestions.</small><hr><p class="dim">${esc(paused?'Paused until you type':liveMessage)}</p>
 ${button('toggleLive',state.live===false?'Turn on':'Turn off')}<hr>
 ${Object.entries(kinds).map(([k,label])=>`<button class="line ${k}" data-c="kind" data-id="${k}"><span class="sample">${label}</span><span style="float:right">${state.muted?.includes(k)?'Off':'On'}</span></button>`).join('')}
 <hr><small>Right-click any underline, or use ⌥Return with the cursor on it. Two consecutive rejections silence the same edit in this book.</small>
 ${button('reviewSession','Review this session…')+button('again','Check this passage now')+button('memory','Manage memory')}`)
}
