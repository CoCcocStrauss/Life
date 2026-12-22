import Foundation

private actor Stub:MasterProvider {
    var seen=[CloudRequest]()
    var failures=0
    func failNext(_ count:Int){failures=count}
    var output:CloudResult?
    var wait:Bool=false
    func set(_ result:CloudResult?,slow:Bool=false){output=result;wait=slow}
    func reply(_ request:CloudRequest,personal:Bool,progress:@escaping MasterProgress)async throws->CloudResult {
        seen.append(request)
        if failures>0 {failures-=1;throw MasterFailure.unexpected}
        if wait {try await Task.sleep(nanoseconds:300_000_000)}
        guard let output else{throw MasterFailure.offline}
        if case let .text(part)=output {await progress(part)}
        return output
    }
}
@MainActor func cloudChecks() async throws {
    try await libraryChecks()
    try await knowledgeChecks()
    try await planChecks()
    try confirmationChecks()
    try await skillChecks()
    var events=MasterStream()
    _=try events.accept(": heartbeat")
    _=try events.accept(#"data: {"choices":[{"delta":{"content":"好","reasoning_content":"private"}}]}"#)
    _=try events.accept(#"data: {"choices":[{"delta":{"content":"呀"},"finish_reason":"stop"}]}"#)
    precondition((try? events.result())==nil)
    _=try events.accept("data: [DONE]")
    precondition((try? events.result()) == .text("好呀"))
    var tool=MasterStream()
    _=try tool.accept(#"data: {"choices":[{"delta":{"tool_calls":[{"index":0,"function":{"name":"review","arguments":"{\"category\":"}}]}}]}"#)
    _=try tool.accept(#"data: {"choices":[{"delta":{"tool_calls":[{"index":0,"function":{"arguments":"\"wish\"}"}}]},"finish_reason":"tool_calls"}]}"#)
    _=try tool.accept("data: [DONE]")
    precondition((try? tool.result()) == .review("E"))
    precondition((try? CloudResult.tool("delete","{}"))==nil)
    precondition((try? CloudResult.tool("today","{\"data\":\"x\"}"))==nil)
    for status in [301,401,402,403,429,503] {
        do {try MasterFailure.validate(status);preconditionFailure("invalid HTTP status")} catch is MasterFailure {}
    }
    print("OK: DeepSeek streaming, partial tools, blocked invalid calls, HTTP failures")
    var context=MasterContext()
    let sample="小林约林和F去看一场电影"
    let hiddenNames=context.mask(sample,names:["F","小林","林"])!
    precondition(!hiddenNames.contains("林") && context.restore(hiddenNames)==sample)
    let turn=UUID()
    context.retain(hiddenNames,hiddenNames,id:turn);context.start(after:turn)
    precondition(context.request("后来呢",en:false,listen:false).messages.count==4)
    context.start(after:UUID())
    precondition(context.request("后来呢",en:false,listen:false).messages.count==2)
    let s=Store(demo:true,personal:true)
    s.book.entries=[]
    let api=Stub()
    s.provider=api
    func say(_ text:String){s.composer=text;s.send()}
    func settle() async {await s.generation?.value}
    let visit=Item(kind:.people,text:"晚饭",date:shiftDay(s.now,-32),person:"小林",stage:2,file:Detail(desk:"visit"))
    s.add(visit)
    var hidden=visit;hidden.id=UUID();hidden.person="小田";hidden.hidden=true;hidden.date=shiftDay(s.now,-83);s.add(hidden)
    var idea=visit;idea.id=UUID();idea.person="小方";idea.stage=0;idea.date=shiftDay(s.now,-100);s.add(idea)
    say("我明天要吃gaga的圣诞套餐")
    precondition(s.thread.pending != nil && s.tasks.isEmpty)
    let original=s.thread.lastMessage
    say("对！但是和谁呢")
    precondition(s.tasks.count==1 && sameDay(s.tasks[0].day!,shiftDay(s.now,1)))
    precondition(s.lastLine!.text.contains("小林") && s.lastLine!.text.contains("32 天") && !s.lastLine!.text.contains("小田"))
    precondition(s.item(original)?.receipt?.targets==[s.tasks[0].id])
    say("跟谁一起吃呢")
    precondition(s.lastLine!.text.contains("小林") && s.tasks.count==1)
    say("那就小林吧")
    precondition(s.tasks[0].person=="小林" && s.meetings("小林").count==1)
    s.send("undo")
    precondition(s.tasks.count==1 && s.tasks[0].person.isEmpty)
    say("我明天要去喝咖啡")
    say("可是和谁呢")
    precondition(s.tasks.count==1 && s.thread.pending != nil)
    s.send("no")
    precondition(s.thread.pending==nil)
    let before=await api.seen
    precondition(before.isEmpty)
    print("OK: offline gaga confirmation, local meeting evidence, receipt, follow-up, undo and non-confirmation")
    say("离线写下来的句子")
    await settle()
    s.enableCloud(true)
    await api.set(.text("后来呢？"))
    say("小林最近迷上了拼图")
    await settle()
    let calls=await api.seen
    precondition(calls.count==1)
    let payload=String(decoding:try calls[0].body(),as:UTF8.self)
    precondition(!payload.contains("小林") && !payload.contains("离线写下来的句子") && !payload.contains("小田") && !payload.contains("gaga"))
    precondition(payload.contains("[[F") && payload.contains("tools") && payload.contains("deepseek-flash"))
    say("她说拼完会特别满足")
    await settle()
    let second=await api.seen
    precondition(second.count==2 && second.last?.messages.count==4)
    for text in ["今天做了心理咨询","I paid for a prescription","血糖高了","这次检查结果是5.6","信用卡快没钱了","小林刚去医院","My therapist called","ABC@example.com","现在仅本地","我哮喘发作了","密码是保密的"] {
        precondition(!MasterContext.allowed(text))
        say(text);await settle()
    }
    let safe=await api.seen
    precondition(safe.count==2)
    s.askAtlas("这次心理咨询怎么样")
    await s.atlasThinking?.value
    let afterAtlas=await api.seen
    precondition(afterAtlas.count==2)
    s.resetAtlasQuestion()
    await api.set(.text("U"))
    s.askAtlas("小林跟我聚了几回")
    await s.atlasThinking?.value
    let atlasCalls=await api.seen
    precondition(atlasCalls.count==3 && atlasCalls.last?.model=="deepseek-v4-pro")
    let atlasBody=String(decoding:try atlasCalls.last!.body(),as:UTF8.self)
    precondition(!atlasBody.contains("小林") && !atlasBody.contains("gaga") && !atlasBody.contains("tools"))
    print("OK: contextual chat, masked names, no retroactive history, sensitive and Atlas exclusions")
    await api.set(nil)
    say("网络故障时的测试句子")
    await settle()
    precondition(s.waitingFor==nil && s.thread.choices==["retryChat"])
    await api.set(.company)
    say("帮我想个饭搭子")
    await settle()
    let recovery=await api.seen
    precondition(recovery.last?.messages.count==2 && s.lastLine!.text.contains("小林"))
    await api.set(.review("E"))
    say("以后去一次极光小镇")
    await settle()
    precondition(s.thread.review?.rows.first?.text=="以后去一次极光小镇")
    precondition(!s.book.entries.contains { $0.kind != .chat && $0.text=="以后去一次极光小镇" })
    s.send("no")
    await api.set(.text("过期回复"),slow:true)
    say("刚刚在路上碰到了很有趣的事情")
    precondition(s.waitingFor != nil)
    s.enableCloud(false)
    try await Task.sleep(nanoseconds:350_000_000)
    precondition(s.lastLine?.text != "过期回复" && !s.remoteEnabled && s.waitingFor==nil)
    s.studio.useProChat=true
    s.enableCloud(true)
    await api.set(.text("想叫它麻薯吗？"))
    say("给橘猫取个点心名字")
    await settle()
    let history=await api.seen
    precondition(history.last?.model=="deepseek-v4-pro" && history.last?.mode == .chat)
    for text in ["胸闷","夜醒","心悸","最近有点手抖","My inhaler","peak flow","胃部不适"]{
        precondition(!MasterContext.allowed(text))
        say(text);await settle()
    }
    let later=await api.seen
    precondition(later.count==history.count)
    print("OK: Pro chat preference and local-only symptom phrases")
    print("OK: offline recovery without replay, local tools, draft-only review and cancellation")
}

@MainActor func skillChecks()async throws {
    let s=Store(demo:true,personal:true)
    s.book.entries=[];s.book.dialogue=nil;s.book.automaticFiling=true
    let api=Stub()
    s.provider=api;s.enableCloud(true)
    func say(_ raw:String){s.composer=raw;s.send()}
    func turn(_ raw:String,_ response:CloudResult)async {
        await api.set(response);say(raw);await s.generation?.value
    }
    func command(_ json:String)throws->CloudResult{try CloudResult.tool("propose",json)}
    let task=try command(#"{"actions":[{"kind":"task","text":"寄书","when":"明天"}]}"#)
    await turn("帮我写一段明天寄书的小说",task)
    let reqs=await api.seen
    precondition(reqs.count==1 && !reqs[0].toolsAllowed && s.tasks.isEmpty && s.thread.pending==nil)
    await turn("如果我明天要和朋友吃饭，你觉得谁更合适？",.text("说说你想吃什么？"))
    precondition(s.tasks.isEmpty && s.thread.pending==nil)
    await turn("今晚脑子都转不动了",.text("那就把灯关小一点。你是不是还挂着那件事？"))
    precondition(s.lastLine?.text.contains("是不是")==true)
    await turn("嗯，是的，接着聊",.text("我听着。"))
    let messages=await api.seen
    precondition(messages.last!.messages.count>=4)
    let body=String(decoding:try messages.last!.body(),as:UTF8.self)
    precondition(body.contains("propose") && body.contains("lookup") && body.contains("meetup"))
    print("OK: conversation only, no unintended writes in fiction, retained natural questions and skill definitions")
    await turn("寄书这事请帮我留到明天",task)
    precondition(s.thread.pending?.title=="寄书" && s.tasks.isEmpty)
    say("改名叫寄两本书");say("晚上七点")
    precondition(s.thread.pending?.time=="19:00" && s.thread.pending?.title=="寄两本书")
    s.send("yes");precondition(s.tasks.count==1)
    let work=s.tasks[0]
    precondition(s.item(s.thread.undo?.receiptOrigin)?.handledBy=="DeepSeek Flash")
    let move=try command(#"{"actions":[{"kind":"move","text":"寄两本书","when":"后天"}]}"#)
    await turn("寄两本书那事后天方便些",move)
    precondition(s.thread.pending?.item==work.id && s.tasks.count==1)
    let contextChain=await api.seen
    precondition(contextChain.last!.messages.contains{$0.content.contains("寄书这事请帮我留到明天")})
    precondition(!contextChain.last!.messages.contains{$0.content.contains("晚上七点")})
    s.send("yes");precondition(s.tasks.count==1 && sameDay(s.item(work.id)!.day!,shiftDay(s.now,2)))
    let done=try command(#"{"actions":[{"kind":"finish","text":"寄两本书"}]}"#)
    await turn("寄两本书这项终于可以从清单离开了",done)
    precondition(s.thread.pending?.done==true)
    s.send("yes");precondition(s.item(work.id)?.done==true)
    s.send("undo");precondition(s.item(work.id)?.done==false)
    print("OK: model proposals for task create, local rename and time, model move, finish, undo without duplicate")
    let batch=try command(#"{"actions":[{"kind":"task","text":"浇花"},{"kind":"task","text":"装相框"}]}"#)
    await turn("浇花和装相框这两桩都替我列一下",batch)
    precondition(s.thread.review?.rows.map(\.text)==["浇花","装相框"])
    say("第二件放到明天")
    precondition(sameDay(s.thread.review!.rows[1].day!,shiftDay(s.now,1)))
    say("第一件不要了");s.send("yes")
    precondition(s.tasks.count==2 && s.tasks.last?.text=="装相框")
    s.send("undo");precondition(s.tasks.count==1)
    say("明天寄书，后天取药")
    precondition(s.thread.review?.rows.count==2)
    s.send("yes");precondition(s.tasks.count==3)
    s.send("undo");precondition(s.tasks.count==1)
    print("OK: local and model batch preview, skip, change day, confirm and atomic undo")
    let suggested=try CloudResult.tool("outline",#"{"steps":["选一个岗位","写一段自我介绍","练一轮问答"]}"#)
    await turn("把面试准备拆成容易开始的几步",suggested)
    let draftRequest=await api.seen.last
    precondition(draftRequest?.outlineAllowed==true && s.thread.review?.rows.count==3 && s.tasks.count==1)
    say("第二件明天");say("第三件不要");s.send("yes")
    precondition(s.tasks.count==3 && s.tasks[1].unscheduled==true && sameDay(s.tasks[2].day!,shiftDay(s.now,1)))
    s.send("undo");precondition(s.tasks.count==1)
    await turn("我有好多兴趣",suggested)
    precondition(s.thread.review==nil && s.tasks.count==1)
    print("OK: explicit outline only, selective preview, unscheduled steps, edit and rollback")
    let fake=try command(#"{"actions":[{"kind":"task","text":"臆造事项","when":"明天"}]}"#)
    await turn("给书架腾点位置",fake)
    precondition(s.thread.pending==nil && s.tasks.count==1)
    for json in [#"{"actions":[{"kind":"transfer","text":"钱"}]}"#,#"{"actions":[{"kind":"task","text":"a","cents":1}]}"#,#"{"actions":[]}"#,#"{"actions":[{"kind":"move","text":"x"},{"kind":"task","text":"y"}]}"#] {
        precondition((try? command(json))==nil)
    }
    let dinner=try command(#"{"actions":[{"kind":"meetup","text":"散步","people":[]}]}"#)
    await turn("有个朋友刚跟我一起散步回来",dinner)
    precondition(s.thread.topic=="guestPrompt")
    say("好呀！具体朋友是 aa bb！")
    precondition(s.meetings("aa").count==1 && s.meetings("bb").count==1)
    var context=MasterContext()
    let masked=context.mask("明天7点找小林",names:["小林"])!
    precondition(!masked.contains("小林") && !masked.contains("7点") && context.restore(masked)=="明天7点找小林")
    precondition(context.mask("我的12345678号账户",names:[])==nil)
    precondition(context.checkedSpan("小林",source:"找小林",masked:masked)==nil)
    precondition(ChatVoice.readable("已加入待办。").isEmpty)
    print("OK: no fabricated titles, tool schema checks, missing guests, private name/time tokens and false claims")
    for (tag,dest) in [("journal","journal"),("garment","closet"),("wish","dream"),("place","go"),("clip","board"),("trip","trip"),("book","reading"),("film","film"),("music","music"),("application","")] {
        let raw="留个位置给海上夜航"
        let msg=Item(kind:.chat,text:raw,mine:true)
        s.add(msg)
        let action=try command("{\"actions\":[{\"kind\":\""+tag+"\",\"text\":\"海上夜航\"}]}")
        s.runLocal(action,raw:raw,dialogue:Dialogue(lastMessage:msg.id),origin:msg.id)
        guard let pending=s.thread.queued else{preconditionFailure(tag)}
        precondition((pending.file?.desk ?? "")==dest && s.item(pending.id)==nil)
        precondition(s.thread.asksToSave)
        let prompt=s.thread.lastReply
        let userCount=s.book.entries.filter{$0.mine && $0.kind == .chat}.count
        s.send("yes")
        precondition(s.item(msg.id)?.receipt?.targets==[pending.id] && s.item(pending.id) != nil)
        precondition(s.item(prompt)==nil && s.lastLine?.previewOrigin==msg.id && s.item(msg.id)?.receipt?.preview==s.lastLine?.id,tag)
        precondition(s.book.entries.filter{$0.mine && $0.kind == .chat}.count==userCount && s.thread.choices==[],tag)
        s.send("undo")
        precondition(s.item(pending.id)==nil && s.item(msg.id)?.receipt?.undone==true,tag)
    }
    print("OK: ten portal skill types confirmed from source, reversible, no provisional writes")
    s.book.automaticFiling=false
    await turn("这次请把寄书留到明天",task)
    let last=await api.seen.last!
    let stripped=String(decoding:try last.body(),as:UTF8.self)
    precondition(!stripped.contains("\"name\":\"propose\"") && s.thread.pending==nil)
    s.book.automaticFiling=true
    say("我只想说说");await turn("今天在等一封回信",task)
    let listened=await api.seen.last!
    precondition(!listened.toolsAllowed && s.thread.pending==nil)
    print("OK: listening-only and filing-off policies suppress tools in payload and at dispatch")
}

@MainActor func planChecks()async throws{
    let s=Store(demo:true,personal:true)
    let api=Stub()
    s.provider=api;s.book.automaticFiling=true;s.book.frequency=0;s.studio.useProChat=true
    func reset(){s.book.entries=[];s.book.dialogue=nil;s.cloudContext=MasterContext()}
    func say(_ raw:String){s.composer=raw;s.send()}
    func model(_ line:String,_ result:CloudResult) async {
        await api.set(result);say(line);await s.generation?.value
    }
    for mode in 0...2 {
        reset()
        s.enableCloud(mode==2)
        say("今天体育考试之后和朋友聚餐")
        precondition(s.thread.review?.rows.map(\.text)==["体育考试","和朋友聚餐"])
        if mode==1 {s.enableCloud(true)}
        say("今天体育考试后要和朋友聚餐")
        precondition(s.tasks.isEmpty && s.thread.review?.rows.count==2)
        say("两件事都记")
        precondition(s.tasks.map(\.text)==["体育考试","和朋友聚餐"])
        let ids=s.tasks.map(\.id)
        let receipt=s.item(s.thread.undo?.receiptOrigin)?.receipt
        precondition(receipt?.targets==ids && s.tasks.allSatisfy{sameDay($0.day!,s.now)})
        say("预算 100")
        precondition(s.tasks[1].taskBudget==10000 && s.tasks[0].taskBudget==nil && s.lastLine?.text.contains("聚餐")==true)
        precondition(!s.book.entries.contains{$0.kind == .expense || $0.kind == .journal})
        precondition(s.tasks.allSatisfy{$0.cents==nil} && s.item(s.thread.lastMessage)?.restricted==true)
        say("改成120.50")
        precondition(s.tasks.last?.taskBudget==12050 && s.tasks.map(\.id)==ids)
        s.send("undo")
        precondition(s.tasks.last?.taskBudget==10000 && s.tasks.count==2)
    }
    let privateCalls=await api.seen
    precondition(privateCalls.isEmpty)
    print("OK: screenshot in local, local-to-Pro, Pro modes, two dated tasks, scoped budget, correction and undo without cloud calls")
    reset();s.enableCloud(false)
    say("明天先吃饭再看电影");say("两件都记");say("预算100")
    precondition(s.tasks.count==2 && s.thread.planFocus?.pendingAmount==10000 && s.tasks.allSatisfy{$0.taskBudget==nil})
    say("后一个")
    precondition(s.tasks.last?.taskBudget==10000)
    say("第二件改到晚上七点")
    precondition(s.thread.pending?.item==s.tasks.last?.id)
    s.send("yes")
    precondition(s.tasks.last?.time=="19:00" && s.tasks.last?.taskBudget==10000)
    let data=try JSONEncoder().encode(s.book)
    let roundtrip=try JSONDecoder().decode(Book.self,from:data)
    precondition(roundtrip.entries.last{$0.kind == .task}?.taskBudget==10000)
    precondition(s.thread.planFocus?.ids==s.tasks.map(\.id))
    say("第一件预算 30")
    precondition(s.tasks[0].taskBudget==3000 && s.tasks[1].taskBudget==10000)
    say("看电影预算是多少？")
    precondition(s.lastLine?.text.contains("¥100")==true && s.lastLine?.text.contains("吃饭")==false)
    print("OK: ambiguous budget asks once, ordinal reply, clock edit, JSON persistence and budget lookup")
    reset()
    say("今天体育考试之后和朋友聚餐");say("两件事都记");say("预算100");say("我是说考试")
    precondition(s.tasks[0].taskBudget==10000 && s.tasks[1].taskBudget==nil)
    s.send("undo")
    precondition(s.tasks[1].taskBudget==10000 && s.tasks[0].taskBudget==nil && s.tasks.count==2)
    say("今天早上好");say("预算 35")
    precondition(s.tasks[1].taskBudget==10000 && s.tasks[0].taskBudget==nil)
    reset()
    say("明天考试之后去聚餐");say("后一个改到六点");say("都记吧");say("两件事都记")
    precondition(s.tasks.count==2 && s.tasks[1].time=="06:00")
    print("OK: reassign budget, undo both edits, switch topics, revise an ordered draft and repeat confirmation")
    reset();say("明天开会，晚上跟同学吃饭");say("预算80");say("都记下来")
    precondition(s.tasks.count==2 && s.tasks.last?.taskBudget==8000)
    s.send("undo");precondition(s.tasks.isEmpty)
    say("明天开会之后去买菜");say("只记第二件")
    precondition(s.tasks.map(\.text)==["去买菜"])
    say("预算 36");precondition(s.tasks.first?.taskBudget==3600)
    s.book.dialogue?.touched=Date().addingTimeInterval(-1000)
    say("预算 57");precondition(s.tasks.first?.taskBudget==3600)
    reset();say("明天开会后要和朋友聚餐");say("算了");say("两件事都记")
    precondition(s.tasks.isEmpty)
    print("OK: budget in draft, atomic undo, partial save, stale and cancelled context")
    reset();say("Tomorrow run then dinner with friends");say("save both");say("budget 85")
    precondition(s.tasks.count==2 && s.tasks.last?.taskBudget==8500)
    for phrase in ["今天考试之后和朋友聚餐了","如果明天先上课再吃饭","今天考试后要和朋友聚餐吗？","三天后要去开会","明天下午三点后要去逛街"] {
        precondition(PlanLanguage.sequence(phrase,now:s.now)==nil)
    }
    print("OK: English shared date and exclusions for past, hypothetical, question and relative duration")
    reset();s.enableCloud(true)
    let original="校对初稿，联系印厂"
    let proposal=try CloudResult.tool("propose",#"{"actions":[{"kind":"task","text":"校对初稿"},{"kind":"task","text":"联系印厂"}]}"#)
    await model(original,.text("这 2 件需要排进待办吗？"))
    await model("两件事都记",proposal)
    let requests=await api.seen
    precondition(requests.last?.messages.contains{$0.content.contains("这 2 件")}==false)
    precondition(requests.last?.proChat==true && requests.last?.messages.contains{$0.content==original}==true)
    precondition(s.thread.review?.rows.map(\.text)==["校对初稿","联系印厂"] && s.tasks.isEmpty)
    s.send("yes");precondition(s.tasks.count==2)
    reset()
    await model("校对初稿",.text("要不要顺便联系印厂？"))
    await model("两件事都记",proposal)
    precondition(s.thread.review==nil && s.tasks.isEmpty)
    reset()
    await model(original,.text("好。"))
    await model("换个话题，聊聊猫吧",.text("你喜欢哪种猫？"))
    await model("都记下来",proposal)
    precondition(s.thread.review==nil && s.tasks.isEmpty)
    print("OK: Pro mock accepts a grounded previous user turn, rejects assistant additions and stale topics")
}

@MainActor private func confirmationChecks() throws {
    let s=Store(demo:true,personal:true)
    s.book.frequency=0;s.book.automaticFiling=true;s.book.entries=[];s.book.dialogue=nil;s.enableCloud(true)
    let bubble=Item(kind:.chat,text:"预算 100",mine:true,restricted:true)
    s.add(bubble)
    s.offline(bubble.text,Dialogue(lastMessage:bubble.id,anchor:bubble.id))
    let question=s.thread.lastReply
    precondition(s.thread.offersJournal && s.thread.asksToSave && s.thread.promptSource==bubble.id)
    s.send("yes")
    let reply=s.lastLine!
    precondition(s.item(question)==nil && reply.previewOrigin==bubble.id && reply.foldedStatus==true)
    let saved=s.item(bubble.id)!.receipt!
    precondition(saved.preview==reply.id && saved.targets.count==1)
    let page=s.filingItems(saved)[0]
    precondition(page.text==bubble.text && page.kind == .journal && page.confidential)
    precondition(s.book.entries.filter{$0.mine && $0.kind == .chat}.map(\.text)==[bubble.text])
    let restored=try JSONDecoder().decode(Book.self,from:JSONEncoder().encode(s.book))
    precondition(restored.entries.first{$0.id==bubble.id}?.receipt?.preview==reply.id)
    s.send("undo")
    precondition(s.item(bubble.id)?.receipt?.preview==reply.id && s.item(bubble.id)?.receipt?.undone==true && s.item(page.id)==nil)
    print("OK: journal one-step save, no synthetic command, in-place preview, reload, undo")

    s.book.entries=[];s.book.dialogue=nil;s.enableCloud(false)
    func say(_ line:String){s.composer=line;s.send()}
    say("写进日记 今天看到一片粉色的云")
    precondition(s.thread.asksToSave)
    let initial=s.thread.lastMessage
    s.send("yes")
    precondition(s.lastLine?.previewOrigin==initial && s.item(initial)?.receipt?.targets.count==1)
    say("我想买灰毛衣")
    let wish=s.thread.lastMessage
    precondition(s.thread.asksToSave)
    s.send("no")
    precondition(s.item(wish)?.receipt==nil && !s.book.entries.contains{$0.kind == .wish})
    say("明天寄书，后天开会")
    let start=s.thread.lastMessage
    s.send("yes")
    precondition(s.lastLine?.previewOrigin==start && s.item(start)?.receipt?.targets.count==2)
    say("今天午饭花了38元");say("不对，是36元")
    let expense=s.thread.lastMessage
    s.send("yes")
    precondition(s.lastLine?.previewOrigin==expense && s.book.entries.last{$0.kind == .expense}?.cents==3600)
    print("OK: explicit journal, cancel wish, batch and expense correction share one confirmation surface")
}

@MainActor private func knowledgeChecks()async throws{
    let s=Store(demo:true,personal:true)
    s.book.frequency=0;s.book.automaticFiling=true;s.studio.useProChat=true
    let api=Stub();s.provider=api;s.enableCloud(true)
    func say(_ line:String){s.composer=line;s.send()}
    func reset(){s.book.entries=[];s.book.dialogue=nil;s.cloudContext=MasterContext()}
    func readings()->[Item]{s.book.entries.filter{$0.kind == .measure}}
    reset()
    say("昨晚九点半测的血糖 5.2 餐二吧？ 吃了面条")
    guard let draft=s.thread.queued else{preconditionFailure("expected measurement preview")}
    precondition(s.thread.lookup==nil && draft.time=="21:30" && sameDay(draft.date,shiftDay(s.now,-1)))
    precondition(draft.reading?.note=="吃了面条" && draft.reading?.afterMinutes==120 && draft.reading?.tentative==true)
    say("昨晚九点半血糖5.2")
    precondition(s.thread.queued?.id==draft.id && s.thread.queued?.reading==draft.reading && readings().isEmpty)
    say("不对，餐后三小时");precondition(s.thread.queued?.reading?.afterMinutes==180)
    s.send("yes")
    precondition(readings().count==1 && s.lastLine?.previewOrigin != nil && readings()[0].readingPhase=="after")
    precondition(readings()[0].numericUnit(1)=="mmol/L" && readings()[0].reading?.note=="吃了面条")
    say("刚才那次改成 5.6")
    precondition(s.thread.queued?.id==draft.id)
    s.send("yes")
    precondition(readings().count==1 && readings().first?.measure=="5.6")
    s.send("undo")
    precondition(readings().first?.measure=="5.2")
    say("我上周的平均血糖是多少？")
    precondition(s.thread.lookup != nil && s.thread.queued==nil && readings().count==1)
    print("OK: time-first reading, uncertainty, context merge, meal time, note, correction, undo and real lookup routing")
    reset();say("以后我说小蓝就是血糖");say("昨晚八点 小蓝 96 mg/dL 餐后")
    precondition(s.thread.queued?.time=="20:00" && s.thread.queued?.unit=="mg/dL")
    s.send("yes")
    let restored=try JSONDecoder().decode(Book.self,from:JSONEncoder().encode(s.book))
    precondition(restored.readingTerms?["小蓝"]=="血糖" && restored.entries.contains{$0.measure=="96" && $0.readingPhase=="after"})
    say("忘掉简称小蓝");precondition(s.book.readingTerms?["小蓝"]==nil)
    reset();say("今早七点半空腹量的血糖是 5.1");say("不对，应该是5.3");s.send("yes")
    precondition(readings().count==1 && readings()[0].measure=="5.3" && readings()[0].readingPhase=="fasting" && readings()[0].time=="07:30")
    reset();say("My blood glucose was 97 mg/dL at 8 pm yesterday after dinner")
    precondition(s.thread.queued?.readingPhase=="after" && s.thread.queued?.time=="20:00")
    s.send("no");precondition(readings().isEmpty)
    reset();say("刚称了下，体重 58.2 公斤");s.send("yes")
    precondition(readings().first?.unit=="kg" && readings().first?.numericMetric(0)==true)
    let calls=await api.seen
    precondition(calls.isEmpty)
    print("OK: opt-in shorthand, removal, reload, fasting, metric units, English, weight and zero outbound calls")
    reset()
    func turn(_ text:String,_ response:CloudResult)async{
        await api.set(response);say(text);await s.generation?.value
    }
    await turn("我在想要不要买一台小型投影仪。",.text("你打算放哪儿？"))
    let wish=try CloudResult.tool("propose",#"{"actions":[{"kind":"wish","text":"小型投影仪"}]}"#)
    await turn("帮我把刚才那个放进心愿单",wish)
    precondition(s.thread.queued?.kind == .wish && s.thread.queued?.text=="小型投影仪")
    s.send("yes");precondition(s.book.entries.filter{$0.kind == .wish}.count==1)
    reset()
    let session=try CloudResult.tool("outline",#"{"steps":["搭好支架","调整亮度","播放短片"]}"#)
    await turn("把放映准备拆成几步",session)
    let drop=try CloudResult.tool("plan",#"{"action":"exclude","index":2}"#)
    await turn("第二项暂时搁置",drop)
    precondition(s.thread.review?.picked.map(\.text)==["搭好支架","播放短片"] && s.tasks.isEmpty)
    s.send("yes");precondition(s.tasks.map(\.text)==["搭好支架","播放短片"])
    for bad in [#"{"action":"delete","index":2}"#,#"{"action":"move","index":1}"#,#"{"action":"include","index":8}"#,#"{"action":"read","index":0,"id":"custom"}"#] {
        precondition((try? CloudResult.tool("plan",bad))==nil)
    }
    precondition(ChatVoice.readable("[Local action: completed a task.]").isEmpty)
    print("OK: earlier user span for wish, validated ordinal edits, blocked unsupported actions and internal status text")
    reset()
    await turn("约朋友第一次见面，茶馆还是野餐哪个更放松？",.text("茶馆，聊累了可以续茶。"))
    precondition(s.thread.lookup==nil && s.lastLine?.text.contains("续茶")==true)
    reset()
    say("明天要去修窗帘");s.send("yes")
    guard let task=s.tasks.first,let start=task.day else{preconditionFailure("Expected dated task")}
    let change=try CloudResult.tool("plan",#"{"action":"move","index":1,"when":"往后推两天"}"#)
    await turn("这件事往后推两天",change)
    precondition(s.thread.pending?.item==task.id && s.item(task.id)?.day==start)
    s.send("yes")
    precondition(s.tasks.count==1 && sameDay(s.item(task.id)!.day!,shiftDay(start,2)))
    let finish=try CloudResult.tool("plan",#"{"action":"finish","index":1}"#)
    await turn("这件提前做完啦，帮我勾一下",finish)
    precondition(s.thread.pending?.done==true && s.item(task.id)?.done==false)
    s.send("yes")
    precondition(s.item(task.id)?.done==true)
    s.send("undo")
    precondition(s.item(task.id)?.done==false)
    print("OK: opinion vs. data lookup, anchored relative shift, finish with review and undo")
    reset()
    say("以后我说小青就是血糖")
    say("小青5.4 餐一");say("是的")
    precondition(readings().count==1 && readings().first?.reading?.tentative==false)
    let before=await api.seen.count
    say("我最近小青的变化怎么样？");await s.generation?.value
    let after=await api.seen.count
    precondition(before==after)
    print("OK: confirmed ambiguity cleared, custom health terminology blocked from cloud outside capture")
    reset()
    await turn("A walk or a pottery class, which sounds better?",.text("I'd pick the class."))
    let selected=try CloudResult.tool("propose",#"{"actions":[{"kind":"task","text":"pottery class","when":"周六"}]}"#)
    await turn("选室内的，周六吧",selected)
    precondition(s.thread.pending?.title=="pottery class" && s.tasks.isEmpty)
    s.send("yes");precondition(s.tasks.count==1)
    reset()
    let lamp=try CloudResult.tool("propose",#"{"actions":[{"kind":"buy","text":"蓝色台灯"}]}"#)
    await turn("我想在书桌上放一盏蓝色台灯，你觉得呢",.text("挺好。"))
    await turn("替我留个心愿吧",lamp)
    precondition(s.thread.queued?.file?.desk=="buy")
    s.send("yes")
    precondition(s.book.entries.filter{$0.kind == .wish}.count==1 && !s.book.entries.contains{$0.kind == .expense})
    print("OK: cross-language date binding and wishlist subtype, no spending")
    reset()
    let initialCount=await api.seen.count
    await api.failNext(1)
    await turn("把蓝色台灯放到我的愿望清单里吧。谢谢！",lamp)
    let retried=await api.seen
    precondition(retried.count==initialCount+2 && retried.last?.messages.last?.content==retried[initialCount].messages.last?.content && s.thread.queued?.text=="蓝色台灯")
    precondition(!s.book.entries.contains{$0.kind == .wish})
    s.send("no")
    reset()
    await api.failNext(2)
    await turn("把蓝色台灯放到我的愿望清单里吧。谢谢！",lamp)
    let limited=await api.seen.count
    precondition(limited==initialCount+4 && s.thread.queued==nil && !s.book.entries.contains{$0.kind == .wish})
    print("OK: malformed response retries once with the same filtered request and no silent write")
    reset()
    let dated=try CloudResult.tool("propose",#"{"actions":[{"kind":"task","text":"和同事去排练","when":"周四"}]}"#)
    guard case .propose(let proposals)=dated,let p=proposals.first else{preconditionFailure("Invalid test action")}
    let context=MasterContext()
    for bad in ["和同事周四不去排练","和同事说好不在周四去排练","和同事周四周四去排练","和同事周四去旅行"] {
        precondition(context.datedTitle(p,source:bad,masked:bad,now:s.now)==nil)
    }
    await turn("我和同事约好了周四去排练。先记到待办。",dated)
    precondition(s.thread.pending?.title=="和同事约好了周四去排练" && s.tasks.isEmpty)
    s.send("yes")
    precondition(s.tasks.count==1 && s.tasks.first?.text=="和同事约好了周四去排练")
    print("OK: restore verified full title with a date inside, reject arbitrary omissions, ambiguity and negation")
}

private actor SampleSearch:KnowledgeService {
    var terms=[String]()
    var pause=false
    func hold(){pause=true}
    func search(_ query:String,mode:SearchChannel,personal:Bool)async throws->[KnowledgeSource] {
        terms.append(query)
        if pause{try? await Task.sleep(nanoseconds:250_000_000)}
        return [KnowledgeSource("Library bookbinding","https://doi.org/10.1/test","An example about binding.")!]
    }
}
@MainActor private func libraryChecks()async throws{
    let fm=FileManager.default
    let root=fm.temporaryDirectory.appendingPathComponent("LifeReset-"+UUID().uuidString,isDirectory:true)
    defer{try? fm.removeItem(at:root)}
    let s=Store(testFolder:root,personal:true)
    let api=SampleSearch()
    s.knowledgeClient=api;s.book.frequency=0;s.book.name="Nori";s.knowledgeActive=true
    func say(_ text:String){s.composer=text;s.send()}
    let original=Item(kind:.wish,text:"学装帧",date:s.now,mine:true,file:Detail(desk:"learn"))
    let second=Item(kind:.clips,text:"PRIVATE_SNIPPET 装帧教程",date:s.now,mine:true,file:Detail(desk:"board"))
    s.add(original)
    s.add(Item(kind:.clips,text:"装帧",date:shiftDay(s.now,-92)))
    s.add(Item(kind:.journal,text:"装帧"))
    s.add(Item(kind:.clips,text:"装帧",hidden:true))
    s.add(Item(kind:.clips,text:"装帧",restricted:true))
    s.add(Item(kind:.measure,text:"装帧"))
    let hidden=Item(kind:.clips,text:"装帧",hidden:true)
    s.add(hidden);s.add(Item(kind:.clips,text:"装帧",link:hidden.id))
    precondition(s.knowledgeInterests().isEmpty)
    s.add(second)
    for _ in 1...2{s.add(Item(kind:.people,text:"dinner",date:s.now,person:"Mina",stage:2,file:Detail(desk:"visit")))}
    let groups=s.knowledgeInterests()
    precondition(groups.count==1 && groups.first?.items.count==2 && groups[0].id=="Bookbinding")
    precondition(!s.publicTermAllowed("Nori") && !s.publicTermAllowed("Mina") && !s.publicTermAllowed("昨晚血糖") && !s.publicTermAllowed("http://a.example") && s.publicTermAllowed("陶艺"))
    let model=Stub();s.provider=model;s.enableCloud(true)
    say("你对我了解多少？")
    precondition(s.lastLine?.text.contains("装帧")==true && s.lastLine?.text.contains("Mina")==true && s.lastLine?.restricted==true)
    let prior=await model.seen
    precondition(prior.isEmpty)
    print("OK: local interests, visit counts, private origins, old records, names, no model upload")
    s.refreshKnowledge()
    precondition(s.knowledgeJob==nil)
    s.setKnowledgeMode(.papers);s.refreshKnowledge()
    precondition(s.knowledgeJob==nil && s.knowledge.pages.isEmpty)
    s.knowledge.automatic=true;s.refreshKnowledge()
    await s.knowledgeJob?.value
    let calls=await api.terms
    precondition(calls==["Bookbinding"] && s.knowledge.pages.count==1 && s.publicContext("装帧")==nil)
    s.refreshKnowledge()
    precondition(s.knowledgeJob==nil)
    s.knowledge.lastTry=Date.distantPast
    s.refreshKnowledge()
    precondition(s.knowledgeJob==nil)
    s.knowledge.share=true
    precondition(s.publicContext("装帧")?.contains("Library bookbinding")==true && s.publicContext("摄影")==nil)
    await model.set(.text("可以先试一本小册子。"))
    say("你觉得装帧如何入门？");await s.generation?.value
    let sent=await model.seen
    let context=sent.last?.messages.map(\.content).joined(separator:" ") ?? ""
    precondition(sent.last?.toolsAllowed==false && context.contains("Library bookbinding") && !context.contains("PRIVATE_SNIPPET") && !context.contains("Mina"))
    say("我的装帧知识库");precondition(s.lastLine?.text.contains("Library bookbinding")==true && s.lastLine?.restricted==true)
    s.send("knowledge");precondition(s.panel == .knowledge);s.panel=nil
    print("OK: two opt-ins, one fixed term, rate limit, seven-day refresh, explicit question, read-only model context")
    let page=s.knowledge.pages[0]
    let fresh=try JSONDecoder().decode(Book.self,from:Data(contentsOf:s.url!))
    precondition(fresh.library?.pages==[page])
    s.update(second.id){$0.hidden=true}
    precondition(s.knowledgeInterests().isEmpty && s.publicContext("装帧")==nil)
    s.update(second.id){$0.hidden=false}
    await api.hold()
    s.refreshKnowledge(groups[0].topic)
    let job=s.knowledgeJob
    s.forgetKnowledge(groups[0].topic);await job?.value
    precondition(s.knowledge.pages.isEmpty && s.knowledgeInterests().isEmpty && !s.knowledgeBusy)
    print("OK: restart, hide, forget and late search result dropped")
    s.add(Item(kind:.note,text:"藏书票手册",file:Detail(desk:"reading",tag:"藏书票")))
    s.add(Item(kind:.clips,text:"一个想试的周末项目",file:Detail(desk:"board",tag:"藏书票")))
    guard let suggestion=s.knowledgeInterests().first(where:{$0.topic.cn=="藏书票"}) else{preconditionFailure("Missing personal tag")}
    precondition(suggestion.localOnly && suggestion.items.count==2)
    s.refreshKnowledge(suggestion.topic);precondition(s.knowledgeJob==nil)
    s.knowledge.subscriptions=["藏书票"]
    precondition(s.knowledgeInterests().contains{$0.topic.cn=="藏书票" && $0.pinned && !$0.localOnly})
    s.refreshKnowledge(suggestion.topic)
    await s.knowledgeJob?.value
    let afterPin=await api.terms
    precondition(afterPin.last=="藏书票")
    s.forgetKnowledge(suggestion.topic)
    precondition(!s.knowledgeInterests().contains{$0.topic.cn=="藏书票"})
    print("OK: live custom tag and media evidence remain local until explicit subscription")
    let network=try PublicSearch.request("陶艺",mode:.web,key:"tvly-test-fixture")
    let payload=String(data:network.httpBody!,encoding:.utf8)!
    precondition(network.url?.host=="api.tavily.com" && payload.contains("陶艺") && !payload.contains("tvly-") && !payload.contains("Nori"))
    let fixture=Data(#"{"results":[{"title":"<b>Intro</b>","url":"https://example.org/article","content":"a"},{"title":"Intro","url":"https://example.org/2"},{"title":"No","url":"file:///tmp/a"}]}"#.utf8)
    let hits=try PublicSearch.decode(fixture,mode:.web)
    precondition(hits.count==1 && hits.first?.title=="Intro")
    let paper=Data(#"{"message":{"items":[{"DOI":"10.100/test","title":["Example"],"publisher":"Press","issued":{"date-parts":[[2023]]},"abstract":"<p>Intro</p>"}]}}"#.utf8)
    let papers=try PublicSearch.decode(paper,mode:.papers)
    precondition(papers.count==1 && papers.first?.publication?.contains("2023")==true && papers.first?.excerpt=="Intro")
    print("OK: HTTPS sources, duplicate removal, Crossref metadata and simulated Tavily key isolation")
    s.knowledge.subscriptions=["陶艺"];s.knowledge.pages=[page];s.composer="pending"
    let demo=Store(testFolder:root)
    demo.book.name="Sample";let name=try demo.files.add(Data([4]))
    let media=try s.files.add(Data([6]))
    let dir=s.url!.deletingLastPathComponent()
    for v in 1...2 {try Data([0]).write(to:dir.appendingPathComponent("preview-v\(v).json"))}
    let cache=root.appendingPathComponent("Cache")
    try fm.createDirectory(at:cache,withIntermediateDirectories:true)
    for file in ["incoming-master.txt","incoming-master-personal.txt"] {try Data([2]).write(to:cache.appendingPathComponent(file))}
    var keys=[String]()
    s.eraseSpaces(both:false,cache:cache){flag,key in keys.append(String(flag)+key.rawValue)}
    precondition(keys==["truedeepseek","truetavily"] && !s.inUse && s.composer=="" && s.eraseReport=="已清空。")
    s.add(original)
    let again=Store(testFolder:root,personal:true)
    precondition(again.book.entries.isEmpty && again.book.library==nil && again.book.name=="" && !again.remoteEnabled && again.rules.isEmpty)
    precondition(!fm.fileExists(atPath:again.files.url(media)!.path) && fm.fileExists(atPath:demo.files.url(name)!.path))
    precondition(!fm.fileExists(atPath:cache.appendingPathComponent("incoming-master-personal.txt").path) && fm.fileExists(atPath:cache.appendingPathComponent("incoming-master.txt").path))
    precondition(!fm.fileExists(atPath:dir.appendingPathComponent("preview-v1.json").path) && !fm.fileExists(atPath:dir.appendingPathComponent("preview-v2.json").path))
    print("OK: erased personal space, empty on reboot, stale writes, legacy files, attachments, shortcuts and isolated keys")
    again.book.name="keep";again.leaveSpace()
    demo.eraseSpaces(both:false,cache:cache){_,_ in}
    let blankDemo=Store(testFolder:root)
    let kept=Store(testFolder:root,personal:true)
    precondition(blankDemo.book.entries.isEmpty && kept.book.name=="keep")
    kept.leaveSpace()
    blankDemo.book.name="one";keys=[]
    blankDemo.eraseSpaces(both:true,cache:cache){flag,key in keys.append(String(flag)+key.rawValue)}
    let first=Store(testFolder:root,personal:false)
    let secondSpace=Store(testFolder:root,personal:true)
    precondition(keys.count==4 && first.book.entries.isEmpty && secondSpace.book.entries.isEmpty && first.book.name=="" && secondSpace.book.name=="")
    first.eraseSpaces(both:false,cache:cache){_,_ in throw MasterFailure.vault}
    precondition(first.eraseReport?.contains("部分")==true)
    print("OK: sample-only reset leaves nested personal data, both-space reset and partial failure warning")
}
