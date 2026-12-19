(function(){
 let requestId=0;
 function element(tag,className,text){
  const node=document.createElement(tag);
  if(className)node.className=className;
  if(text!==undefined)node.textContent=text;
  return node;
 }
 function valueText(value){
  if(value===null||value===undefined||value==='')return '未填寫';
  if(Array.isArray(value))return value.map(item=>typeof item==='object'?JSON.stringify(item):String(item)).join('\n');
  if(typeof value==='object')return Object.entries(value).map(([key,item])=>key+'：'+(typeof item==='object'?JSON.stringify(item):String(item))).join('\n');
  return String(value);
 }
 function createDialog(){
  let dialog=document.getElementById('instanceCharacterDetailsDialog');
  if(dialog)return dialog;
  dialog=element('dialog','character-detail-dialog');
  dialog.id='instanceCharacterDetailsDialog';
  dialog.setAttribute('aria-labelledby','instanceCharacterDetailsTitle');
  const header=element('div','character-detail-header');
  const title=element('h2','', '角色資料');
  title.id='instanceCharacterDetailsTitle';
  const close=element('button','character-detail-close','關閉');
  close.type='button';
  close.addEventListener('click',()=>dialog.close());
  header.append(title,close);
  const content=element('div','character-detail-content');
  content.id='instanceCharacterDetailsContent';
  dialog.append(header,content);
  dialog.addEventListener('click',event=>{if(event.target===dialog)dialog.close();});
  document.body.appendChild(dialog);
  return dialog;
 }
 function addTextBlock(parent,title,value){
  if(value===null||value===undefined||value==='')return;
  const block=element('section','character-detail-text');
  block.append(element('h3','',title),element('p','',valueText(value)));
  parent.appendChild(block);
 }
 function addFields(parent,fields){
  const list=element('dl','character-detail-fields');
  for(const [label,value] of fields){
   if(value===null||value===undefined||value==='')continue;
   list.append(element('dt','',label),element('dd','',valueText(value)));
  }
  if(list.childElementCount)parent.appendChild(list);
 }
 window.openInstanceCharacterDetails=async function({db,playerName,characterData}={}){
  const dialog=createDialog(),content=dialog.querySelector('#instanceCharacterDetailsContent');
  const currentRequest=String(++requestId);
  dialog.dataset.requestId=currentRequest;
  content.replaceChildren();
  const details=characterData&&typeof characterData==='object'?characterData:{};
  const characterName=details.cname||details.name||details.character_name||'未命名角色';
  const layout=element('div','character-detail-layout');
  const portrait=element('div','character-detail-portrait');
  const emptyImage=element('span','character-detail-image-placeholder','尚無角色圖片');
  portrait.appendChild(emptyImage);
  const information=element('div','character-detail-information');
  information.append(element('h2','',characterName));
  if(playerName)information.append(element('p','character-detail-player','玩家：'+playerName));
  if(details.is_test_character)information.append(element('span','tag test','臨時測試角色'));
  addFields(information,[
   ['稱號',details.ctitle||details.title],
   ['種族／血統',details.crace||details.race],
   ['職業',details.cclass||details.class],
   ['性別／年齡',[details.cgender||details.gender,details.cage||details.age].filter(Boolean).join('／')],
   ['出身／所屬勢力',details.corigin||details.origin]
  ]);
  layout.append(portrait,information);
  content.appendChild(layout);
  addTextBlock(content,'外貌與性格',details.cappearance||details.appearance);
  addTextBlock(content,'角色背景',details.cbackground||details.background||details.description);
  addFields(content,[['基本屬性',details.attributes],['衍生數值',details.derived_stats]]);
  addTextBlock(content,'已學會的技能',details.known_skills||details.skills||details.cskills);
  addTextBlock(content,'已學會的法術',details.known_spells||details.spells);
  addTextBlock(content,'被動能力與特性',details.known_passives||details.passives);
  addTextBlock(content,'裝備',details.cgear||details.gear);
  if(!Object.keys(details).some(key=>key!=='portrait_path'&&key!=='is_test_character')){
   content.appendChild(element('p','muted','尚未綁定角色資料。'));
  }
  if(!dialog.open)dialog.showModal();
  if(details.portrait_path&&db){
   try{
    const {data,error}=await db.storage.from('character-images').createSignedUrl(details.portrait_path,1800);
    if(error)throw error;
    if(dialog.dataset.requestId!==currentRequest)return;
    if(data?.signedUrl){
     const image=element('img','character-detail-image');
     image.alt=characterName+'的角色圖片';
     image.src=data.signedUrl;
     portrait.replaceChildren(image);
    }else{
     emptyImage.textContent='角色圖片目前無法載入';
    }
   }catch(error){
    if(dialog.dataset.requestId===currentRequest){
     emptyImage.textContent='角色圖片載入失敗';
     emptyImage.title=error?.message||String(error);
    }
    console.error('[INFINITE REALM] character portrait load failed',error);
   }
  }
 };
})();
