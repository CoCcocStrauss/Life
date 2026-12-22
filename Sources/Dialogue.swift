import SwiftUI

// References and a small, expiring draft. Original records stay in Book.entries.
struct Dialogue:Codable {
    var weather:Weather?
    var outfit:String?
    var option:Int?
    var topic=""
    var source:UUID?
    var person:String?
    var scope:Kind?
    var query:String?
    var day:Date?
    var track:UUID?
    var matches:[UUID]?
    var pending:Proposal?
    var queued:Item?
    var beforeReview:Item?
    var meal:Item?
    var existingMeal:Bool?
    var filingOrigin:UUID?
    var review:FilingReview?
    var lookup:AtlasPlan?
    var lastReport:AtlasPlan?
    var undo:Correction?
    var choices:[String]?
    var lastMessage:UUID?
    var lastReply:UUID?
    var anchor:UUID?
    var touched=Date()
    var listening=false
    var turn=0
    var planFocus:PlanFocus?
    var sideAction:String? {
        if choices==["undo"],undo?.receiptOrigin==nil,undo != nil {return "undo"}
        if choices==["no"] {return "no"}
        return nil
    }
    var offersJournal:Bool {choices?.contains("diary")==true && pending==nil && queued==nil && review==nil}
    var asksToSave:Bool {offersJournal || choices==["yes","no"] && (pending != nil || queued != nil || review != nil)}
    var promptSource:UUID? {review?.origin ?? filingOrigin ?? (offersJournal ? anchor ?? lastMessage:nil)}
}
struct Proposal:Codable {
    var kind:Kind = .task
    var item:UUID?
    var title:String
    var day:Date?
    var time=""
    var track:UUID?
    var origin:UUID?
    var done:Bool?
    var remind=false
    var original:Item?
    var companion:String?
    var taskBudget:Int?
}
struct Correction:Codable {
    var original:Item?
    var saved:Item
    var createdVisit:Item?
    var companions:[Item]?
    var receiptOrigin:UUID?
    var reassignedFrom:Item?
    var restoredTask:Item?
}
extension String {
    var clean:String {trimmingCharacters(in:.whitespacesAndNewlines)}
    var folded:String {folding(options:[.caseInsensitive,.diacriticInsensitive,.widthInsensitive],locale:Locale(identifier:"en_US")).lowercased()}
    var speech:String {
        folded.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn:"。！？!?,，.～~")))
    }
    func hasAny(_ words:[String])->Bool {words.contains(where:contains)}
    func match(_ pattern:String)->[String]? {
        guard let regex=try? NSRegularExpression(pattern:pattern,options:[.caseInsensitive]),
              let hit=regex.firstMatch(in:self,range:NSRange(startIndex...,in:self)) else{return nil}
        return (0..<hit.numberOfRanges).map{i in Range(hit.range(at:i),in:self).map{String(self[$0])} ?? ""}
    }
    func dropPattern(_ pattern:String)->String {
        replacingOccurrences(of:pattern,with:"",options:[.regularExpression,.caseInsensitive]).clean
    }
    func brief(_ n:Int=38)->String {
        let s=replacingOccurrences(of:"\n",with:" ")
        return s.count>n ? String(s.prefix(n))+"…":s
    }
}

