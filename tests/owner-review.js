// Copyright (c) 2026 ishesensei. Personal use only. See LICENSE.
const assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm"),crypto=require("node:crypto");
const src=fs.readFileSync("bridge/LLR_Remote_Bridge.js","utf8");
const now=Date.now(),agent="Agy-UnitTest22";
const state={agents:{},locks:{},board:{rows:{T1:{lead:agent,state:"working",goal:"Demo"}}}};
let text="1",choose,backup,writes=0;
const ctx={java:{lang:{System:{currentTimeMillis:Date.now}},util:{UUID:{randomUUID:crypto.randomUUID}}},
 LL:{getScriptByName:name=>({getName:()=>name,getText:()=>name==="AgentGuide"?"Guide":text,getPath:()=>"/OrbTheme"})}};
vm.runInNewContext(src.slice(0,src.indexOf("function ctx()")),ctx);
const hm={leave:()=>({ok:true}),get:()=>state,join:()=>{state.agents[agent]={sessionOpen:true,status:"working"};return {ok:true}},
 inbox:()=>({ok:true,messages:[]}),focus:()=>({}),report:()=>{},touch:()=>({ok:true}),
 claim:()=>state.locks.Demo={ok:true,agent,expiresAt:now+300000},pull:()=>({ok:true,text,rev:1}),
 release:()=>{delete state.locks.Demo;return {ok:true}},
 push:p=>{writes++;text=p.text;delete state.locks.Demo;return {ok:true}}};
const ui={hash:s=>crypto.createHash("sha256").update(s).digest("hex"),busy:()=>false,
 live:()=>true,focused:()=>true,pin:(id,msg,cb)=>choose=cb,backup:(n,p,t)=>backup=t,clear:()=>{},note:()=>{}};
const gate=ctx.agentGate(null,ui),headers={"x-agent":agent};
function call(action,p={}){return gate.request(hm,headers,{action,...p},now)}
const join=call("join",{role:"Review"});
headers["x-session"]=join.session;
call("ack",{rules:join.rules,code:join.code});
const offer=(summary,script="Demo")=>call("offer",{script,summary,task:"T1",base:ui.hash(text),text:"2"});
assert.throws(()=>offer("protected","HiveMind"),e=>e.status===403);
offer("one");choose("ignore");assert.equal(call("decision").state,"pending");
choose("deny");assert.equal(call("decision").state,"denied");
offer("two");choose("discard");assert.equal(call("decision").state,"discarded");
offer("three");text="3";choose("allow");assert.equal(call("decision").state,"stale");
assert.equal(writes,0);
offer("four");choose("allow");choose("allow");
assert.equal(call("decision").state,"installed");assert.equal(backup,"3");assert.equal(writes,1);
console.log("Owner review gate checks passed");
