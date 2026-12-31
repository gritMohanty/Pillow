
// Only finalized phrases enter the editor. Never persist a microphone session.
let speechTake=null, pendingSpeech='', insertingSpeech=false, quietDictation=false
window.unfinishedVoice=()=>!!(speechTake||pendingSpeech)

function showSpeech(){
 const s=speechTake
 $('mic').setAttribute('aria-pressed',String(!!s))
 $('mic').title=(s?'Stop':'Start')+' dictation  ⇧⌘I'
 $('speechBar').hidden=!s&&!pendingSpeech
 $('speechState').textContent=s?.status||'Not inserted'
 $('speechStop').hidden=!s
 $('speechStop').disabled=!!s?.stopping
 $('speechInsert').hidden=$('speechDiscard').hidden=!!s||!pendingSpeech
 const view=$('speechPreview')
 view.textContent=pendingSpeech||s?.preview||''
 view.scrollTop=view.scrollHeight
}
function speechPosition(s){
 return !s.detached&&!sheet.open&&!draft.disabled&&current===s.scene&&bookNow===s.book&&
        current.text===s.source&&draft.value===s.source&&draft.selectionStart===s.at&&draft.selectionEnd===s.at
}
async function toggleSpeech(){
 if(speechTake)return stopSpeech()
 if(pendingSpeech)return toast('Insert or discard the previous phrase first.')
 if(draft.selectionStart!==draft.selectionEnd||composing)return toast('Place the cursor where you want to dictate.')
 stopReading()
 cancelScrollRestore()
 draft.focus()
 const s=speechTake={id:uid(),scene:current,book:bookNow,at:draft.selectionEnd,source:draft.value,status:'Preparing microphone…'}
 resetLive(false)
 showSpeech()
 try{await send('dictate',{id:s.id,title:bookNow.name})}
 catch(e){if(speechTake===s){speechTake=null;showSpeech();fail(e)}}
}
function stopSpeech(){
 const s=speechTake
 if(!s||s.stopping)return
 s.stopping=true
 s.status='Finishing…'
 showSpeech()
 send('dictateStop',s.id).catch(fail)
}
function interruptSpeech(){
 if(!speechTake||insertingSpeech)return
 speechTake.detached=true
 stopSpeech()
}
function watchSpeechCursor(){
 if(speechTake&&!insertingSpeech&&!speechPosition(speechTake))interruptSpeech()
}
draft.addEventListener('select',watchSpeechCursor)
document.addEventListener('selectionchange',watchSpeechCursor)
draft.addEventListener('beforeinput',interruptSpeech)
draft.addEventListener('compositionstart',interruptSpeech)
document.addEventListener('focusin',e=>{
 if(speechTake&&e.target!==draft&&e.target.matches('textarea,input,[contenteditable=true]'))interruptSpeech()
})

const spokenMarks={'new paragraph':'\n\n','new line':'\n','open quote':'“','close quote':'”',
 'em dash':'—','question mark':'?','exclamation mark':'!','full stop':'.',comma:',',colon:':',semicolon:';',ellipsis:'…'}
function formatSpeech(raw,enabled){
 const text=raw.trim()
 if(!enabled)return text
 const token=/\b(literal\s+)?command[,:]?\s+(new paragraph|new line|open quote|close quote|em dash|question mark|exclamation mark|full stop|comma|colon|semicolon|ellipsis)\b[.,!?;:]?/gi
 let out='',cursor=0
 for(const m of text.matchAll(token)){
  const before=text.slice(cursor,m.index)
  cursor=m.index+m[0].length
  if(m[1]){out+=before+m[0].slice(m[1].length);continue}
  const mark=spokenMarks[m[2].toLowerCase()]
  out+=before.trimEnd()
  if(mark==='“'){
   if(out&&!/[\s“—]$/.test(out))out+=' '
  }else if(!['\n','\n\n','”'].includes(mark)){
   out=out.replace(/[.,!?;:]$/,'')
  }
  out+=mark
  if(/^[\n“—]/.test(mark))while(text[cursor]===' ')cursor++
 }
 return (out+text.slice(cursor)).replace(/\bliteral\s+command\b/gi,'command')
}
function joinSpeech(left,phrase){
 return left&&!/[\s“‘(\[—-]$/.test(left)&&!/^[\s.,!?;:…’”)\]—]/.test(phrase)?' '+phrase:phrase
}
function commitSpeech(s,phrase,raw=''){
 if(!speechPosition(s))return false
 // Replace only automatic punctuation from our immediately preceding phrase.
 const mark=s.commands&&/^\s*command[,:]?\s+(comma|colon|semicolon|em dash|full stop|question mark|exclamation mark|ellipsis)\b/i.test(raw)
 if(mark&&!s.inserted&&/[.,!?;:]$/.test(s.source.slice(0,s.at))){
  toast('Existing punctuation kept. Choose where to insert the dictated mark.')
  return false
 }
 const start=s.at-(mark&&s.autoMark?1:0)
 const text=joinSpeech(s.source.slice(0,start),phrase)
 const end=s.at+(s.pad||0)
 const pad=/^[\p{L}\p{N}“‘(]/u.test(s.source.slice(end))&&!/[\s“‘(—-]$/.test(text)?' ':''
 if(!s.inserted){snapshot('Before dictation');autoTime=Date.now()}
 insertingSpeech=true
 quietDictation=true
 try{
  if(!replaceRange(start,end,text+pad,true))return false
  s.at=start+text.length
  s.pad=pad.length
  s.autoMark=/[.,!?;:]$/.test(phrase)&&!/\bcommand[,:]?\s+(comma|colon|semicolon|full stop|question mark|exclamation mark)[.,!?;:]?$/i.test(raw)
  if(pad){draft.setSelectionRange(s.at,s.at);rememberCursor()}
  s.source=draft.value
  s.inserted=true
  return true
 }finally{insertingSpeech=false}
}
function insertPendingSpeech(){
 if(!pendingSpeech||speechTake)return
 if(draft.selectionStart!==draft.selectionEnd)return toast('Place the cursor where the phrase belongs.')
 if(commitSpeech({scene:current,book:bookNow,at:draft.selectionEnd,source:draft.value},pendingSpeech)){
  pendingSpeech=''
  showSpeech()
 }
}
window.dictationEvent=(id,kind,text)=>{
 const s=speechTake
 if(!s||s.id!==id)return
 switch(kind){
 case 'loading':if(!s.stopping)s.status='Loading Parakeet…';break
 case 'ready':
  s.commands=text==='commands'
  if(!s.stopping)s.status='Listening'
  break
 case 'stopping':s.status='Finishing…';s.stopping=true;break
 case 'partial':s.preview=text;break
 case 'final':{
  const phrase=formatSpeech(text,s.commands)
  if(!phrase&&s.preview){
   pendingSpeech+=joinSpeech(pendingSpeech,s.preview)
   interruptSpeech()
   toast('Only a preview was available. Check it before inserting.')
  }
  s.preview=''
  if(phrase&&!commitSpeech(s,phrase,text)){
   pendingSpeech+=joinSpeech(pendingSpeech,phrase)
   interruptSpeech()
  }
  break
 }
 case 'end':
  if(text&&s.preview)pendingSpeech+=joinSpeech(pendingSpeech,s.preview)
  speechTake=null
  if(text)toast(text)
  if(!quietDictation)scheduleLive()
  break
 }
 showSpeech()
}
