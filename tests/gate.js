// Copyright (c) 2026 ishesensei. Personal use only. See https://github.com/ishesensei/llr-bridge/blob/main/LICENSE
// Run the actual phone policy in a test harness with a minimal HiveMind and no Android dependencies.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const crypto = require("node:crypto");
const source = fs.readFileSync("bridge/LLR_Remote_Bridge.js", "utf8");
const rules = fs.readFileSync("AGENTS.md", "utf8").replace(/\r\n/g,"\n");
const scripts = {AgentGuide:"Live guide", Demo:"1+1", Other:"1"};
const context = {
    java:{lang:{System:{currentTimeMillis:Date.now}},util:{UUID:{randomUUID:crypto.randomUUID}}},
    LL:{
        getScriptByName:n => n in scripts ? {getName:()=>n,getText:()=>scripts[n]} : null,
        getAllScriptMatching:()=>({getLength:()=>1,getAt:()=>({getName:()=>"Demo",getPath:()=>"/OrbTheme"})})
    }
};
vm.runInNewContext(source.slice(0,source.indexOf("function ctx()")),context);
const gate = context.agentGate();
let now = Date.now();
const state = {agents:{},locks:{},logs:[1,2,3,4,5,6]};
let touched = 0, writes = 0;
const hm = {
    get:()=>state,
    join:({agent})=>{
        state.agents[agent]={sessionOpen:true,status:"online",token:"private",lastAt:now};
        return {ok:true,agents:state.agents,token:"private"};
    },
    leave:({agent,summary})=>{
        const locked=Object.values(state.locks).some(lock=>lock.agent===agent);
        Object.assign(state.agents[agent],{sessionOpen:false,status:"ended",lastAt:now,
            lastSummary:(summary||"Stopped by user")+(locked?" (unlocked 1)":"")});
        for (let k in state.locks) if (state.locks[k].agent===agent) delete state.locks[k];
        return {ok:true};
    },
    inbox:()=>({ok:true,messages:[]}),
    focus:()=>({}),
    touch:()=>{touched++;return {ok:true}},
    report:({agent,status,script})=>{state.agents[agent].status=status; if(script) delete state.locks[script]},
    claim:({script,agent})=>state.locks[script]={ok:true,agent,expiresAt:now+300000},
    pull:({script})=>({ok:true,text:scripts[script],rev:1}),
    push:({script,text})=>{writes++; scripts[script]=text;return {ok:true}},
    revs:()=>({undo:[{id:"x",script:"Demo"}],redo:[]})
};
const h={"x-agent":"Agy-CedarPuff41"};
function call(action,p={},headers=h) {return gate.request(hm,headers,{action,...p},now)}
function denied(status, fn) {assert.throws(fn,e=>e.status===status)}
function join(headers=h) {
    const r=call("join",{role:"Test"},headers);
    assert.equal(r.rules,rules);
    assert.equal(r.guide,scripts.AgentGuide);
    assert.equal(r.token,undefined);
    assert.equal(r.agents,undefined);
    headers["x-session"]=r.session;
    return {rules,code:r.code};
}
denied(503,()=>gate.request(null,h,{action:"join"},now));
denied(403,()=>call("join",{role:"Test"},{"x-agent":"Claude"}));
for (let op of ["logs","status","list","touch","pull","push","claim","shot","var","ack"]) denied(403,()=>call(op));
const ack=join();
denied(409,()=>join());
denied(403,()=>call("logs"));
denied(403,()=>call("ack",{...ack,rules:"outdated"}));
denied(403,()=>call("ack",{...ack,code:"wrong"}));
call("ack",ack);
assert.equal(state.agents[h["x-agent"]].status,"working");
denied(403,()=>call("ack",ack));
denied(403,()=>call("logs",{}, {...h,"x-session":"wrong"}));
denied(403,()=>call("logs",{}, {...h,"x-agent":"Agy-Other89"}));
assert.equal(call("logs").length,5);
assert.ok(touched);
for (let op of ["eval","run","runscript","clearLogs","report","patch"]) denied(403,()=>call(op));
for (let script of ["HiveMind","AgentGuide","__View","LLR-Remote_Bridge","Re_DynamicIsland"])
    denied(403,()=>call("claim",{script,task:"overwrite"}));
