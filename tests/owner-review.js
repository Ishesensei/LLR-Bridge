// Copyright (c) 2026 ishesensei. Personal use only. See LICENSE.
const assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm"),crypto=require("node:crypto");
const src=fs.readFileSync("bridge/LLR_Remote_Bridge.js","utf8");
const now=Date.now(),agent="Agy-UnitTest22",script="HiveMind";
const state={agents:{},locks:{},board:{rows:{T1:{lead:agent,state:"working",goal:"Maintenance"}}}};
let text="1",choose,backup,writes=0,focused=true,cards=0;
const ctx={java:{lang:{System:{currentTimeMillis:Date.now}},util:{UUID:{randomUUID:crypto.randomUUID}}},
 LL:{getScriptByName:name=>({getId:()=>1,getName:()=>name,getText:()=>name==="AgentGuide"?"Guide":text,getPath:()=>"/OrbTheme/Core"})}};
vm.runInNewContext(src.slice(0,src.indexOf("function ctx()")),ctx);
const hm={leave:()=>({ok:true}),get:()=>state,join:()=>{state.agents[agent]={sessionOpen:true,status:"working"};return {ok:true}},
 inbox:()=>({ok:true,messages:[]}),focus:()=>({}),report:()=>{},touch:()=>({ok:true}),
 claim:p=>state.locks[p.script]={ok:true,agent,expiresAt:now+300000},pull:()=>({ok:true,text,rev:1}),
 release:p=>{delete state.locks[p.script];return {ok:true}},
 push:p=>{assert.equal(p.script,script);assert.equal(p.baseRev,1);writes++;text=p.text;return {ok:true}}};
const ui={hash:s=>crypto.createHash("sha256").update(s).digest("hex"),busy:()=>false,
 live:()=>true,focused:()=>focused,pin:(id,msg,cb)=>{cards++;choose=cb},backup:(n,p,t)=>backup=t,clear:()=>{},note:()=>{}};
const gate=ctx.agentGate(null,ui),headers={"x-agent":agent};
function call(action,p={}){return gate.request(hm,headers,{action,...p},now)}
const join=call("join",{role:"Review"});
headers["x-session"]=join.session;
call("ack",{rules:join.rules,code:join.code});
const submit=(candidate,params={})=>call("propose",{script,summary:"Fix",task:"T1",base:ui.hash(text),text:candidate,...params});
for(const name of ["Demo","LLR-Remote_Bridge","AgentGuide","Re_DynamicIsland","__View","hivemind"])
    assert.throws(()=>submit("2",{script:name}),e=>e.status===403);
for(const action of ["offer","push","claim","allow"])
    assert.throws(()=>call(action,{script}),e=>e.status===403);
assert.throws(()=>submit("2",{base:"stale"}),e=>e.status===409);
assert.throws(()=>submit("2",{task:"T2"}),e=>e.status===409);
assert.equal(cards,0);
submit("2");choose("later");assert.equal(call("decision").state,"pending");
submit("2");assert.equal(cards,1);
assert.throws(()=>submit("3"),e=>e.status===409);
focused=false;choose("allow");focused=true;
choose("deny");choose("allow");assert.equal(submit("2").state,"denied");
assert.equal(cards,1);
submit("3");text="5";choose("allow");assert.equal(call("decision").state,"stale");
submit("4");state.board.hold=true;choose("allow");state.board.hold=false;
assert.equal(call("decision").state,"stale");
submit("6");state.locks.HiveMind={agent:"other"};choose("allow");delete state.locks.HiveMind;
assert.equal(writes,0);
submit("7");choose("later");choose("allow");choose("allow");
assert.equal(call("decision").state,"installed");assert.equal(backup,"5");assert.equal(writes,1);
assert.equal(text,"7");assert.deepEqual(state.locks,{});
submit("8");call("leave");choose("allow");assert.equal(writes,1);
console.log("HiveMind approval checks passed");

// Exercise the actual prompt, including reopening from the Island without a second automatic prompt.
const props=new Map(),delays=[],buttons=[],decisions=[];
const window={getDecorView:()=>({hasWindowFocus:()=>true}),addFlags:()=>{}};
const activity={isFinishing:()=>false,getWindow:()=>window,getResources:()=>({getDisplayMetrics:()=>({density:2,heightPixels:1500})}),
 getSystemService:()=>({isInteractive:()=>true,isKeyguardLocked:()=>false})};
const channel={isOpen:()=>true};
props.set(ctx.KEY,channel);
props.put=props.set;props.remove=props.delete;
class View{
 setText(t){this.title=t} setEnabled(b){this.enabled=b} isEnabled(){return this.enabled!==false}
 setFilterTouchesWhenObscured(b){assert(b)} setOnClickListener(cb){this.tap=cb.onClick;buttons.push(this)}
 setOrientation(){} setPadding(){} addView(){} setTextSize(){} setTextIsSelectable(){}
}
View.LayoutParams=function(){};
function Listener(obj){return obj}
class Builder{
 setTitle(t){assert.equal(t,"Update HiveMind?")} setView(){return this}
 create(){return this} getWindow(){return window} show(){}
 dismiss(){this.close.onDismiss()} setOnDismissListener(fn){this.close=fn}
}
Object.assign(ctx,{props,toast:()=>{},getActiveScreen:()=>({getContext:()=>activity}),
 later:(fn,ms)=>delays.push(fn),android:{widget:{TextView:View,LinearLayout:View,ScrollView:View,Button:View},
 app:{AlertDialog:{Builder}},view:{View:{OnClickListener:Listener}},content:{DialogInterface:{OnDismissListener:Listener}}}});
const phone=ctx.islandDraftUI(channel);
phone.pin("review","summary",d=>decisions.push(d),"old","new","hash");
delays.shift()();
assert.deepEqual(buttons.map(b=>b.title),["Allow","Deny","Choose later"]);
buttons[0].tap();assert.deepEqual(decisions,[]);
delays.shift()();buttons[2].tap();assert.deepEqual(decisions,["later"]);
assert.equal(delays.length,0);
props.get("orbIslandPendingRelease").open();delays.shift()();buttons[3].tap();
assert.deepEqual(decisions,["later","allow"]);
phone.clear("review");assert(!phone.busy());
console.log("Phone decision dialog checks passed");
