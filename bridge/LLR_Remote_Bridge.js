// Copyright (c) 2026 ishesensei. Personal use only. See https://github.com/ishesensei/llr-bridge/blob/main/LICENSE
// ===== LLR <-> AI live bridge  v4.1 =====
// @version 4.2.0
// Create this as a script in Lightning Launcher Revival (LLR).
// Run once  -> starts the bridge.   Run again -> stops it.
//
// Design: NO background threads (LLR stops script code running on them).
// Everything runs on LLR's main (UI) thread through a short timer:
// every ~150 ms it checks, without waiting, whether a request arrived.
// If yes it reads it, processes the request, and replies.
//
// SECURITY: anyone on your network who knows the token can join and change launcher scripts.
// Set your own long random TOKEN below, and stop the bridge when you're not using it.

var PORT    = 8765;
var TOKEN   = "CHANGE_ME_TO_A_LONG_RANDOM_STRING";
var KEY     = "llr.claude.bridge";
var TICK_MS = 150;

// Embedded by tools/sync_bridge.py. No network fetch or mutable policy URL.
var RULES = "# LLR Bridge v4 \u2014 mandatory for every client and every task\n\nRead this entire file before accessing the project, even for one log entry.\nDo not use raw HTTP, older clients, direct JavaScript or another agent's session.\nNever print, commit, forward or log credentials, session files or configured bridge scripts.\n\n1. If the phone is not configured, follow onboarding below. Only connectivity checks are allowed before joining.\n2. Pick one unique name per chat in the form Agy-WordWord42 (letters and two random digits).\n   Run `python llr.py hive join Agy-WordWord42 \"short role\"` with your own name and role.\n   Read the complete AGENTS.md and live AgentGuide returned by join. The guide is supplied automatically.\n3. After reviewing both, run the printed `python llr.py hive ack CODE --agent NAME` command.\n   Use the new code from this join only. Review the returned inbox, focus and locks.\n   If instructions conflict, v4 replaces all legacy transport examples in AgentGuide.\n4. Use your name on **every** command via --agent NAME or LLR_AGENT. Check locks and messages.\n   Stop on errors or conflicts. For each edit, claim the script, pull a fresh backup, edit a copy,\n   then push. For a new script, claim and use --path /OrbTheme/Folder. Push releases the claim.\n5. Requests refresh presence. Use `python llr.py hive touch --agent NAME` during long local work.\n   After five idle minutes, rejoin and review again. After a bridge restart, run `hive touch` or\n   your next normal command with the same agent name to resume and review again. Respect a user's\n   stop from the island.\n6. Always run `python llr.py hive leave \"summary\" --agent NAME` on completion or cancellation,\n   including read-only work. This releases claims and removes your presence.\n\nStrictly use ONLY the restricted dialogs below for onboarding \u2014 say NOTHING extra.\n\n## STEP 1 - first reply (if user did NOT already send IP/port/token or \"try connect\", copy EXACTLY):\n```\nAre you completely starting for the first time? (Yes / No)\nIf you already have the bridge running, send phone IP, port, token (or say \"try connect\").\n\n[\u2b07 Download bridge script](https://ishesensei.github.io/LLR-Bridge/bridge.html)\n```\n\n## STEP 1B - Termux setup (ONLY if user answers \"Yes\" to first time, or confirms Termux setup after fail \u2014 copy EXACTLY):\n```\n1. Termux + Ubuntu (run in Termux):\n   pkg update -y && pkg install -y proot-distro git python\n   proot-distro install ubuntu\n   proot-distro login ubuntu\n\n2. Inside Ubuntu, install & log in via browser:\n   - Claude Code: npm i -g @anthropic-ai/claude-code && claude\n   - Antigravity (agy): install & complete browser login URL\n\n3. Make device online (LLR Bridge):\n   - Open: https://ishesensei.github.io/LLR-Bridge/bridge.html\n   - Download/copy the bridge script, paste in a new LLR script, save & run it.\n   - Send phone IP, port, token when running.\n```\n\n## STEP 2 - connect (run ONE command)\n- User sent IP, port, token: `python onboard.py --ip IP --port PORT --token TOKEN`\n- User said \"try connect\" / \"try once\" / \"No\": `python onboard.py --status`\nReport ONLINE only after ping succeeds. On UPDATE_REQUIRED, install the matching v4 bridge.\nOn BAD_TOKEN, ask the owner to check the phone token privately. On OFFLINE, ask them to start\nthe bridge. HiveMind must be running and AgentGuide must be installed. After ONLINE join and\nacknowledge before using list for connection proof. Never fabricate a count or example.\n\n## Commands after acknowledgment\n\nUse `python llr.py` followed by one of these commands. Append `--agent NAME` unless LLR_AGENT is set.\n\n```\nlist\npull SCRIPT BACKUP.js\npush SCRIPT EDITED.js [--path /OrbTheme/Folder]\nshot FILE.jpg [scale]\nvar NAME [VALUE]\nhive status | check | focus | logs [N] | inbox [--all] | touch\nhive say \"message\" [--to NAME] [--script SCRIPT]\nhive notice STAGE COMPONENT CHANGE EVIDENCE NEXT_ACTION\nhive claim SCRIPT \"task\"\nhive release SCRIPT\nhive scan | heal | revs\nhive undo [N] | redo [N] | restore REV_ID\nhive leave \"summary\"\ndraft list | start SCRIPT TASK | inspect ID | sync ID\ndraft review ID [--check PATH] | commit ID HASH\n```\n\nBefore undo, redo or restore, inspect revs and claim every affected script. Release afterward.\nNo --force, eval, run, runscript, unrestricted dispatch or manual reports. Manage the bridge,\nHiveMind, AgentGuide and Re_DynamicIsland directly on the device. Never edit __* generated scripts.\nThe bridge authenticates with the configured token only (no separate key or signing system);\nowner approvals use the expanded Island prompt.\n\n## Theme rules\n\n- Use OrbUI.toast(C, msg), never Toast.makeText.\n- Never block the UI thread with Thread.sleep, join or await.\n- Use Paint.setARGB(a,r,g,b) for high-alpha colors instead of setColor.\n- Keep theme scripts under /OrbTheme. Follow AgentGuide for backups, export parity, reusable\n  components, script markers and syntax checks. Do not change unrelated scripts.\n";