denied(403,()=>call("var",{name:"OrbHiveMind"}));
denied(403,()=>call("pull",{script:"LLR_Remote_Bridge"}));
const edit={script:"Demo",task:"edit",text:"2+2"};
denied(400,()=>call("push",{...edit,force:true}));
denied(400,()=>call("push",{...edit,agent:"Other"}));
denied(409,()=>call("push",edit));
denied(409,()=>call("undo",{steps:1}));
call("claim",edit);
const h2={"x-agent":"Agy-MintMoth13"};
call("ack",join(h2),h2);
denied(409,()=>call("claim",edit,h2));
denied(409,()=>call("release",edit,h2));
denied(409,()=>call("push",edit));
call("pull",edit);
scripts.Demo="new text";
denied(409,()=>call("push",edit));
call("pull",edit);
for (const text of ["(","Thread.sleep(1)","Toast.makeText()","p.setColor(0xFF123456)"])
    denied(400,()=>call("push",{...edit,text}));
assert.equal(writes,0);
call("push",edit);
assert.equal(writes,1);
denied(409,()=>call("push",edit));
call("leave");
denied(403,()=>call("status"));
call("ack",join());
denied(403,()=>call("logs",{},{...h,"x-session":h2["x-session"]}));
state.agents[h["x-agent"]].status="ended";
denied(403,()=>call("logs"));
scripts.AgentGuide="updated";
denied(403,()=>call("logs",{},h2));
now+=300001;
denied(403,()=>call("logs"));
call("ack",join());
now+=300001;
denied(403,()=>call("status"));
assert.equal(state.agents[h["x-agent"]].sessionOpen,false);
console.log("Gate tests passed");

// The persistent record stores a verifier only. A replacement listener owns no old claims.
const pending = {};
const store = {
    read:()=>JSON.parse(JSON.stringify(pending)),
    write:records=>{for (const key in pending) delete pending[key];Object.assign(pending,JSON.parse(JSON.stringify(records)))},
    hash:value=>crypto.createHash('sha256').update(value).digest('hex')
};
let listener = context.agentGate(store);
const identity={"x-agent":"Agy-RiverBat12"};
function invoke(action,params={},headers=identity){return listener.request(hm,headers,{action,...params},now)}
function start(){
    const info=invoke("join",{role:"resume test"});
    identity["x-session"]=info.session;
    invoke("ack",{rules,code:info.code});
}
start();
invoke("claim",edit);
assert(!JSON.stringify(pending).includes(identity["x-session"]));
listener=context.agentGate(store);
listener.sweep(hm,now);
assert.equal(state.agents[identity["x-agent"]].sessionOpen,false);
assert(!state.locks.Demo);
denied(403,()=>invoke("resume",{}, {...identity,"x-session":"wrong"}));
denied(409,()=>invoke("logs"));
const resumed=invoke("resume");
denied(403,()=>invoke("logs"));
identity["x-session"]=resumed.session;
denied(403,()=>invoke("logs"));
invoke("ack",{rules,code:resumed.code});
assert.equal(invoke("logs").length,5);
denied(409,()=>invoke("push",edit));
listener=context.agentGate(store);
listener.sweep(hm,now);
now+=300001;
listener.sweep(hm,now);
assert.deepEqual(Object.keys(pending),[]);
assert.equal(state.agents[identity["x-agent"]].sessionOpen,false);
denied(403,()=>invoke("resume"));
start();
hm.leave({agent:identity["x-agent"]});
listener=context.agentGate(store);
listener.sweep(hm,now);
denied(403,()=>invoke("resume"));
start();
invoke("claim",edit);
now+=300001;
listener.sweep(hm,now);
assert.equal(state.agents[identity["x-agent"]].sessionOpen,false);
assert(!state.locks.Demo);
assert.deepEqual(Object.keys(pending),[]);
console.log("Recovery, abandoned clients and stop tests passed");
