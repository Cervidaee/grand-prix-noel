(() => {
  "use strict";
  const PARTICIPANTS = ["Mathieu","Maëlle","Florian","Axel","Fanny","Didier","Marine","François","Milan","Brice","Énora","Céline","Renald"];
  const $ = id => document.getElementById(id);
  const state = { db:null, accessCode:"", adminCode:"", data:null, course:1, recapCourse:1, admin:false };
  const namesOptions = placeholder => `<option value="">${placeholder}</option>` + PARTICIPANTS.map(n=>`<option value="${esc(n)}">${esc(n)}</option>`).join("");
  function esc(s){return String(s??"").replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));}
  function toast(msg){const t=$("toast");t.textContent=msg;t.classList.add("show");setTimeout(()=>t.classList.remove("show"),2600);}
  function configReady(){const c=window.GP_CONFIG||{};return c.SUPABASE_URL&&c.SUPABASE_ANON_KEY&&!c.SUPABASE_URL.includes("TON-PROJET")&&!c.SUPABASE_ANON_KEY.includes("COLLE_TA");}
  function setup(){
    $("bettor").innerHTML=namesOptions("Sélectionner ton prénom");
    ["first","second","third","result-1-first","result-1-second","result-1-third","result-2-first","result-2-second","result-2-third"].forEach(id=>$(id).innerHTML=namesOptions("Choisir un pilote"));
    $("roster").innerHTML=PARTICIPANTS.map((n,i)=>`<div class="roster-item"><span>${["🏎️","🎄","🏁","⭐"][i%4]}</span>${esc(n)}</div>`).join("");
    if(!configReady()){$("setup-message").textContent="Le site attend encore la configuration Supabase. Consulte le README fourni avec le projet.";return;}
    state.db=window.supabase.createClient(window.GP_CONFIG.SUPABASE_URL,window.GP_CONFIG.SUPABASE_ANON_KEY);
    const saved=localStorage.getItem("gp_noel_access");
    if(saved){$("access-code").value=saved;connect(saved);}
  }
  async function rpc(name,args){
    const {data,error}=await state.db.rpc(name,args);
    if(error)throw error;
    return data;
  }
  async function connect(code){
    $("setup-message").textContent="Connexion…";
    try{
      const data=await rpc("gp_get_state",{p_access_code:code});
      state.accessCode=code;state.data=data;localStorage.setItem("gp_noel_access",code);
      $("setup-panel").hidden=true;$("app-panel").hidden=false;
      $("connection-status").textContent="Données synchronisées";
      renderAll();
      if(state.channel)state.db.removeChannel(state.channel);
      state.channel=state.db.channel("gp-noel-live").on("postgres_changes",{event:"*",schema:"public",table:"gp_state"},()=>refresh(false)).subscribe();
    }catch(e){$("setup-message").textContent=errorMessage(e);localStorage.removeItem("gp_noel_access");}
  }
  function errorMessage(e){return e?.message||"Une erreur est survenue. Vérifie le code et la configuration.";}
  async function refresh(show=true){
    try{state.data=await rpc("gp_get_state",{p_access_code:state.accessCode});renderAll();if(show)toast("Données actualisées");}
    catch(e){$("connection-status").textContent="Synchronisation impossible";if(show)toast(errorMessage(e));}
  }
  function courseLocked(c){return !!state.data?.locked?.[String(c)];}
  function courseResult(c){return state.data?.results?.[String(c)]||null;}
  function predictions(c){return (state.data?.predictions||[]).filter(p=>Number(p.course)===Number(c));}
  function renderAll(){
    $("stat-predictions").textContent=(state.data?.predictions||[]).length;
    renderRecap();renderLeaderboard();renderAdminState();
    loadOwnPrediction();
  }
  function loadOwnPrediction(){
    const who=$("bettor").value;
    if(!who)return;
    const p=predictions(state.course).find(x=>x.participant===who);
    if(p){$("first").value=p.first;$("second").value=p.second;$("third").value=p.third;}
    else{$("first").value="";$("second").value="";$("third").value="";}
    $("prediction-status").textContent=courseLocked(state.course)?"Cette course est verrouillée.":p?"Ton pronostic est enregistré. Tu peux encore le modifier.":"Aucun pronostic enregistré pour cette course.";
    $("save-prediction").disabled=courseLocked(state.course);
    $("save-prediction").style.opacity=courseLocked(state.course)?".5":"1";
  }
  function renderRecap(){
    const c=state.recapCourse,items=predictions(c);
    $("recap-list").innerHTML=items.length?items.slice().sort((a,b)=>PARTICIPANTS.indexOf(a.participant)-PARTICIPANTS.indexOf(b.participant)).map(p=>`<div class="prediction-card"><div class="prediction-head"><span>${esc(p.participant)}</span><span class="rank-detail">${courseLocked(c)?"🔒 Verrouillé":"Pronostic enregistré"}</span></div><div class="prediction-podium"><span>🥇 ${esc(p.first)}</span><span>🥈 ${esc(p.second)}</span><span>🥉 ${esc(p.third)}</span></div></div>`).join(""):'<div class="empty">Pas encore de pronostic pour cette course.</div>';
  }
  function scoreFor(p,result){
    if(!result)return 0;
    let score=0;
    ["first","second","third"].forEach((pos,i)=>{if(p[pos]===result[pos])score+=10;else if([result.first,result.second,result.third].includes(p[pos]))score+=3;});
    return score;
  }
  function renderLeaderboard(){
    const scores=PARTICIPANTS.map(name=>{
      let points=0,exact=0,submitted=0;
      [1,2].forEach(c=>{const p=predictions(c).find(x=>x.participant===name);if(p){submitted++;const r=courseResult(c);if(r){points+=scoreFor(p,r);["first","second","third"].forEach(k=>{if(p[k]===r[k])exact++;});}}});
      return {name,points,exact,submitted};
    }).sort((a,b)=>b.points-a.points||b.exact-a.exact||a.name.localeCompare(b.name,"fr"));
    $("leaderboard").innerHTML=scores.map((s,i)=>`<div class="rank-row"><div class="rank-medal">${["🥇","🥈","🥉"][i]||"🏁"}</div><div><div class="rank-name">${esc(s.name)}</div><div class="rank-detail">${s.submitted}/2 courses pronostiquées · ${s.exact} position(s) exacte(s)</div></div><div class="rank-score">${s.points} pts</div></div>`).join("");
  }
  function renderAdminState(){
    [1,2].forEach(c=>{
      const r=courseResult(c);
      ["first","second","third"].forEach(k=>{const el=$(`result-${c}-${k}`);if(r)el.value=r[k];});
      $(`admin-status-${c}`).textContent=courseLocked(c)?"🔒 Course verrouillée.":r?"Résultat enregistré, course encore ouverte.":"Aucun résultat enregistré.";
    });
  }
  function distinct(a,b,c){return a&&b&&c&&new Set([a,b,c]).size===3;}
  async function savePrediction(){
    const participant=$("bettor").value,first=$("first").value,second=$("second").value,third=$("third").value;
    if(!participant){$("prediction-status").textContent="Sélectionne ton prénom.";return;}
    if(!distinct(first,second,third)){$("prediction-status").textContent="Choisis trois pilotes différents, dans l'ordre.";return;}
    if(courseLocked(state.course)){$("prediction-status").textContent="Cette course est verrouillée.";return;}
    $("save-prediction").disabled=true;
    try{
      await rpc("gp_save_prediction",{p_access_code:state.accessCode,p_participant:participant,p_course:state.course,p_first:first,p_second:second,p_third:third});
      await refresh(false);$("prediction-status").textContent="✅ Ton pronostic est bien enregistré !";toast("Pronostic synchronisé");
    }catch(e){$("prediction-status").textContent=errorMessage(e);}
    finally{$("save-prediction").disabled=courseLocked(state.course);}
  }
  async function adminLogin(){
    const code=$("admin-code").value.trim();
    try{await rpc("gp_admin_check",{p_access_code:state.accessCode,p_admin_code:code});state.admin=true;$("admin-login").hidden=true;$("admin-tools").hidden=false;state.adminCode=code;renderAdminState();$("admin-message").textContent="";toast("Mode organisateur activé");}
    catch(e){$("admin-message").textContent="Code administrateur incorrect.";}
  }
  async function saveResult(c){
    const first=$(`result-${c}-first`).value,second=$(`result-${c}-second`).value,third=$(`result-${c}-third`).value;
    if(!distinct(first,second,third)){ $(`admin-status-${c}`).textContent="Choisis trois pilotes différents.";return;}
    try{await rpc("gp_set_result",{p_access_code:state.accessCode,p_admin_code:state.adminCode,p_course:c,p_first:first,p_second:second,p_third:third});await refresh(false);toast(`Résultat de la course ${c} enregistré`);}
    catch(e){$(`admin-status-${c}`).textContent=errorMessage(e);}
  }
  async function lockCourse(c){
    if(!confirm(`Verrouiller définitivement la course ${c} ? Les participants ne pourront plus modifier leurs pronostics.`))return;
    try{await rpc("gp_lock_course",{p_access_code:state.accessCode,p_admin_code:state.adminCode,p_course:c});await refresh(false);toast(`Course ${c} verrouillée`);}
    catch(e){$(`admin-status-${c}`).textContent=errorMessage(e);}
  }
  $("access-form").addEventListener("submit",e=>{e.preventDefault();if(!state.db){$("setup-message").textContent="Configuration Supabase manquante. Voir le README.";return;}connect($("access-code").value.trim());});
  $("bettor").addEventListener("change",loadOwnPrediction);
  $("save-prediction").addEventListener("click",savePrediction);
  $("refresh-btn").addEventListener("click",()=>refresh(true));
  document.querySelectorAll(".tab").forEach(btn=>btn.addEventListener("click",()=>{document.querySelectorAll(".tab").forEach(b=>b.classList.toggle("active",b===btn));document.querySelectorAll(".tab-content").forEach(s=>s.hidden=s.id!=="tab-"+btn.dataset.tab);if(btn.dataset.tab==="recap")renderRecap();if(btn.dataset.tab==="classement")renderLeaderboard();}));
  document.querySelectorAll(".course-btn:not(.recap-course)").forEach(btn=>btn.addEventListener("click",()=>{state.course=Number(btn.dataset.course);document.querySelectorAll(".course-btn:not(.recap-course)").forEach(b=>b.classList.toggle("active",b===btn));loadOwnPrediction();}));
  document.querySelectorAll(".recap-course").forEach(btn=>btn.addEventListener("click",()=>{state.recapCourse=Number(btn.dataset.course);document.querySelectorAll(".recap-course").forEach(b=>b.classList.toggle("active",b===btn));renderRecap();}));
  $("admin-enter").addEventListener("click",adminLogin);
  $("admin-logout").addEventListener("click",()=>{state.admin=false;state.adminCode="";$("admin-code").value="";$("admin-login").hidden=false;$("admin-tools").hidden=true;});
  document.querySelectorAll(".save-result").forEach(b=>b.addEventListener("click",()=>saveResult(Number(b.dataset.course))));
  document.querySelectorAll(".lock-course").forEach(b=>b.addEventListener("click",()=>lockCourse(Number(b.dataset.course))));
  setup();
})();