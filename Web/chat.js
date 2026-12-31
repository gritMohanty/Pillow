
function formatAnswer(raw){
 return esc(raw.trim()).replace(/\*\*([^*\n]+)\*\*/g,'<strong>$1</strong>').replace(/^#{1,4}\s+(.+)$/gm,'<strong>$1</strong>').replace(/\n{3,}/g,'\n\n')
}
function chatView(){
 const a=bookNow.chats
 if(!a.length)return `<div class="starters"><h2>${scope==='General'?'Ask Ozan':'A second reading'}</h2><p class="dim">${scope==='General'?'Chat privately without manuscript context.':'Choose a question or ask your own.'}</p>
 ${(scope==='General'?['Help me find a word for…','Discuss a literary technique…']:['Proofread this','Check for inconsistencies. Cite the passages.','What is left unsaid?','Where does the rhythm change?']).map(q=>button('prompt',q,q,'line suggestion')).join('')}</div>`
 return a.map((o,i)=>{
 const edit=o.edit
 const valid=edit&&!o.applied&&edit.id===current.id&&current.text.slice(edit.start,edit.end)===edit.original&&current.text.length===edit.length&&current.text.slice(Math.max(0,edit.start-42),edit.start)===edit.before&&current.text.slice(edit.end,edit.end+42)===edit.after
 const body=edit?`<div class="correction"><small>Suggested wording</small><p>${esc(edit.replacement)}</p>${valid?primary('chatAccept','Apply change',i):'<small>'+ (o.applied?'Applied':'Earlier draft')+'</small>'}</div><details><summary>Why this edit?</summary><p>${formatAnswer(edit.reason)}</p></details>`:
   missingDraft(o.a)&&!o.scope.startsWith('General')?`<details><summary>Earlier incomplete reply</summary><p>${formatAnswer(o.a)}</p></details>`:`<p>${formatAnswer(o.a)}</p>`
 return `<article><div class="bubble">${esc(o.q)}</div><div class="byline"><strong>${esc(o.editor||'Gemma')}</strong><span>${esc(o.scope.replace(/ · \d+\.\d+ · /,' · ').replace(/^Scene · /,''))}</span></div>${body}<div class="chatTools">${act('copyReply','Copy',i)}${act('prompt','Ask again',o.q)}</div></article>`
 }).join('')
}
function chatMenu(){
 modal('Conversation',`<p class="dim">Ozan v1 12B · On this Mac</p>${button('liveSettings','Live suggestions…')+button('unload',busy?'Stop response':'Unload Ozan')+button('clear','Clear this book’s chat…')}`)
}
function resizeQuestion(){
 const box=$('question')
 if(!box)return
 box.style.height='auto';box.style.height=Math.min(148,box.scrollHeight+2)+'px'
}
function editFromChat(raw,p){
 let obj
 try{obj=JSON.parse(raw)}catch{return null}
 const {original,replacement,reason}=obj||{}
 if(typeof reason!=='string'||!reason.trim())return null
 if(original===''&&replacement==='')return {answer:reason}
 if(![original,replacement].every(v=>typeof v==='string'&&v.trim())||original===replacement||!p.text.includes(original)||p.text.indexOf(original)!==p.text.lastIndexOf(original)||replacement.length>original.length*1.65+15||learned(obj))return null
 const start=p.base+p.text.indexOf(original),end=start+original.length
 return {answer:replacement+'\n\n'+reason,edit:{id:p.id,start,end,original,replacement,reason,kind:'proofread',length:p.source.length,before:p.source.slice(Math.max(0,start-42),start),after:p.source.slice(end,end+42)}}
}
function chatApply(i){
 const o=bookNow.chats[i],p=o?.edit
 if(!p||p.id!==current.id||current.text.length!==p.length||current.text.slice(Math.max(0,p.start-42),p.start)!==p.before||current.text.slice(p.end,p.end+42)!==p.after||current.text.slice(p.start,p.end)!==p.original)return toast('That passage has changed. Ask again.')
 applyNote({...p,source:current.text,chat:o},p.replacement)
 if(current.text.slice(p.start,p.start+p.replacement.length)===p.replacement){o.applied=true;dirty();renderResponses()}
}