// LLR imports java.util.Date as Date on some phones.
function clockMs() { return Number(java.lang.System.currentTimeMillis()); }

// Keep only a verifier in app-private storage, never a usable session ID.
// A crash can destroy both the socket and its timer before either sees a close.
function recoveryStore() {
    var prefs = LL.getContext().getSharedPreferences("llr_bridge_recovery_v1", 0);
    return {
        read:function () {
            try { return JSON.parse(String(prefs.getString("agents", "{}"))) || {}; }
            catch (e) { return {}; }
        },
        write:function (records) {
            prefs.edit().putString("agents", JSON.stringify(records)).apply();
        },
        hash:function (id) {
            var bytes = new java.lang.String(id).getBytes("UTF-8");
            var hash = java.security.MessageDigest.getInstance("SHA-256").digest(bytes);
            return String(android.util.Base64.encodeToString(hash, 2));
        }
    };
}

function agentGate(storage,ownerUI) {
    // These capabilities exist only for this instance of the listener.
    // Do not use the agent name or HiveMind's public agent records as secrets.
    var sessions = {}, idleMs = 300000;
    var records = storage ? storage.read() : {};
    function refuse(status, message) { throw {status:status, message:message}; }
    function requireOK(result) {
        if (!result || result.ok !== true || result.conflict)
            refuse(409, String((result && result.err) || "HiveMind refused operation"));
        return result;
    }
    function guide() {
        var g = LL.getScriptByName("AgentGuide");
        return g ? String(g.getText()) : "";
    }
    function active(hm, name) {
        var a = hm.get().agents[name];
        return !!(a && a.sessionOpen && a.status !== "ended");
    }
    function save() {
        if (storage) storage.write(records);
    }
    function forget(name) {
        if(pendingReview && pendingReview.agent===name){
            pendingReview.state="expired";ownerUI.clear(pendingReview.id);pendingReview=null;
        }
        delete sessions[name];
        if (records[name]) { delete records[name]; save(); }
    }
    function leave(hm, name, reason) {
        var result = requireOK(hm.leave({agent:name, summary:reason}));
        forget(name);
        return result;
    }
    function sweep(hm, now) {
        if (!hm || !hm.get || !hm.leave) return;
        var agents = null;
        for (var name in sessions) {
            if (now < sessions[name].until) {
                if(pendingReview && pendingReview.agent===name && !active(hm,name))forget(name);
                continue;
            }
            if (active(hm, name)) leave(hm, name, "Session timed out");
            else forget(name);
        }
        // A record without a local session belongs to an earlier listener.
        // Reconcile before accepting work, even if no client ever returns.
        for (var key in records) {
            if (sessions[key]) continue;
            var rec = records[key];
            if (rec.closedAt != null) {
                if (now >= rec.until) forget(key);
                continue;
            }
            if (!agents) agents = hm.get().agents;
            var a = agents[key];
            if (!a || !a.sessionOpen || a.status === "ended") { forget(key); continue; }
            var until = Math.min(now + idleMs, Number(a.lastAt || rec.started) + idleMs);
            if (now >= until) { leave(hm, key, "Disconnected session expired"); continue; }
            requireOK(hm.leave({agent:key, summary:"Bridge disconnected. Claims released."}));
            var ended = hm.get().agents[key];
            if (!ended || ended.sessionOpen || ended.status !== "ended") { forget(key); continue; }
            rec.closedAt = Number(ended.lastAt);
            rec.until = until;
            save();
        }
    }
    function safeScript(name) {
        if (typeof name !== "string" || !name || name !== name.trim() ||
            /[\\/\x00-\x1f]/.test(name) || name in Object.prototype)
            refuse(400, "Invalid script name");
        if (/bridge|^claudesetup$/i.test(name)) refuse(403, "Bridge scripts are device-only");
        var existing = LL.getScriptByName(name);
        if (existing && (String(existing.getName()) !== name ||
            String(existing.getText()).indexOf(TOKEN) !== -1)) refuse(403, "Protected script");
        return existing;
    }
    function editable(name) {
        var existing = safeScript(name);
        if (/^(__|HiveMind$|AgentGuide$|Re_DynamicIsland$)/i.test(name))
            refuse(403, "Generated or policy script is read-only");
        return existing;
    }
    function lock(hm, ag, name, required) {
        var current = hm.get().locks[name], now = clockMs();
        if (current) {
            if (current.agent !== ag) refuse(409, "Another agent holds this claim");
            for (var other in (current.editors || {})) {
                if (other !== ag && current.editors[other].expiresAt > now)
                    refuse(409, "Another agent is editing this script");
            }
        }
        if (required && (!current || !(current.expiresAt > now)))
            refuse(409, "Claim this script before editing");
        return current;
    }
    function validate(text) {
        if (typeof text !== "string" || !text.trim()) refuse(400, "Missing script text");
        try { new Function(text); } catch (e) { refuse(400, "Invalid script syntax"); }
        if (/Toast\s*\.\s*makeText\s*\(/.test(text)) refuse(400, "Use OrbUI.toast");
        if (/Thread\s*\.\s*sleep\s*\(|\.\s*(join|await)\s*\(\s*\)/.test(text))
            refuse(400, "Blocking UI calls are prohibited");
        if (/\.\s*setColor\s*\(\s*0x[89a-f][0-9a-f]{7}\b/i.test(text))
            refuse(400, "Use setARGB for high-alpha colors");
    }
    function change(hm, ag, s, p) {
        var name = p.script, existing = editable(name);
        if (p.action === "claim") {
            lock(hm, ag, name, false);
            if (typeof p.task !== "string" || !p.task.trim()) refuse(400, "Describe the edit");
            var claim = requireOK(hm.claim({agent:ag, script:name, task:p.task, ttlMs:idleMs}));
            s.claims[name] = {expiresAt:claim.expiresAt, creating:!existing};
            return claim;
        }
        var lk = lock(hm, ag, name, true), c = s.claims[name];
        if (!c || c.expiresAt !== lk.expiresAt) refuse(409, "Claim required in this session");
        if (p.action === "release") {
            delete s.claims[name];
            return requireOK(hm.release({agent:ag, script:name}));
        }
        if (existing ? c.base !== String(existing.getText()) : !c.creating)
            refuse(409, "Pull after claiming, then merge any intervening changes");
        var path = p.path;
        if (!existing && !path) path = "/OrbTheme";
        if (path !== undefined && (typeof path !== "string" ||
            !/^\/OrbTheme(\/[^\/\\.\x00-\x1f]+)*$/.test(path))) refuse(400, "Use an /OrbTheme folder");
        validate(p.text);
        var result = requireOK(hm.push({agent:ag, script:name, text:p.text, path:path, baseRev:c.rev}));
        delete s.claims[name];
        hm.report({agent:ag, op:existing ? "updated" : "created", script:name,
                   summary:"Saved " + name, status:"done"});
        return result;
    }
    // This is an owner decision about one immutable HiveMind source, never a write grant.
    var pendingReview=null;
    function propose(hm,ag,s,p){
        var name="HiveMind",path="/OrbTheme/Core",task=p.task,source=p.text,summary=p.summary;
        if(p.script!==name || p.path!==undefined)refuse(403,"Only HiveMind can be proposed");
        if(typeof task!=="string" || !/^T[0-9]+$/.test(task) || typeof summary!=="string" ||
           !summary.trim() || summary.length>180 || /[\x00-\x1f\u202a-\u202e\u2066-\u2069]/.test(summary))
            refuse(400,"Task number and one-line change summary required");
        if(!ownerUI || !ownerUI.live())refuse(409,"Phone review unavailable");
        var obj=safeScript(name);
        if(!obj || String(obj.getPath())!==path)refuse(409,"Check HiveMind on the phone");
        var base=String(obj.getText()),objId=String(obj.getId());
        validate(source);
        if(source.indexOf(TOKEN)>=0 || summary.indexOf(TOKEN)>=0)refuse(403,"Private data");
        if(typeof p.base!=="string" || ownerUI.hash(base)!==p.base || source===base)
            refuse(409,"Pull the current HiveMind and review your changes");
        var digest=ownerUI.hash(source);
        var id=ownerUI.hash(JSON.stringify([ag,task,objId,p.base,digest])).slice(0,24);
        if(s.receipt && s.receipt.id===id)return s.receipt;
        if(pendingReview || ownerUI.busy())refuse(409,"A phone decision is pending");
        var generation;
        function check(){
            var state=hm.get(),board=state.board,row=board && board.rows[task],latest=safeScript(name);
            if(!ownerUI.live() || sessions[ag]!==s || !s.ready || s.until<=clockMs() ||
               s.guide!==guide() || !active(hm,ag) || !row || board.hold ||
               (row.state!=="working" && row.state!=="resumed") ||
               (row.lead!==ag && (row.accepted||[]).indexOf(ag)<0))
                refuse(409,"Assignment changed or unavailable");
            var version=JSON.stringify([row.generation,row.goal,row.lead,row.state,row.replace]);
            if(generation && generation!==version)refuse(409,"Task changed");
            generation=version;
            if(!latest || String(latest.getId())!==objId || String(latest.getPath())!==path ||
               String(latest.getText())!==base)refuse(409,"Source changed");
        }
        check();
        if(hm.get().locks[name])refuse(409,"HiveMind is busy");
        var item={id:id,agent:ag,state:"pending",script:name,sha256:digest};
        function finish(status){
            item.state=status;pendingReview=null;ownerUI.clear(id);
        }
        function decide(action){
            if(pendingReview!==item || item.state!=="pending" || !ownerUI.live() || !ownerUI.focused())return;
            if(action==="later")return;
            if(action==="deny"){finish("denied");return;}
            if(action!=="allow")return;
            item.state="checking";
            var held=false,writing=false,status="stale",claim;
            try{
                check();
                if(hm.get().locks[name] || requireOK(hm.inbox({agent:ag,unreadOnly:true,markRead:false})).messages.length)
                    throw Error("Session changed");
                claim=requireOK(hm.claim({agent:ag,script:name,task:"["+task+"] "+summary,ttlMs:idleMs}));
                held=true;
                if(claim.shared)throw Error("Not exclusive");
                var snap=requireOK(hm.pull({agent:ag,script:name}));
                if(String(snap.text)!==base || snap.rev==null)throw Error("Stale base");
                ownerUI.backup(name,path,base);
                check();
                if(lock(hm,ag,name,true).expiresAt!==claim.expiresAt || !ownerUI.focused())
                    throw Error("Review no longer valid");
                writing=true;
                requireOK(hm.push({agent:ag,script:name,text:source,baseRev:snap.rev}));
                if(String(obj.getText())!==source)throw Error("Readback failed");
                status="installed";
            }catch(e){
                if(writing){
                    status="inspect";
                    try{
                        var actual=String(obj.getText());
                        if(actual===source && lock(hm,ag,name,true).expiresAt===claim.expiresAt){
                            obj.setText(base);LL.save();
                            if(String(obj.getText())===base)status="restored";
                        }else if(actual===base)status="unchanged";
                    }catch(ignore){}
                }
            }finally{
                if(held)try{hm.release({agent:ag,script:name});}catch(ignore){}
            }
            finish(status);
            ownerUI.note(status==="installed"?"HiveMind saved. Restart LLR.":"HiveMind · "+status);
        }
        s.receipt=pendingReview=item;
        try{ownerUI.pin(id,ag+" · "+task+"\n"+summary,decide,base,source,digest);}
        catch(e){pendingReview=s.receipt=null;ownerUI.clear(id);refuse(409,"Unable to show phone review");}
        return item;
    }
    function history(hm, ag, s, p) {
        var revs = hm.revs(), list = p.action === "redo" ? revs.redo : revs.undo;
        var steps = p.steps, i;
        if (p.action === "restore") {
            steps = 0;
            for (i = 0; i < list.length; i++)
                if (list[i].id === p.revId) steps = Math.max(1, list.length - i - 1);
            if (!steps) {
                list = revs.redo;
                for (i = 0; i < list.length; i++)
                    if (list[i].id === p.revId) steps = list.length - i;
            }
        }
        if (!(steps >= 1 && steps <= 5 && steps === Math.floor(steps) && steps <= list.length))
            refuse(400, "Invalid or expired revision");
        for (i = list.length - steps; i < list.length; i++) {
            var sc = list[i].script;
            editable(sc);
            var lk = lock(hm, ag, sc, true);
            if (!s.claims[sc] || s.claims[sc].expiresAt !== lk.expiresAt)
                refuse(409, "Claim every affected script first");
        }
        return requireOK(p.action === "restore" ? hm.restoreTo(p.revId) :
                         p.action === "undo" ? hm.undo(steps) : hm.redo(steps));
    }
    function request(hm, headers, p, now) {
        if (!hm || !hm.get || !hm.join || !hm.touch || !hm.leave || !hm.report || !hm.inbox)
            refuse(503, "Start HiveMind on the phone first");
        sweep(hm, now);
        var ag = headers["x-agent"], op = p.action;
        if (typeof ag !== "string" || !/^Agy-[A-Za-z]{3,40}[0-9]{2}$/.test(ag))
            refuse(403, "Read AGENTS.md and join with a unique Agy-Name42");
        if (p.force !== undefined || p.agent !== undefined)
            refuse(400, "No force or identity overrides");
        if (typeof op !== "string" || !/^[a-z]{3,10}$/.test(op)) refuse(403, "Invalid action");
        var s = sessions[ag], rec = records[ag];
        if (!s && rec && rec.closedAt != null) {
            var ended = hm.get().agents[ag];
            if (!ended || ended.status !== "ended" || Number(ended.lastAt) !== rec.closedAt ||
                String(ended.lastSummary).indexOf("Bridge disconnected. Claims released.") !== 0) {
                forget(ag);
                refuse(403, "Session ended. Read AGENTS.md and join again");
            }
            if (op === "join") refuse(409, "Name reserved. Use hive touch with the original agent to reconnect");
            var prior = headers["x-session"];
            if (!prior || storage.hash(prior) !== rec.proof) refuse(403, "Invalid recovery session");
            if (op === "leave") { forget(ag); return {ok:true, status:"ended", releasedLocks:0}; }
            if (op !== "resume") refuse(409, "BRIDGE_RESTARTED");
            // Resume is a new, unacknowledged session. Never replay a request or retain edit rights.
            op = "join";
            p.role = String(ended.role || "Reconnected agent");
        }
        if (op === "resume") refuse(403, "Recovery expired. Join and review again");
        if (op === "join") {
            var prev = hm.get().agents[ag];
            if (!s && prev && prev.sessionOpen && now - prev.lastAt >= idleMs)
                leave(hm, ag, "Previous session expired");
            if (s || active(hm, ag)) refuse(409, "Name already active. Choose a different suffix");
            if (typeof p.role !== "string" || !p.role.trim()) refuse(400, "Role required");
            var g = guide();
            if (!g.trim()) refuse(503, "Install AgentGuide on the phone first");
            requireOK(hm.join({agent:ag, role:p.role}));
            if (!active(hm, ag)) refuse(503, "HiveMind did not register the session");
            s = sessions[ag] = {id:String(java.util.UUID.randomUUID()), until:now + idleMs,
                code:String(java.util.UUID.randomUUID()).slice(0, 8), guide:g, claims:{}, ready:false};
            if (storage) {
                records[ag] = {proof:storage.hash(s.id), started:now};
                save();
            }
            // No project data, status or logs before acknowledgement.
            return {session:s.id, rules:RULES, guide:g, code:s.code};
        }
        if (s && !active(hm, ag)) {
            forget(ag);
            refuse(403, "HiveMind session has ended");
        }
        if (!s || headers["x-session"] !== s.id)
            refuse(403, "Join HiveMind first or rejoin after expiry");
        if (op === "leave") return leave(hm, ag, String(p.summary || "Done"));
        if (s.guide !== guide()) {
            leave(hm, ag, "Guide changed");
            refuse(403, "AgentGuide changed. Rejoin and review it");
        }
        if (op === "ack") {
            if (s.ready || p.code !== s.code || p.rules !== RULES)
                refuse(403, "Review the current AGENTS.md and use this session's code");
            var inbox = requireOK(hm.inbox({agent:ag, unreadOnly:true, markRead:true}));
            hm.report({agent:ag, op:"ack", summary:"Reviewed AGENTS.md and AgentGuide", status:"working"});
            s.ready = true;
            s.until = now + idleMs;
            return {ok:true, messages:inbox.messages, focus:hm.focus(), locks:hm.get().locks};
        }
        if (!s.ready) refuse(403, "Read AGENTS.md and AgentGuide, then run hive ack");
        requireOK(hm.touch({agent:ag, op:op}));
        if (hm.get().agents[ag].status !== "working")
            hm.report({agent:ag, op:"active", summary:"Running " + op, status:"working"});
        s.until = now + idleMs;
        switch (op) {
        case "offer": refuse(403,"Ordinary draft offers are disabled");
        case "propose": return propose(hm,ag,s,p);
        case "decision": return s.receipt || {state:"none"};
        case "status": return hm.get();
        case "touch": return {ok:true};
        case "logs": return hm.get().logs.slice(0, Math.min(80, Math.max(1, Number(p.limit) || 5)));
        case "focus": return hm.focus();
        case "check":
            var state = hm.get();
            return {count:state.count, focus:hm.focus(), locks:state.locks, broken:state.broken,
                    stale:state.stale, unread:hm.inbox({agent:ag, unreadOnly:true, markRead:false}).messages};
        case "inbox": return hm.inbox({agent:ag, unreadOnly:!p.all, markRead:true});
        case "say": return requireOK(hm.say({agent:ag, msg:p.msg, to:p.to, script:p.script}));
        case "scan": return hm.scan(false);
        case "heal": return hm.heal(false);
        case "revs": return hm.revs();
        case "undo": case "redo": case "restore": return history(hm, ag, s, p);
        case "claim": case "release": case "push": return change(hm, ag, s, p);
        case "list":
            var names = [], list = LL.getAllScriptMatching(0);
            for (var i = 0; i < list.getLength(); i++) {
                var item = list.getAt(i);
                names.push(String(item.getPath() || "").replace(/\/+$/, "") + "/" + item.getName());
            }
            return names.sort();
        case "pull":
            safeScript(p.script);
            var result = requireOK(hm.pull({agent:ag, script:p.script}));
            var claim = s.claims[p.script];
            if (claim) { claim.base = String(result.text); claim.rev = result.rev; }
            return result;
        case "shot": return screenshot(p.scale);
        case "var":
            if (typeof p.name !== "string" || !p.name || /hive|bridge|token|secret|password/i.test(p.name))
                refuse(403, "Protected variable");
            if (typeof p.value === "string") {
                LL.getVariables().edit().setString(p.name, p.value).commit();
                return "set";
            }
            return String(LL.getVariables().getString(p.name));
        default: refuse(403, "Unsupported action. See AGENTS.md");
        }
    }
    return {request:request, sweep:sweep};
}

function screenshot(scale) {
    if (!(scale > 0 && scale <= 1)) throw {status:400, message:"Scale must be in (0, 1]"};
    var view = getActiveScreen().getContext().getWindow().getDecorView();
    var bm = android.graphics.Bitmap.createBitmap(Math.max(1, Math.round(view.getWidth()*scale)),
        Math.max(1, Math.round(view.getHeight()*scale)), android.graphics.Bitmap.Config.ARGB_8888);
    try {
        var cv = new android.graphics.Canvas(bm);
        cv.drawARGB(255,0,0,0);
        cv.scale(scale,scale);
        view.draw(cv);
        var bos = new java.io.ByteArrayOutputStream();
        bm.compress(android.graphics.Bitmap.CompressFormat.JPEG,75,bos);
        return String(android.util.Base64.encodeToString(bos.toByteArray(),2));
    } finally { bm.recycle(); }
}

function changedLines(base,source){
    var a=base.split("\n"),b=source.split("\n"),i=0,j=a.length,k=b.length;
    while(i<j && i<k && a[i]===b[i])i++;
    while(j>i && k>i && a[j-1]===b[k-1]){j--;k--;}
    return "Changed region from line "+(i+1)+"\n\nPrevious\n"+a.slice(i,j).join("\n")+
        "\n\nProposed\n"+b.slice(i,k).join("\n");
}
function islandDraftUI(channel){
    var key="orbIslandPendingRelease",dialog=null,card=null;
    function live(){return props.get(KEY)===channel && channel.isOpen();}
    function focused(){
        var a=getActiveScreen().getContext();
        return !a.isFinishing() && a.getSystemService("power").isInteractive() &&
            !a.getSystemService("keyguard").isKeyguardLocked() &&
            (dialog?dialog.getWindow():a.getWindow()).getDecorView().hasWindowFocus();
    }
    function sync(){var hm=props.get("orbHiveMind");if(hm)hm.syncPill();}
    function clear(id){
        if(card && card.id===id){
            if(props.get(key)===card)props.remove(key);
            card=null;if(dialog)dialog.dismiss();dialog=null;sync();
        }
    }
    function pin(id,summary,decide,base,source,digest){
        function open(){
            if(!card || card.id!==id || !live() || dialog || !focused())return;
            var a=getActiveScreen().getContext(),box=new android.widget.LinearLayout(a);
            var pad=Math.round(16*a.getResources().getDisplayMetrics().density);
            box.setOrientation(1);box.setPadding(pad,0,pad,pad);
            var b=new android.app.AlertDialog.Builder(a);
            b.setTitle("Update HiveMind?");
            var scroll=new android.widget.ScrollView(a),info=new android.widget.TextView(a);
            info.setTextSize(14);info.setTextIsSelectable(true);
            info.setText(summary+"\n\nAllow saves a backup and replaces only HiveMind. Restart LLR to activate. "+
                "Choose later keeps this request in the Island until the session ends.\n\n"+
                "SHA-256  "+digest+"\n\n"+changedLines(base,source));
            scroll.addView(info);
            box.addView(scroll,new android.widget.LinearLayout.LayoutParams(-1,Math.min(pad*13,Math.round(a.getResources().getDisplayMetrics().heightPixels*0.30))));
            var d=b.setView(box).create();d.getWindow().addFlags(8192);
            function button(title,action){
                var v=new android.widget.Button(a);v.setText(title);v.setFilterTouchesWhenObscured(true);
                v.setOnClickListener(new android.view.View.OnClickListener({onClick:function(){
                    if(dialog!==d || !live() || !focused() || !v.isEnabled() || !card || card.id!==id)return;
                    try{decide(action);}finally{d.dismiss();}
                }}));
                box.addView(v);return v;
            }
            var ok=button("Allow","allow");ok.setEnabled(false);
            button("Deny","deny");button("Choose later","later");
            d.setOnDismissListener(new android.content.DialogInterface.OnDismissListener({onDismiss:function(){
                if(dialog===d)dialog=null;
            }}));
            d.show();dialog=d;card.opened=true;later(function(){if(dialog===d)ok.setEnabled(true);},700);
        }
        card={id:id,summary:"HiveMind · "+summary,open:open};
        props.put(key,card);sync();
        // One presentation attempt. Dismissal or a locked screen leaves the card available.
        later(function(){if(card && card.id===id && !card.opened)try{card.open();}catch(ignore){}},350);
    }
    return {pin:pin,clear:clear,live:live,focused:focused,note:toast,
        busy:function(){return !!props.get(key);},
        hash:function(value){
            var bytes=new java.lang.String(value).getBytes("UTF-8"),out="";
            var hash=java.security.MessageDigest.getInstance("SHA-256").digest(bytes);
            for(var i=0;i<hash.length;i++)out+=("0"+(Number(hash[i])&255).toString(16)).slice(-2);
            return out;
        },
        backup:function(name,path,text){
            var prefs=LL.getContext().getSharedPreferences("llr_theme_backup_v1",0);
            var data=JSON.stringify({name:name,path:path,text:text});
            if(!prefs.edit().putString("previous",data).commit() || String(prefs.getString("previous",""))!==data)
                throw Error("Backup failed");
        },
        close:function(){if(card)clear(card.id);}
    };
}

function ctx() {
    try { return LL.getContext(); } catch (e) {}
    try { return getActiveScreen().getContext(); } catch (e) {}
    return null;
}
function toast(msg) {
    try { android.widget.Toast.makeText(ctx(), String(msg), 1).show(); } catch (e) {}
}
function errText(e) {
    var t = "" + e;
    try { if (e && e.javaException) t += "\njava: " + e.javaException; } catch (x) {}
    try { if (e && e.lineNumber) t += "\nline " + e.lineNumber; } catch (x) {}
    try { if (e && e.stack) t += "\n" + e.stack; } catch (x) {}
    return t;
}
function lanIp() {
    var pri = [], sec = [];
    try {
        var en = java.net.NetworkInterface.getNetworkInterfaces();
        while (en.hasMoreElements()) {
            var ni = en.nextElement();
            if (!ni.isUp()) continue;
            var name = "" + ni.getName();
            var addrs = ni.getInetAddresses();
            while (addrs.hasMoreElements()) {
                var a = addrs.nextElement();
                if (a.isLoopbackAddress() || !(a instanceof java.net.Inet4Address)) continue;
                var ip = "" + a.getHostAddress();
                if (ip.indexOf("192.0.0.") == 0 || ip.indexOf("169.254.") == 0) continue;
                if (name.indexOf("wlan") == 0 || name.indexOf("swlan") == 0 || name.indexOf("ap") == 0) {
                    pri.push(ip + (pri.length > 0 || name.indexOf("wlan0") != 0 ? " (" + name + ")" : ""));
                } else {
                    sec.push(ip + " (" + name + ")");
                }
            }
        }
    } catch (e) {}
    var all = pri.concat(sec);
    return all.length ? all.join(", ") : "no network";
}
// timer: prefer LLR's own setTimeout if it has one, else an Android Handler
var uiHandler = new android.os.Handler(android.os.Looper.getMainLooper());
function later(fn, ms) {
    if (typeof setTimeout == "function") { try { setTimeout(fn, ms); return; } catch (e) {} }
    uiHandler.postDelayed(new java.lang.Runnable({ run: fn }), ms);
}

// ---------- refuse to run with the placeholder token ----------
var props = java.lang.System.getProperties();
var old = props.get(KEY);

if (old == null && TOKEN.indexOf("CHANGE_ME") == 0) {
    toast("Bridge NOT started: edit the script and set your own TOKEN first");
} else if (old != null) {
    // ---------- stop any running bridge ----------
    try { old.close(); } catch (e) {}
    try { old[0].shutdownNow(); } catch (e) {}
    try { old[1].close(); } catch (e) {}
    var endReview=props.remove(KEY+".endReview");
    if(endReview)try{endReview();}catch(ignore){}
    props.remove(KEY+".reviewChannel");
    props.remove(KEY);
    // Close the active registrations now. The timer may already have stopped.
    try { agentGate(recoveryStore()).sweep(props.get("orbHiveMind"), clockMs()); }
    catch (e) { toast("HiveMind cleanup pending until restart"); }
    toast("Bridge stopped");
} else {
    // ---------- start ----------
    // allow quick network calls on the main thread (Android blocks them by default)
    android.os.StrictMode.setThreadPolicy(android.os.StrictMode.ThreadPolicy.LAX);

    var chan = null, gate;
    try {
        chan = java.nio.channels.ServerSocketChannel.open();
        chan.socket().setReuseAddress(true);
        chan.socket().bind(new java.net.InetSocketAddress(PORT));
        chan.configureBlocking(false);          // accept() returns null instantly if nobody is waiting
    } catch (e) {
        toast("Bridge failed to start: " + errText(e));
        try { chan.close(); } catch (e2) {}
        chan = null;
    }

    if (chan != null) {
        var ownerUI=islandDraftUI(chan);
        gate=agentGate(recoveryStore(),ownerUI);
        props.put(KEY, chan);
        props.put(KEY+".reviewChannel",chan);
        props.put(KEY+".endReview",ownerUI.close);
        // A cold start can run before the launcher has an attached window.
        function refreshIsland(){
            try{
                if(props.get(KEY)!==chan || !chan.isOpen())return;
                var island=props.get("orbDynamicIsland"),hm=props.get("orbHiveMind");
                if(hm && (!island || !island.views || !island.views.root.isAttachedToWindow()))
                    hm.syncPill();
            }catch(ignore){}
        }
        later(refreshIsland,1200);later(refreshIsland,3500);
        var ticks = 0;

        var readLine = function (inp) {
            var sb = new java.lang.StringBuilder(), b = -1;
            while (true) {
                b = inp.read();
                if (b == -1 || b == 10) break;
                if (b != 13) sb.append(java.lang.Character.toChars(b));
            }
            if (b == -1 && sb.length() == 0) return null;
            return String(sb.toString());
        };
        var send = function (sock, status, text) {
            var bytes = new java.lang.String(String(text)).getBytes("UTF-8");
            var head = "HTTP/1.1 " + status + "\r\nContent-Type: text/plain; charset=utf-8\r\n"
                     + "Content-Length: " + bytes.length + "\r\nConnection: close\r\n\r\n";
            var os = sock.getOutputStream();
            os.write(new java.lang.String(head).getBytes("UTF-8"));
            os.write(bytes);
            os.flush();
        };
        var lastReqAt = 0;
        var handle = function (sock) {
            sock.setSoTimeout(3000);   // the request is already on its way; never wait long
            var inp = new java.io.BufferedInputStream(sock.getInputStream());
            var first = readLine(inp);
            if (first == null) return;
            var parts = first.split(" ");
            var method = parts[0], path = parts.length > 1 ? parts[1] : "/";
            var headers = {}, line;
            while ((line = readLine(inp)) != null && line.length > 0) {
                var i = line.indexOf(":");
                if (i > 0) headers[line.substring(0, i).trim().toLowerCase()] = line.substring(i + 1).trim();
            }
            if (headers["x-token"] !== TOKEN) { send(sock, "401 Unauthorized", "bad token"); return; }

            if (path === "/ping" && method === "GET") { send(sock, "200 OK", "pong v4"); return; }
            if (path !== "/v4/hive" || method !== "POST") {
                send(sock, "403 Forbidden", "Read AGENTS.md and use llr.py v4. Join and acknowledge first.");
                return;
            }
            var len = Number(headers["content-length"]);
            if (!(len > 0 && len <= 8388608 && Math.floor(len) === len)) {
                send(sock, "400 Bad Request", "Invalid request size"); return;
            }
            var baos = new java.io.ByteArrayOutputStream();
            var chunk = java.lang.reflect.Array.newInstance(java.lang.Byte.TYPE, 8192);
            var got = 0;
            while (got < len) {
                var n = inp.read(chunk, 0, Math.min(8192, len - got));
                if (n < 0) { send(sock, "400 Bad Request", "Incomplete request"); return; }
                baos.write(chunk, 0, n); got += n;
            }
            var payload;
            try { payload = JSON.parse(String(new java.lang.String(baos.toByteArray(), "UTF-8"))); }
            catch (e) { send(sock, "400 Bad Request", "Invalid JSON"); return; }
            if (!payload || typeof payload !== "object" || Array.isArray(payload)) {
                send(sock, "400 Bad Request", "Expected a JSON object"); return;
            }
            lastReqAt = clockMs();
            var response;
            try {
                var result = gate.request(props.get("orbHiveMind"), headers, payload, lastReqAt);
                response = JSON.stringify(result, function (key, value) {
                    return /^(token|sessionToken)$/i.test(key) ? undefined : value;
                });
            } catch (e) {
                if (e.status && e.message) { send(sock, e.status + " Denied", e.message); return; }
                send(sock, "500 Error", "HiveMind operation failed. Check the phone and installed version.");
                return;
            }
            send(sock, "200 OK", response);
        };

        var tick = function () {
            // Never let a late callback from an old channel close a newer session.
            if (props.get(KEY) !== chan) return;
            ticks++;
            try {
                if (ticks === 1 || ticks % 30 === 0) gate.sweep(props.get("orbHiveMind"), clockMs());
                var sc = chan.accept();                    // null if no request waiting
                if (sc != null) {
                    sc.configureBlocking(true);
                    var sock = sc.socket();
                    try { handle(sock); }
                    catch (e) {
                        var msg = "Request failed";
                        toast("Bridge request error: " + msg);
                        try { send(sock, "500 Error", "bridge error: " + msg); } catch (e2) {}
                    }
                    finally { try { sock.close(); } catch (e3) {} }
                }
            } catch (e) {
                toast("Bridge tick error: " + errText(e));
            }
            later(tick, clockMs() - lastReqAt < 5000 ? 30 : TICK_MS);
        };

        later(tick, TICK_MS);
        toast("Bridge v4 ON (recovery)  ->  " + lanIp() + ":" + PORT);
    }
}
