import Foundation

extension SkillPolicy {
    static func creative(_ raw:String)->Bool{
        raw.speech.hasAny(["创作","虚构","小说","写个故事","举例","假设","翻译","写一段","写条","替我写","帮我写","怎么回复","润色","write a","draft a","translate","fiction","what if","imagine "])
    }
    static func isPlaceholder(_ value:String)->Bool {
        value.speech.match(#"^(?:它|那个|这个|刚才那个|前者|后者|这件事|那件事|(?:.{0,12})?[那这][个条项件桩]|(?:the )?.{0,20} one|it|that|this|those)$"#) != nil
    }
    static func explicitAction(_ raw:String)->Bool{
        let q=raw.speech
        if PersonalReading.decline(q) || creative(q) || q.hasAny(["不用改动","不需要记","先不记","不打算","不想加","别加","不要加","don't","do not "]) {return false}
        return PlanLanguage.referencesPrior(q) || q.match(#"(?:记|排|放|挪|收|加|做|列|留|转|存|建).{0,12}(?:待办|清单|愿望|心愿|日记|衣柜|收藏|日程|书单|行程|计划|片单)|(?:帮我|替我|给我|把|都|一起).{0,30}(?:记下|存下|排上|留着|收好|记上|收藏|安排|加上)|\b(?:add|keep|save|schedule|log|record)\b"#) != nil
    }
}

// The provider receives only slot numbers and their selection status. It cannot
// supply a database key, overwrite a title or issue a direct write.
struct PlanOperation:Equatable,Sendable {
    enum Op:String,CaseIterable {case read,exclude,include,only,move,finish,review}
    let op:Op
    let index:Int
    let when:String
    init?(_ json:[String:Any]){
        guard json.keys.allSatisfy({["action","index","when"].contains($0)}),
              let key=json["action"] as? String,let op=Op(rawValue:key),
              let i=json["index"] as? Int,(0...4).contains(i),
              json["when"]==nil || json["when"] is String else{return nil}
        self.op=op;index=i;when=(json["when"] as? String ?? "").clean
        if when.count>48 || (op == .move) != !when.isEmpty {return nil}
    }
    static var function:[String:Any]{
        let props:[String:Any]=[
            "action":["type":"string","enum":Op.allCases.map(\.rawValue)] as [String:Any],
            "index":["type":"integer","minimum":0,"maximum":4,"description":"Slot in the current list. 1-based. 0 means the current selection for review/read only."] as [String:Any],
            "when":["type":"string","description":"For move only, verbatim time or relative shift phrase from the current user message."]]
        let schema:[String:Any]=["type":"object","properties":props,"required":["action","index"],"additionalProperties":false]
        let f:[String:Any]=["name":"plan","description":"Resolve follow-ups about the active list. read to recall the subject, move to reschedule, finish to request checking off one saved task. Draft only: exclude or include an item, only to select just it, review to confirm remaining selection. Never add a new task for an edit.","parameters":schema]
        return ["type":"function","function":f]
    }
}

extension Store {
    func planRows(_ d:Dialogue)->[Item] {
        guard Date().timeIntervalSince(d.touched)<900 else{return []}
        if let review=d.review,review.rows.allSatisfy({$0.kind == .task}) {return review.rows}
        guard let f=d.planFocus,f.reply==d.lastReply,d.pending==nil,d.queued==nil else{return []}
        let rows=f.ids.compactMap{item($0)}
        return rows.count==f.ids.count && rows.allSatisfy{$0.kind == .task && !$0.hidden && active($0.track) && !$0.done && $0.workspace==nil} ? rows:[]
    }
    func planShape(_ d:Dialogue)->String? {
        let rows=planRows(d)
        guard (1...4).contains(rows.count) else{return nil}
        let positions=rows.indices.map{String($0+1)+(d.review?.skipped.contains(rows[$0].id)==true ? " 已跳过":"")}.joined(separator:", ")
        let mode=d.review==nil ? "已存待办":"草稿"
        return "\(mode) 序号 [\(positions)]。提到上面的、刚才的、某一项、其余项、它、前后顺序，用 plan 操作现有序号，不要重写、拆解或编造标题。问刚才做了什么或排在哪天用 read。划掉已存待办用 finish。改期用 move，when 包含方向、数量、时间单位。确认草稿用 review。不要透露内部序号规则。"
    }
    // Give the model a chance to resolve a reference before legacy agenda
    // search and task mutation parse isolated words in a follow-up.
    func bridgeTurn(_ raw:String,_ d:Dialogue)->Bool {
        guard remoteEnabled,!d.listening,d.lookup==nil,d.queued==nil,d.pending==nil,
              d.planFocus?.pendingAmount==nil,!PersonalReading.decline(raw.speech),
              item(d.lastMessage)?.confidential != true,WebClip.parse(raw)==nil else{return false}
        let q=raw.speech
        guard !MeetupWords.affirmative(q),!["好","就这样","确认","收录","行","可以","是","记吧","save","yes","no","取消","算了","别了","不用","不记","不要","不了","撤销","撤回","undo","cancel"].contains(q),
              !q.hasAny(["天气","几度","温度","穿什么","weather","先听我","只想说说","just listen"]) else{return false}
        var scratch=cloudContext
        guard scratch.mask(raw,names:privateNames) != nil else{return false}
        let linked=cloudContext.linked(d.lastReply)
        let hasList=planShape(d) != nil
        var turn=d
        if d.topic=="writing" && linked && !Self.changesTopic(q) && !SkillPolicy.explicitAction(raw) {
            generateConversation(raw,turn);return true
        }
        let refersToList=q.match(#"第[一二三四1234]|(?:前|后|最[前后]|剩下|其余|上面|刚才|刚刚|原来|这|那)(?:者|面|一|几|个|项|件|桩|条|些|的|次|让)|[它他她]|改期|挪|推迟|顺延|提前|\b(?:those|the other|the one|the rest|second|first|last one|change it|move it|that one|instead)\b"#) != nil
        let request=SkillPolicy.explicitAction(raw)
        guard (linked && request) || (hasList && refersToList) || (d.topic=="chat" && linked && refersToList && !hasList) else{return false}
        if d.topic=="writing" {turn.topic="chat"}
        if !hasList {turn.review=nil;turn.filingOrigin=nil}
        generateConversation(raw,turn);return true
    }
    private static func changesTopic(_ q:String)->Bool {
        q.hasAny(["换个话题","说点别的","另外一件","换个事","新话题","new topic","switch topics"])
    }
    func applyPlanOperation(_ change:PlanOperation,to state:Dialogue,raw:String,masked:String,session:MasterContext,origin:UUID){
        var d=state
        let rows=planRows(d)
        let i=change.index-1
        let options=d.review==nil ? []:["yes","no"]
        func ask(){
            d.planFocus?.reply=nil
            respond("你想调整其中哪一件？","Which item do you want to change?",d,buttons:options)
        }
        guard inUse,!storageFailed,book.automaticFiling != false,!d.listening,
              lastLine?.id==origin,item(origin)?.mine==true,item(origin)?.text==raw,
              !SkillPolicy.conversationOnly(raw),!rows.isEmpty,change.index==0 || rows.indices.contains(i) else{return ask()}
        if change.op == .read {
            let list=change.index==0 ? rows:[rows[i]]
            let answer=list.map{$0.display(en)+"  "+($0.day.map{dayLabel($0,en)} ?? "")+" "+$0.time}.joined(separator:"\n").clean
            d.planFocus?.reply=nil
            respond(answer,answer,d,buttons:options);return
        }
        if change.op == .finish {
            guard d.review == nil,rows.indices.contains(i) else{return ask()}
            let m=rows[i]
            d.planFocus?.reply=nil
            propose(Proposal(item:m.id,title:m.display(en),day:m.day,time:m.time,track:m.track,origin:origin,done:true,original:m),d)
            return
        }
        if change.op == .move {
            guard rows.indices.contains(i),let words=session.checkedSpan(change.when,source:raw,masked:masked) else{return ask()}
            let m=rows[i]
            let stamp=Moment(words,now:now)
            var day=stamp.date
            if let shift=raw.speech.match(#"(往后|顺延|推后|推迟|延后|往前|提前|later by |earlier by |postpone by )\s*(?:推|挪|调|延|移)?\s*([一二两三四五六七八九十0-9]+)\s*(天|周|星期|days?|weeks?)"#) {
                let factor=["周","星期","week","weeks"].contains(shift[3]) ? 7:1
                guard let n=Moment.number(shift[2]),(1...(60/factor)).contains(n),let base=m.day else{return ask()}
                day=shiftDay(base,shift[1].hasAny(["提前","往前","earlier"]) ? -n*factor:n*factor)
            }
            guard !stamp.invalid,day != nil || stamp.clock != nil,dayStart(day ?? now)>=dayStart(now) else{return ask()}
            if var review=d.review {
                review.rows[i].planned=day ?? m.day ?? now
                review.rows[i].unscheduled=false
                review.rows[i].time=stamp.clock ?? m.time
                d.review=review
            }else{
                d.planFocus?.reply=nil
                propose(Proposal(item:m.id,title:m.display(en),day:day ?? m.day,time:stamp.clock ?? m.time,track:m.track,origin:origin,original:m),d)
                return
            }
        }else if var draft=d.review {
            if change.op != .review {
                guard rows.indices.contains(i) else{return ask()}
                draft.skipped.removeAll{$0==rows[i].id}
                if change.op == .exclude {draft.skipped.append(rows[i].id)}
                if change.op == .only {draft.skipped=rows.filter{$0.id != rows[i].id}.map(\.id)}
            }
            d.review=draft
        }else{return ask()}
        d.planFocus?.reply=nil
        respond("这样可以吗？","Does this look right?",d,buttons:["yes","no"])
    }
}

extension CloudRequest {
    mutating func addPolicy(_ extra:String) {
        guard let first=messages.first,first.role=="system" else{return}
        messages[0]=CloudMessage("system",first.content+"\n"+extra)
    }
    func validationFeedback(_ result:CloudResult,prior:Bool)->String? {
        switch result {
        case .propose(let commands) where prior && commands.contains(where:{SkillPolicy.isPlaceholder($0.text)}):
            return "之前的标题只有指代，校验失败。请调用 propose 并在紧邻上条用户原话中复制具体对象名作 text。保留原来的语言，无法确定就提问。"
        case .text(let answer) where (planEnabled || prior) && (answer.folded.contains("[local action") || ChatVoice.readable(answer).isEmpty):
            return "请用真实的函数调用提出变动。不能通过文字宣称动作已经发生。不确定时只问一个澄清问题。"
        default:return nil
        }
    }
}
