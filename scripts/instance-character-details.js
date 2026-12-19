(function(){
 let windowSequence=0;
 let highestZIndex=1000;

 function makeElement(tag,className,text){
  const element=document.createElement(tag);
  if(className)element.className=className;
  if(text!==undefined)element.textContent=text;
  return element;
 }
 function valueText(value){
  if(value===null||value===undefined||value==='')return '未填寫';
  if(Array.isArray(value))return value.map(item=>typeof item==='object'?JSON.stringify(item):String(item)).join('\n');
  if(typeof value==='object')return Object.entries(value).map(([key,item])=>key+'：'+(typeof item==='object'?JSON.stringify(item):String(item))).join('\n');
  return String(value);
 }
 function addTextBlock(parent,label,value){
  if(value===null||value===undefined||value===''||(Array.isArray(value)&&!value.length)||(typeof value==='object'&&!Array.isArray(value)&&!Object.keys(value).length))return;
  const wrapper=makeElement('div','character-detail-field');
  const heading=makeElement('span','character-detail-label',label);
  const content=makeElement('span','character-detail-value',valueText(value));
  wrapper.append(heading,content);
  parent.appendChild(wrapper);
 }
 function buildDetailsContent(container,playerName,data){
  const character=data&&typeof data==='object'?data:{};
  const name=character.cname||character.name||character.character_name||'未命名角色';
  const layout=makeElement('div','character-detail-layout');
  const portrait=makeElement('div','character-detail-portrait','尚無角色圖片');
  const imagePath=character.portrait_path;
  if(imagePath){
   const status=makeElement('span','character-detail-image-status','正在載入角色圖片…');
   portrait.replaceChildren(status);
   window.loadInstanceCharacterPortrait(imagePath).then(url=>{
    if(!portrait.isConnected)return;
    const image=makeElement('img');
    image.src=url;
    image.alt=name+'的角色圖片';
    image.addEventListener('error',()=>{
     if(portrait.isConnected)portrait.textContent='角色圖片載入失敗';
    },{once:true});
    portrait.replaceChildren(image);
   }).catch(error=>{
    console.error('角色圖片載入失敗：',error);
    if(portrait.isConnected)portrait.textContent='角色圖片載入失敗';
   });
  }
  const details=makeElement('div','character-detail-sections');
  const identity=makeElement('section','character-detail-section');
  identity.appendChild(makeElement('h3','','角色基本資料'));
  addTextBlock(identity,'玩家',playerName||'未設定暱稱');
  addTextBlock(identity,'角色名稱',name);
  if(character.is_test_character)identity.appendChild(makeElement('span','tag test','臨時測試角色'));
  [
   ['稱號',character.ctitle||character.title],
   ['種族／血統',character.crace||character.race],
   ['職業',character.cclass||character.class],
   ['性別／年齡',[character.cgender||character.gender,character.cage||character.age].filter(Boolean).join('／')],
   ['出身／所屬勢力',character.corigin||character.origin]
  ].forEach(([label,value])=>addTextBlock(identity,label,value));
  details.appendChild(identity);

  const attributes=character.attributes&&typeof character.attributes==='object'?character.attributes:{};
  const attributeEntries=Object.entries(attributes);
  const stats=character.derived_stats&&typeof character.derived_stats==='object'?character.derived_stats:{};
  if(attributeEntries.length||Object.keys(stats).length){
   const statsSection=makeElement('section','character-detail-section');
   statsSection.appendChild(makeElement('h3','','屬性與數值'));
   const grid=makeElement('div','character-detail-stats');
   attributeEntries.forEach(([key,value])=>{
    const displayValue=value&&typeof value==='object'?value.value??value.total??'未填寫':value;
    addTextBlock(grid,key,displayValue);
   });
   Object.entries(stats).forEach(([key,value])=>{
    const displayValue=value&&typeof value==='object'?value.value??value.total??'未填寫':value;
    addTextBlock(grid,key,displayValue);
   });
   statsSection.appendChild(grid);
   details.appendChild(statsSection);
  }

  addTextBlock(details,'外貌與性格',character.cappearance||character.appearance);
  addTextBlock(details,'角色背景',character.cbackground||character.background||character.description);
  addTextBlock(details,'已學會的技能',character.known_skills||character.skills||character.cskills);
  addTextBlock(details,'已學會的法術',character.known_spells||character.spells);
  addTextBlock(details,'被動能力與特性',character.known_passives||character.passives);
  addTextBlock(details,'裝備',character.cgear||character.gear);
  addTextBlock(details,'補充資料',character.notes||character.personality);
  if(!Object.keys(character).some(key=>key!=='portrait_path'&&key!=='is_test_character')){
   details.appendChild(makeElement('p','muted','尚未綁定角色資料。'));
  }

  layout.append(portrait,details);
  container.replaceChildren(layout);
 }
 function getViewport(){
  return {
   width:Math.max(1,document.documentElement.clientWidth),
   height:Math.max(1,document.documentElement.clientHeight)
  };
 }
 function constrainPosition(panel,left,top){
  const viewport=getViewport(),rect=panel.getBoundingClientRect();
  panel.style.left=Math.max(0,Math.min(left,viewport.width-rect.width))+'px';
  panel.style.top=Math.max(0,Math.min(top,viewport.height-rect.height))+'px';
 }
 function attachWindowInteractions(panel,header){
  let interaction=null;
  const finish=event=>{
   if(interaction&&event.pointerId===interaction.pointerId){
    interaction=null;
    if(event.currentTarget.hasPointerCapture?.(event.pointerId))event.currentTarget.releasePointerCapture(event.pointerId);
   }
  };
  const start=(event,mode,edge)=>{
   if(event.button!==0)return;
   event.preventDefault();
   event.stopPropagation();
   panel.style.zIndex=String(++highestZIndex);
   const rect=panel.getBoundingClientRect();
   interaction={mode,edge,pointerId:event.pointerId,startX:event.clientX,startY:event.clientY,left:rect.left,top:rect.top,width:rect.width,height:rect.height};
   event.currentTarget.setPointerCapture(event.pointerId);
  };
  header.addEventListener('pointerdown',event=>{
   if(event.target.closest('button'))return;
   start(event,'drag','');
  });
  panel.querySelectorAll('.character-detail-resize-handle').forEach(handle=>{
   handle.addEventListener('pointerdown',event=>start(event,'resize',handle.dataset.edge));
  });
  panel.addEventListener('pointermove',event=>{
   if(!interaction||event.pointerId!==interaction.pointerId)return;
   const deltaX=event.clientX-interaction.startX,deltaY=event.clientY-interaction.startY;
   const viewport=getViewport();
   if(interaction.mode==='drag'){
    constrainPosition(panel,interaction.left+deltaX,interaction.top+deltaY);
    return;
   }
   const minWidth=Math.min(360,viewport.width-12),minHeight=Math.min(300,viewport.height-12);
   const right=interaction.left+interaction.width,bottom=interaction.top+interaction.height;
   let left=interaction.left,top=interaction.top,width=interaction.width,height=interaction.height;
   if(interaction.edge.includes('e'))width=Math.max(minWidth,Math.min(viewport.width-interaction.left,interaction.width+deltaX));
   if(interaction.edge.includes('s'))height=Math.max(minHeight,Math.min(viewport.height-interaction.top,interaction.height+deltaY));
   if(interaction.edge.includes('w')){
    left=Math.max(0,Math.min(right-minWidth,interaction.left+deltaX));
    width=right-left;
   }
   if(interaction.edge.includes('n')){
    top=Math.max(0,Math.min(bottom-minHeight,interaction.top+deltaY));
    height=bottom-top;
   }
   panel.style.left=left+'px';
   panel.style.top=top+'px';
   panel.style.width=width+'px';
   panel.style.height=height+'px';
  });
  panel.addEventListener('pointerup',finish);
  panel.addEventListener('pointercancel',finish);
  panel.addEventListener('pointerdown',()=>{panel.style.zIndex=String(++highestZIndex);});
 }
 function createFloatingWindow(playerName,data){
  const id=++windowSequence;
  const panel=makeElement('section','character-detail-window');
  panel.setAttribute('role','dialog');
  panel.setAttribute('aria-modal','false');
  panel.setAttribute('aria-labelledby','character-detail-title-'+id);
  const header=makeElement('header','character-detail-window-header');
  const title=makeElement('h2','','角色資料｜'+(playerName||'未設定暱稱'));
  title.id='character-detail-title-'+id;
  const close=makeElement('button','secondary character-detail-close','關閉');
  close.type='button';
  close.setAttribute('aria-label','關閉角色資料視窗');
  close.addEventListener('click',()=>panel.remove());
  header.append(title,close);
  const content=makeElement('div','character-detail-window-content');
  buildDetailsContent(content,playerName,data);
  panel.append(header,content);
  ['n','s','e','w','ne','nw','se','sw'].forEach(edge=>{
   const handle=makeElement('div','character-detail-resize-handle');
   handle.dataset.edge=edge;
   handle.setAttribute('aria-hidden','true');
   panel.appendChild(handle);
  });
  document.body.appendChild(panel);
  const viewport=getViewport();
  const width=Math.min(720,viewport.width-24);
  const height=Math.min(560,viewport.height-24);
  const offset=(id-1)%6;
  panel.style.width=Math.max(Math.min(300,viewport.width-12),width)+'px';
  panel.style.height=Math.max(Math.min(300,viewport.height-12),height)+'px';
  panel.style.left=Math.max(0,Math.min(28+offset*28,viewport.width-panel.offsetWidth))+'px';
  panel.style.top=Math.max(0,Math.min(76+offset*24,viewport.height-panel.offsetHeight))+'px';
  panel.style.zIndex=String(++highestZIndex);
  attachWindowInteractions(panel,header);
  close.focus({preventScroll:true});
  return panel;
 }

 window.openInstanceCharacterDetails=function({db,playerName,characterData}={}){
  if(!db)throw new Error('角色資料資料庫連線尚未載入。');
  if(typeof window.loadInstanceCharacterPortrait!=='function')throw new Error('角色圖片載入功能尚未載入。');
  return createFloatingWindow(playerName,characterData);
 };
})();