struct Moment {
    var date:Date?
    var clock:String?
    var rest:String
    var invalid=false
    static func number(_ v:String)->Int? {
        if let n=Int(v) {return n}
        if v=="两" {return 2}
        let digits=Array("零一二三四五六七八九")
        let parts=v.components(separatedBy:"十")
        func digit(_ part:String)->Int? {part.count==1 ? digits.firstIndex(of:part.first!):nil}
        if parts.count==2,let a=parts[0].isEmpty ? 1:digit(parts[0]),let b=parts[1].isEmpty ? 0:digit(parts[1]) {return a*10+b}
        return digit(v)
    }
    init(_ raw:String,now:Date){
        rest=raw
        let lower=raw.speech
        let cal=Calendar.current
        let dayTokens:[([String],Int)]=[(["大后天"],3),(["后天","day after tomorrow"],2),(["明天","明早","明晚","明儿","tomorrow"],1),(["今天","今日","今晚","今早","现在","today","tonight"],0),(["昨天","昨日","昨晚","yesterday"],-1),(["前天"],-2)]
        for (tokens,n) in dayTokens {
            if let token=tokens.first(where:lower.contains) {
                date=shiftDay(now,n)
                rest=rest.replacingOccurrences(of:token,with:"",options:.caseInsensitive)
                break
            }
        }
        if date==nil,let part=raw.match(#"(下周|这周|周|星期|下星期|本周)([一二三四五六日天])"#) {
            let dow=Array("一二三四五六日天").firstIndex(of:part[2].first!) ?? 0
            let curr=(cal.component(.weekday,from:now)+5)%7
            var diff=min(6,dow)-curr
            if part[1].hasPrefix("下") || (diff<0 && ["周","星期"].contains(part[1])) {diff+=7}
            date=shiftDay(now,diff);rest=rest.replacingOccurrences(of:part[0],with:"")
        }
        if date==nil,let parts=raw.match(#"([0-9]{1,2})月([0-9]{1,2})[号日]"#),
           let m=Int(parts[1]),let d=Int(parts[2]) {
            var components=cal.dateComponents([.year],from:now)
            components.month=m;components.day=d
            if let stamp=cal.date(from:components),cal.component(.month,from:stamp)==m,cal.component(.day,from:stamp)==d {
                date=stamp<dayStart(now) ? cal.date(byAdding:.year,value:1,to:stamp):stamp
            } else {invalid=true}
            rest=rest.replacingOccurrences(of:parts[0],with:"")
        }
        if let part=rest.match(#"([0-9一二三四五六七八九十两]+)\s*分钟后|in\s+(\d+)\s*min(?:ute)?s?"#),let n=Self.number(part[1]+part[2]),n>0,n<=1440 {
            let d=now.addingTimeInterval(Double(n*60))
            date=d;clock=clockLabel(cal.component(.hour,from:d)*60+cal.component(.minute,from:d))
            rest=rest.replacingOccurrences(of:part[0],with:"")
            return
        }
        let pattern=#"(?:at\s+)?([0-9一二三四五六七八九十两零]{1,3})(?:[:：]([0-9]{1,2})|[点时](半|[0-9]{1,2}分?)?|\s*(?=am\b|pm\b))\s*(am\b|pm\b)?"#
        if let part=rest.match(pattern),var hour=Self.number(part[1]) {
            let minute=part[3]=="半" ? 30:Int((part[2]+part[3]).replacingOccurrences(of:"分",with:"")) ?? 0
            if lower.hasAny(["下午","傍晚","晚上","明晚","今晚","中午","tonight"]) || part[4].lowercased()=="pm" {
                if hour<12 {hour+=12}
            } else if hour==12 && (lower.hasAny(["凌晨","上午"]) || part[4].lowercased()=="am") {hour=0}
            if hour>23 || minute>59 {invalid=true}
            else {clock=clockLabel(hour*60+minute)}
            rest=rest.replacingOccurrences(of:part[0],with:"").dropPattern("下午|中午|早上|傍晚|晚上|上午|凌晨")
        }
        rest=rest.clean
    }
}
extension Store {
    var thread:Dialogue {
        get {book.dialogue ?? Dialogue()}
        set {book.dialogue=newValue}
    }
    func initialCompact(_ ids:[UUID])->Bool {
        guard let v=item(ids.first) else{return false}
        return v.kind == .task || v.kind == .expense || v.kind == .journal || v.kind == .application || v.kind == .places || v.kind == .care || v.file?.desk=="stock" || v.kind == .measure || v.kind == .wish || v.kind == .outfit || v.breathing != nil || v.checkInMood != nil || v.file?.desk=="closet" || v.file?.desk.isMedia==true
    }
    var lastLine:Item? {book.entries.last{$0.kind == .chat}}
    func respond(_ text:String,_ enText:String,_ state:Dialogue,buttons:[String]=[],reference:UUID?=nil,filed:[UUID]=[],compact:Bool=false){
        var d=state
        var r=Item(kind:.chat,text:text,english:enText)
        r.reference=reference
        if d.topic=="moneyPlan" {r.restricted=true}
        if item(d.lastMessage)?.restricted==true || item(reference)?.confidential==true || d.queued?.confidential==true {r.restricted=true}
        if (d.topic=="weather" || d.topic=="outfit"),d.weather?.city != nil,text.contains("°C"){r.weatherSource=true}
        if !filed.isEmpty, filed.allSatisfy({item($0)?.kind == .task}) {
            if filed.count==1,let prior=book.dialogue,let group=prior.planFocus,prior.pending?.item==filed.first,group.ids.contains(filed[0]){
                d.planFocus=PlanFocus(ids:group.ids)
            }else{d.planFocus=PlanFocus(ids:filed)}
        } else if d.planFocus?.reply != nil {d.planFocus=nil}
        d.planFocus?.reply=r.id
        d.choices=buttons;d.lastReply=r.id;d.touched=Date()
        var copy=book
        if let id=d.lastMessage,let i=copy.entries.lastIndex(where:{$0.id==id && $0.mine && $0.kind == .chat}),copy.entries[i].handledBy==nil || completingWith != nil {
            copy.entries[i].handledBy=completingWith ?? "local"
        }
        if completingWith==nil,let prior=book.dialogue,prior.pending != nil || prior.review != nil || prior.queued != nil,
           !filed.isEmpty || d.pending != nil || d.queued != nil || d.review != nil {
            cloudContext.advance(from:prior.lastReply,to:r.id)
        }
        // An edited question supersedes its previous version. A substantive
        // chat reply with an optional filing suggestion stays in the transcript.
        if let prior=book.dialogue,prior.asksToSave,prior.topic != "chat",
           d.asksToSave && (d.promptSource==prior.promptSource || (prior.review?.rows.map(\.text)==d.review?.rows.map(\.text) && d.review != nil)),
           let i=copy.entries.lastIndex(where:{$0.id==prior.lastReply && !$0.mine}) {
            copy.entries[i].foldedStatus=true
        }
        var replacing:Int?
        if !filed.isEmpty,let origin=d.filingOrigin ?? d.lastMessage {
            attachReceipt(in:&copy,origin:origin,targets:filed)
            if let i=copy.entries.lastIndex(where:{$0.id==origin && $0.receipt?.undone==false}) {
                // Keep the original message as the source for Atlas and undo.
                // Replace the matching question with one live preview.
                if let prior=book.dialogue,(prior.asksToSave || prior.topic=="guestPrompt"),prior.promptSource==origin,
                   let index=copy.entries.lastIndex(where:{$0.id==prior.lastReply && !$0.mine && $0.kind == .chat}) {
                    if prior.topic != "guestPrompt" && !(prior.review?.allowChange==true && prior.topic=="chat") {
                        if lastLine?.id==prior.lastReply {replacing=index}
                        else {copy.entries[index].foldedStatus=true}
                    }
                    copy.entries[i].receipt?.preview=r.id
                    r.previewOrigin=origin
                }
                if r.previewOrigin==nil,state.topic=="record",origin==d.lastMessage,initialCompact(filed) {
                    copy.entries[i].receipt?.preview=r.id
                    r.previewOrigin=origin
                }
                if compact || (state.topic=="record" && (r.previewOrigin != nil || filed.count==1 && initialCompact(filed))) {
                    if let index=copy.entries.lastIndex(where:{$0.id==d.lastMessage && $0.id != origin && $0.mine}),
                       MeetupWords.affirmative(copy.entries[index].text) {
                        copy.entries[index].foldedStatus=true
                    }
                    r.foldedStatus=true
                    d.choices=[]
                }
            }
            d.undo?.receiptOrigin=origin
            d.filingOrigin=nil
            if filed.contains(where:{item($0)?.confidential==true}){r.restricted=true}
        } else if d.pending==nil && d.queued==nil && d.review==nil {d.filingOrigin=nil}
        if let prior=book.dialogue,prior.planFocus?.pendingAmount != nil,
           d.planFocus?.budgetOn != nil,lastLine?.id==prior.lastReply {
            replacing=copy.entries.lastIndex(where:{$0.id==prior.lastReply && !$0.mine})
        }
        if replacing==nil,let prior=book.dialogue,prior.asksToSave,
           !d.asksToSave,filed.isEmpty,lastLine?.id==prior.lastReply,
           !(prior.review?.allowChange==true && prior.topic=="chat"){
            replacing=copy.entries.lastIndex(where:{$0.id==prior.lastReply && !$0.mine})
        }
        if let replacing {copy.entries[replacing]=r}
        else {copy.entries.append(r)}
        copy.dialogue=d
        book=copy
        fragment=""
        arriving=nil
    }
    func dayLabel(_ day:Date,_ en:Bool)->String {
        if sameDay(day,now) {return en ? "Today":"今天"}
        if sameDay(day,shiftDay(now,1)) {return en ? "Tomorrow":"明天"}
        if sameDay(day,shiftDay(now,-1)) {return en ? "Yesterday":"昨天"}
        return shortDate(day,en)
    }
    func line(_ action:String)->String {
        let all:[String:[String]]=[
            "moneyPlan":["财务计划","Money plan"],"payments":["看账本","Payments"],
            "buildTogether":["一起整理","Organize"],"talked":["聊过了","Discussed"],"laterMeet":["下回再说","Next time"],"seeMeet":["约见","Meetup"],
            "exercise":["记运动","Log exercise"],"review":["回顾","Review"],"restToday":["今天歇歇","Rest today"],"pauseSeven":["暂停一周","Pause a week"],
            "laterHello":["下周再说","Next week"],"skipHello":["不再提","Skip this"],
            "saveFit":["存这套","Save this"],"otherFit":["换一套","Another"],"cold":["我怕冷","I run cold"],"fit":["穿什么","Outfit"],"retryWeather":["再试一次","Retry"],
            "knowledge":["知识库","Knowledge"],"retryChat":["再试一次","Try again"],
            "yes":["就这样","Yes"],"no":["算了","Cancel"],"undo":["撤销","Undo"],
            "prev":["再上一次","Earlier"],"sum":["一共多少","Total"],"today":["今天呢","Today"],
            "tomorrow":["明天呢","Tomorrow"],"read":["看原文","Open"],"more":["还有呢","More"],
            "diary":["记到日记","Journal"],"task":["转待办","Make task"],"change":["改到明天","Tomorrow instead"],
            "quiet":["低电量","Low power"],"back":["恢复正常","Back to normal"],
            "next":["下一件","Next"],"done":["做完了","Done"],"ok":["好","Okay"],
            "plan":["看日程","See plan"],"switch":["换一件","Another"],"recent":["上次聊到哪了","Last time"],
            "listen":["先听我说","Just listen"],"leave":["先放着","Leave it"]
        ]
        return all[action]?[en ? 1:0] ?? action
    }
    func send(_ action:String?=nil) {
        if action=="knowledge" {push(.knowledge);return}
        if action=="retryChat" {
            let d=thread
            guard waitingFor==nil,lastLine?.id==d.lastReply,let original=item(d.lastMessage),
                  original.kind == .chat,original.mine else{return}
            modelRestUntil = .distantPast
            generateConversation(original.text,d)
            return
        }
        let text=action.map{line($0)} ?? composer.clean
        guard !text.isEmpty else{return}
        if action==nil && editKind == .chat && !skipSyntax && !PersonalReading.decline(text.speech) && thread.pending==nil && thread.queued==nil,let d=shortWord(text){reviewWord(d);return}
        if action==nil {composer="";skipSyntax=false}
        if action==nil && editKind == .chat && WebClip.parse(text)==nil && text.contains("\n") && (text.match(#"(?m)^.{1,20}[：:]"#) != nil || text.contains("聊天记录")) {
            clip=text;panel = .capture;return
        }
        if fetchingReport != nil && (action=="yes" || (action==nil && MeetupWords.affirmative(text.speech))) {return}
        cancelLookup();clearGeneration();waitingFor=nil;arriving=nil
        var d=thread
        let old=d.lastMessage
        let linked=d.lastReply != nil && d.lastReply==lastLine?.id && Date().timeIntervalSince(d.touched)<900
        if !linked {d.planFocus=nil}
        if Date().timeIntervalSince(d.touched)>6*3600 {
            d=Dialogue();d.lastMessage=old
        }
        d.turn+=1
        if !sameDay(now,Date()) {tick()}
        var input=Item(kind:action==nil ? editKind:.chat,text:text,mine:true,track:action==nil && editKind != .chat ? composeTrack:nil)
        if input.kind != .chat {
            add(input)
            let bubble=Item(kind:.chat,text:input.text,mine:true,link:input.id,restricted:input.confidential)
            add(bubble)
            d=Dialogue(topic:"record",source:input.id,scope:input.kind,day:input.date,track:input.track,undo:Correction(saved:input),lastMessage:bubble.id)
            editKind = .chat
            if input.kind == .task {
                let title=track(input.track)
                respond((title.map{"放进「"+$0.title(false)+"」了。"} ?? "放进今天了。")+"还有 \(open.count) 件没划掉。",
                        (title.map{"Added to "+$0.title(true)+". "} ?? "Added to today. ")+"\(open.count) still open.",d,buttons:["change","done","undo"],reference:input.id,filed:[input.id])
            } else {
                respond(input.kind == .journal ? "写进今天的日记了。":"收好了。以后说个关键词就能找。",
                        input.kind == .journal ? "In today’s journal.":"Tucked away. You can find it by keyword.",d,buttons:["read","task","undo"],reference:input.id,filed:[input.id])
            }
            return
        }
        if action=="undo",d.undo != nil {
            _=handleProposal(text,text.speech,action,&d);return
        }
        if d.offersJournal,(action=="yes" || action=="diary" || action==nil && ["好","好的","是","就这样","记吧","记到日记","记进日记","存到日记","yes","ok","save to journal"].contains(text.speech)),
           let source=item(d.promptSource),source.mine,source.kind == .chat,!source.hidden,source.receipt==nil {
            d.pending=Proposal(kind:.journal,title:source.text,day:now,origin:source.id)
            d.filingOrigin=source.id
            if handleProposal(text,"确认","yes",&d){return}
        }
        if d.offersJournal && (action=="no" || action==nil && ["算了","不用了","不用","不了","不记","取消","no","cancel"].contains(text.speech)) {
            respond("好，不记。","Okay, no entry.",Dialogue(lastMessage:old));return
        }
        if d.lookup != nil,let reply=d.lastReply,action=="yes" || action==nil && MeetupWords.affirmative(text.speech) {
            runLookup(reply);return
        }
        if let draftQuery=d.lookup {
            d.lookup=nil
            if action==nil && text.speech.hasAny(["只看","以上","换成","改成","只算","按月","改为","only","instead","by month"]) {
                d.topic="report";d.lastReport=draftQuery
            }
            if action=="no" || ["算了","不查了","不用了","取消","cancel","no"].contains(text.speech){
                respond("好。","Okay.",Dialogue(lastMessage:old));return
            }
        }
        if action==nil,d.listening,SkillPolicy.explicitAction(text),!PersonalReading.decline(text.speech) {d.listening=false}
        let canRead=action==nil && !d.listening && book.automaticFiling != false
        if action==nil && PersonalReading.decline(text.speech) {
            input.restricted=true;add(input)
            let quiet=Dialogue(lastMessage:input.id)
            if text.speech.hasAny(["只想说说","just listen"]) {converse(text,text.speech,nil,quiet,old)}
            else {respond("好，就聊聊。","Okay, just chatting.",quiet)}
            return
        }
        if action==nil,!d.listening,!SkillPolicy.conversationOnly(text),let meal=sharedMeal(text){
            input.restricted=true;add(input);proposeMeal(meal,input:input.id);return
        }
        if d.topic=="stockChange",action=="yes" || action=="no" {
            if stockRequest(text,action,&d){return}
        }
        if d.review != nil,action=="yes" || action=="no" {
            if handleFilingReview(text.speech,action,&d){return}
        }
        if d.asksToSave || d.inlineSave != nil || d.topic=="captureReview" && d.queued != nil,action=="yes" || action=="no" {
            if handleProposal(text,text.speech,action,&d) {return}
            if guestReply(text,text.speech,action,&d){return}
            if lifeRequest(text,text.speech,action,&d){return}
        }
        let split=action==nil ? splitDinner(text):nil
        if split != nil || text.lowercased().hasAny(["预算","budget","哮喘","心悸","胃部不适","胸闷","夜醒","峰流速","asthma","sensations","血糖","症状","咨询","心理","就医","记账","花销","经期","报告","报销","密码","相处","恋爱","诊断","体温","血压","治疗","克服","therapy","glucose","symptom","password","expense"]) || WebClip.parse(text) != nil{input.restricted=true}
        // Shorthand stays private even when it occurs in a question, an
        // opt-out, or a turn that doesn't yield a valid measurement.
        if (book.readingTerms ?? [:]).keys.contains(where:text.folded.contains) ||
            text.folded.hasAny(["指尖糖","称重","weigh in","忘掉简称","删除简称","forget shorthand","mmol/l","mg/dl"]) {
            input.restricted=true
        }
        d.lastMessage=input.id
        add(input)
        let q=text.speech
        if action==nil {
            if canRead,readingTurn(text,d,linked:linked){return}
            if knowledgeQuestion(text,d){return}
            if canRead,remoteEnabled,SkillPolicy.explicitAction(text),PersonalReading.clauses(text).count>1,
               !input.confidential,d.queued==nil,d.pending==nil,d.review==nil,MasterContext.allowed(text),
               !PlanLanguage.groupSave(q),!SkillPolicy.wantsOutline(text) {
                var intent=Dialogue(topic:"chat",lastMessage:input.id,lastReply:d.lastReply)
                intent.turn=d.turn;generateConversation(text,intent);return
            }
            if canRead,!SkillPolicy.conversationOnly(text),!SkillPolicy.wantsOutline(text) {
                if linked,continuePlan(text,&d){return}
                if d.queued==nil,let rows=PlanLanguage.sequence(text,now:now) {
                    presentSequence(rows,origin:input.id,previous:linked ? d.review:nil)
                    return
                }
            }
            if reviseDraft(text,&d){return}
            if !d.listening,remoteEnabled,SkillPolicy.wantsOutline(text) {
                d=Dialogue(topic:"outline",lastMessage:input.id,lastReply:d.lastReply)
                generateConversation(text,d);return
            }
            let wantsAdvice=q.hasAny(["给点建议","你觉得呢","你说呢","怎么办","怎么做","建议一下","what do you think","advice now"])
            if wantsAdvice || q.hasAny(["天气","几度","温度","穿什么","weather","temperature","what to wear"]){d.listening=false}
            if linked,canRead,bridgeTurn(text,d) {return}
            let discussion=SkillPolicy.conversationOnly(text) && (!companyQuestion(q) || q.hasAny(["假设","如果","小说","写一段","what if"]))
            if (discussion || d.listening) && !q.hasAny(["退出低电量","恢复正常","退出倾听","不用听了","stop listening"]) {
                d.pending=nil;d.queued=nil;d.lookup=nil;d.review=nil;d.filingOrigin=nil;d.meal=nil;d.beforeReview=nil
                d.topic="chat";d.anchor=input.id
                if remoteEnabled {generateConversation(text,d)}
                else{converse(text,q,action,d,old)}
                return
            }
            if ["退出倾听","不用听了","stop listening"].contains(q) {
                d.listening=false;respond("好。","Okay.",d);return
            }
        }
        if (canRead || d.topic.hasPrefix("stock")),stockRequest(text,action,&d){return}
        if handleFilingReview(q,action,&d){return}
        if action=="moneyPlan" {push(.screen(.moneyPlan));return}
        if action=="payments" {push(.screen(.family("expense")));return}
        if action==nil,d.topic=="reportChoice",let prior=d.query,let name=atlasName(text.speech),case .plan(let resolved)=readAtlas(prior,previous:d.lastReport,chosen:name){
            presentLookup(resolved,for:input.id);return
        }
        if action==nil,split==nil,!d.listening,d.queued==nil,d.pending==nil,routeLookup(text,from:d){return}
        if split==nil && moneyQuestion(q) {
            update(input.id){$0.restricted=true}
            moneyReply(at:Date());return
        }
        if let split{saveFromChat(split,Dialogue(lastMessage:input.id),ask:true);return}
        if handleFollowup(q,action,d){return}
        if action=="read",let id=d.source,let m=item(id) {
            respond("这条。","This one.",d,reference:id);panel = .task(m.id);return
        }
        if action=="plan" || q=="看日程" {
            showDay();planDate=d.day ?? now
            respond("给你翻到这一天了。","Here’s that day.",d);return
        }
        if guestReply(text,q,action,&d){return}
        if action==nil,companyFollowup(q,&d){return}
        if handleProposal(text,q,action,&d) {return}
        if action==nil,companyQuestion(q) {suggestCompany(&d);return}
        if action=="diary" || action=="task" || ["加入待办吧","加入待办","加到待办","把这个加到待办","记到日记","记进日记","存到日记","转待办","转成待办","记下来","帮我记下来","make task","save to journal"].contains(q) {
            let target=(action=="task" || q.contains("待办") || q=="make task") ? Kind.task:Kind.journal
            guard let src=item(d.source ?? d.anchor ?? old) else {respond("想记哪句话？","Which line should I keep?",d);return}
            if src.kind==target || book.entries.contains(where:{$0.link==src.id && $0.kind==target}) {
                let saved=src.kind==target ? src:book.entries.first{$0.link==src.id && $0.kind==target}!
                d.source=saved.id;respond("已经有这条了，没再添一份。","Already saved. I kept just one.",d,buttons:["read"],reference:saved.id);return
            }
            var draft=Proposal(kind:target,title:src.display(en),day:now,track:active(src.track) ? src.track:nil,origin:src.id)
            if target == .task {draft.title=draft.title.brief(65)}
            propose(draft,d);return
        }
        if q.hasAny(["导入群聊","导入聊天","导入微信","import chat"]) {
            respond("贴文字或者选截图都行。","Paste messages or choose a screenshot.",d)
            panel = .capture;return
        }
        if canRead,d.queued==nil,d.pending==nil,localBatch(text,origin:input.id){return}
        if canRead,d.queued==nil,d.pending==nil,portalIntake(text,dialogue:d){return}
        if canRead,d.queued==nil,followFiling(text,dialogue:d){return}
        if canRead,d.queued==nil,readStatement(text,origin:input.id){return}
        if lifeRequest(text,q,action,&d){return}
        if action==nil,let proposal=spokenPlan(text,at:now,origin:input.id) {
            propose(proposal,Dialogue(lastMessage:input.id));return
        }
        if action==nil && (!remoteEnabled || q.hasAny(["衣柜里","衣柜有","穿了几次","每次穿","认识谁","想认识","上次","名字叫","叫什么","wardrobe","meet next","how many times","what did i name"])) && quickConversation(text,q,&d){return}
        if weatherRequest(text,q,action,d) {return}
        if handleRequests(text,q,action,&d) {return}
        if handleLookup(text,q,action,&d) {return}
        converse(text,q,action,d,old)
    }
}

struct InlineSave {
    var symbol:String
    var title:String
    var date:Date
    var time:String
    var isTask:Bool
}
extension Dialogue {
    var inlineSave:InlineSave? {
        guard choices==["yes","no"],review==nil,filingOrigin != nil else{return nil}
        if let p=pending,p.kind == .task,!p.remind,topic=="draft" {
            return InlineSave(symbol:p.done==true ? "checkmark.circle":"checklist",title:p.title+(p.companion.map{"  "+$0} ?? ""),date:p.day ?? touched,time:p.time,isTask:true)
        }
        if let m=queued,m.visitState == .met,topic=="captureReview",!m.attendees.isEmpty {
            return InlineSave(symbol:"person.2",title:(beforeReview?.visitState == .date ? "↻ ":"")+m.attendeeLabel,date:m.date,time:m.time,isTask:false)
        }
        return nil
    }
}
