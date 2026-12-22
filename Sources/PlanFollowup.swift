import Foundation

// Ordered references only. Never reconstruct a plan from assistant prose, old
// chat history, or whatever happens to be on the user's list today.
struct PlanFocus:Codable {
    var ids:[UUID]
    var reply:UUID?
    var budgetOn:UUID?
    var pendingAmount:Int?
}
func budgetLabel(_ cents:Int,_ en:Bool)->String {
    (en ? "Budget ¥":"预算 ¥")+(cents%100==0 ? String(cents/100):money(cents))
}

enum PlanLanguage {
    static func groupSave(_ q:String)->Bool {
        guard q.count<=60 else{return false}
        if q.match(#"^(?:please )?(?:save|schedule|add|keep) (?:them all|all(?: of them)?|both(?: of them)?|the two(?: tasks)?)(?: please)?$"#) != nil{return true}
        let words=q.dropPattern(#"^(?:(?:好[啊呀的]?|没错|对)[，, ]*)?(?:那|请|帮我|把|给我|刚才|上面|前面|说的|提的|就|先|将|我说的|我提的){0,6}"#)
        let group=#"(?:[这那]?(?:[两二三四234几](?:件事?|个|项|条)|些)(?:事|安排|待办|计划)?|它们)"#
        let all=#"(?:都|一起|全部|全都|一块)"#
        let save=#"(?:帮我|给我|先|一起)?(?:记|存|加|排|列|放|收)(?:录|一下|下来|起来|进去|进|到|下|上|入|好|为|成|一记)?(?:进|到|为|成|个)?(?:待办|日程|清单)?(?:里|中)?(?:去|吧|啊|呀)?$"#
        return words.match("^(?:"+group+all+"?|"+all+")"+save) != nil
    }
    static func count(_ q:String)->Int? {
        if q.contains("both") || q.contains("the two"){return 2}
        guard let n=q.match(#"([两二三四234])(?:个|件|条|项)"#)?[1] else{return nil}
        return Moment.number(n)
    }
    static func referencesPrior(_ q:String)->Bool {
        groupSave(q) || q.match(#"^(?:那|就|好[的啊呀]?[,， ]*|请|帮我|把|给我)*(?:刚才(?:说的|的)?|上面(?:的)?|前面(?:的)?|上一句|这件事|这个|它|那件事|这些)(?:都|一起)?(?:排上|安排一下|记下来|加到待办|记一下|放进待办|转成待办|记进待办|加入待办|做成待办)(?:吧|里)?$|^(?:add|save|schedule) (?:that|it|those|the previous one)(?: as (?:a )?tasks?)?$"#) != nil
    }
    static func index(_ raw:String,in rows:[Item])->Int? {
        let name=raw.speech.dropPattern(#"^(?:给|是|算在|用在|放在|就|把|只|for |the )+|(?:那个|那件|那项|那条|的|吧|上|这件|那件事| one)$"#)
        if ["前一个","前面","前者","前一件","前面那个","first","former"].contains(name){return rows.indices.first}
        if ["后一个","后面","后者","后一件","后面那个","最后一个","最后一件","后面的","last","latter"].contains(name){return rows.indices.last}
        if let g=name.match(#"^第?([一二两三四1234])(?:个|项|件|条)?(?:事)?$"#),let n=Moment.number(g[1]){return rows.indices.contains(n-1) ? n-1:nil}
        if let n=["first","second","third","fourth"].firstIndex(of:name),rows.indices.contains(n){return n}
        guard !name.isEmpty else{return nil}
        let candidates=rows.indices.filter{ i in
            let title=rows[i].text.speech
            return title==name || name.count>=2 && title.contains(name)
        }
        return candidates.count==1 ? candidates.first:nil
    }

    // Explicit ordering can share a date, never an implicit clock. Keep the
    // chronological order even when two entries have identical dates.
    static func sequence(_ raw:String,now:Date)->[Item]? {
        guard PersonalReading.candidate(raw),!SkillPolicy.conversationOnly(raw),!SkillPolicy.creative(raw),
              !raw.speech.hasAny(["完成","考完了","已经","刚才","昨天","前天","了","没","提醒","不去","不打算","取消","算了","还是","要不","得看","难过","好累","开心","感觉","完了","我想问","想知道","应该","谁","天气","花费","记账","一共","yesterday","already ","used to ","i had ","what ","remind me","did ","i went "]) else{return nil}
        let separator=#"(?<![天日点时分秒周月年])(?:之后|以后)(?=.{2})|(?<![天日点时分秒周月年])后(?=要|去|得|和|再|跟|与|准备|还要|打算|需要)|接着|然后|\s*\bthen\b\s*"#
        let ordered=raw.replacingOccurrences(of:separator,with:"\n",options:[.regularExpression,.caseInsensitive])
        var parts=PersonalReading.clauses(ordered)
        if parts.count==1,let match=raw.match(#"^(.+?先.{2,}?)再(.{2,})$"#){parts=[match[1],match[2]]}
        guard (2...4).contains(parts.count),
              ordered != raw || raw.match(#"先.{2,}?再.{2,}"#) != nil || parts.dropFirst().allSatisfy({$0.match(#"^(?:再|还要|接着|然后|晚上|下午|上午|中午|早上|傍晚|还得|还需要)"#) != nil}) else{return nil}
        var rows=[Item]()
        var sharedDay:Date?
        for part in parts {
            let moment=Moment(part,now:now)
            if let date=moment.date {sharedDay=date}
            guard !moment.invalid,let day=sharedDay,dayStart(day)>=dayStart(now),MeetupWords.past(part)==nil else{return nil}
            let title=moment.rest.dropPattern(#"^(?:帮我安排|帮我记下|我要|我会|我得|我|先|要|打算|准备去(?=.)|计划|还得|还要|得|再|需要|i will |i'll |first |and |[，, ])+"#)
            guard (2...80).contains(title.count), !PersonalReading.mood(title),!SkillPolicy.explicitAction(title),
                  !title.speech.hasAny(["金额","￥","¥","元钱","之后","以后","日记","收藏","但是","是不是","有点","好忙"]) else{return nil}
            rows.append(Item(kind:.task,text:title,time:moment.clock ?? "",mine:true,planned:day))
        }
        return rows
    }
    static func costCandidate(_ title:String)->Bool{
        title.speech.hasAny(["聚餐","吃饭","晚饭","早饭","午饭","晚餐","午餐","早餐","火锅","约饭","聚会","餐厅","咖啡","奶茶","看电影","电影票","演唱会","门票","买","购物","采购","逛街","旅行","旅游","订房","酒店","打车","车票","机票","礼物","dinner","lunch","breakfast","brunch","coffee","movie","shop","buy ","tickets","hotel","trip"])
    }
    static func budget(_ q:String,correction:Bool)->(String,Int)? {
        let amount=#"\s*[¥￥]?\s*(\d{1,9}(?:\.\d{1,2})?)\s*(?:块钱|块|元|人民币|cny)?\s*(?:吧|左右)?$"#
        if let m=q.match(#"^(.*?)\s*(?:预算|budget)\s*(?:改成|调成|调到|改为|改到|设为|定为|定在|是|就|给|算|留|为|[:：]|of |is )?"#+amount),let value=validPrice(m[2]){
            return (m[1].dropPattern(#"^(?:帮我|给|把|那就|就|定个|设个|加个|加|设置|设|留个|set |a )+|(?:的|设个|定个|留个|加个)$"#),value)
        }
        if correction,let m=q.match(#"^(?:不对[,， ]*|调到|调成|改成|改为|换成|还是|make that |change it to )"#+amount),let value=validPrice(m[1]){
            return ("",value)
        }
        return nil
    }
}

extension Store {
    func presentSequence(_ rows:[Item],origin:UUID,previous:FilingReview?){
        var rows=rows
        let same=previous?.rows.map(\.text)==rows.map(\.text) && previous?.rows.allSatisfy({$0.kind == .task})==true
        if same,let previous {
            for i in rows.indices {
                let old=previous.rows[i]
                rows[i].taskBudget=old.taskBudget
                if rows[i].time.isEmpty {rows[i].time=old.time}
            }
        }
        var d=Dialogue(topic:"filing",lastMessage:origin)
        d.filingOrigin=origin
        d.review=FilingReview(origin:origin,rows:rows)
        if same,let previous {
            d.review?.skipped=rows.indices.filter{previous.skipped.contains(previous.rows[$0].id)}.map{rows[$0].id}
        }
        let cn=rows.count==2 ? "先"+rows[0].text+"，再"+rows[1].text+"。都记下来吗？":"按这个顺序排进待办吗？"
        respond(same ? "好，一起排进待办？":cn,
                same ? "Add them together?":"Save these in this order?",d,buttons:["yes","no"])
    }

    func continuePlan(_ raw:String,_ d:inout Dialogue,choice:UUID?=nil)->Bool {
        guard inUse,!storageFailed,let origin=d.lastMessage,let message=item(origin),message.mine,
              book.automaticFiling != false,!d.listening,
              (choice==nil ? lastLine?.id==origin : (lastLine?.id==choice && d.lastReply==choice && Date().timeIntervalSince(d.touched)<900)),d.lookup==nil,d.queued==nil,!raw.contains("\n") else{return false}
        let q=raw.speech
        let focus=d.planFocus.flatMap{$0.reply==d.lastReply ? $0:nil}
        var rows=[Item]()
        let draft=d.review
        let proposal=d.pending
        if let draft {
            guard !draft.rows.isEmpty,draft.rows.allSatisfy({$0.kind == .task}) else{return false}
            rows=draft.rows
        }else if let p=proposal {
            guard p.kind == .task,p.done==nil,p.item==nil else{return false}
            rows=[Item(id:p.origin ?? origin,kind:.task,text:p.title,time:p.time,planned:p.day,taskBudget:p.taskBudget)]
        }else if let focus{
            rows=focus.ids.compactMap{item($0)}
            guard rows.count==focus.ids.count,rows.allSatisfy({$0.kind == .task && !$0.done && !$0.hidden && active($0.track) && $0.workspace==nil}) else{return false}
        }
        guard !rows.isEmpty else{return false}
        let ids=rows.map(\.id)
        if let m=q.match(#"^(.*?)(?:的)?预算(?:是多少|多少|呢|定了多少|还有多少)$"#) {
            let named=m[1].clean
            var listed=rows
            if !named.isEmpty {
                guard let index=PlanLanguage.index(named,in:rows) else{return false}
                listed=[rows[index]]
            }
            update(origin){$0.restricted=true}
            d.planFocus=PlanFocus(ids:ids,budgetOn:listed.count==1 ? listed[0].id:focus?.budgetOn)
            func summary(_ en:Bool)->String {
                listed.map{row in
                    row.display(en)+"  "+(row.taskBudget.map{budgetLabel($0,en)} ?? (en ? "Not set":"未设预算"))
                }.joined(separator:"\n")
            }
            respond(summary(false),summary(true),d,buttons:draft==nil && proposal==nil ? []:["yes","no"])
            return true
        }
        guard !raw.hasAny(["?","？"]) else{return false}
        if PlanLanguage.groupSave(q) {
            if let count=PlanLanguage.count(q),count != rows.count {
                d.planFocus=PlanFocus(ids:ids)
                respond("我这边有 \(rows.count) 件。你指的是哪些？","I have \(rows.count) here. Which ones do you mean?",d,buttons:draft==nil ? []:["yes","no"]);return true
            }
            if let draft {
                if let amount=focus?.pendingAmount {
                    askBudgetTarget(amount,rows:rows,d);return true
                }
                // Explicit "both" selects both. Plain confirmation respects manual deselection.
                let chosen=PlanLanguage.count(q)==nil ? draft.picked:rows
                guard !chosen.isEmpty else{return false}
                commitFiling(chosen,origin:draft.origin,replyTo:origin)
            }else if proposal != nil {
                return handleProposal(raw,"确认",nil,&d)
            }else{
                d.planFocus=PlanFocus(ids:ids)
                respond("这组已经记好了。","These are already on your list.",d)
            }
            return true
        }
        if let draft,let m=q.match(#"^(?:只记|只要|只留|就记|只加|只存|only |save only )(.+?)(?:吧|就好)?$"#),
           let i=PlanLanguage.index(m[1],in:rows),focus?.pendingAmount==nil {
            commitFiling([rows[i]],origin:draft.origin,replyTo:origin);return true
        }
        if focus?.pendingAmount != nil,["算了","取消","不用了","不设了","cancel","never mind"].contains(q) {
            d.planFocus=PlanFocus(ids:ids)
            respond("好，预算先空着。","Okay, no budget change.",d,buttons:draft==nil ? []:["yes","no"]);return true
        }
        var target:Int?,amount:Int?
        var restore:Item?,displaced:Item?
        if let (name,price)=PlanLanguage.budget(q,correction:focus?.budgetOn != nil || focus?.pendingAmount != nil){
            amount=price
            if !name.isEmpty {
                guard let i=PlanLanguage.index(name,in:rows) else{return false}
                target=i
            }else if rows.count==1 {target=0}
            else if let id=focus?.budgetOn {target=ids.firstIndex(of:id)}
            else {
                let cost=rows.indices.filter{PlanLanguage.costCandidate(rows[$0].text) && !(draft?.skipped.contains(ids[$0]) ?? false)}
                if cost.count==1 {target=cost[0]}
            }
        }else if let pending=focus?.pendingAmount,let i=PlanLanguage.index(q,in:rows) {
            target=i;amount=pending
        }else if let id=focus?.budgetOn,let i=ids.firstIndex(of:id),
                 let m=q.match(#"^(?:不是[，, ]*|应该|是|改给|给|算在|放在|我是说|指的是|i meant )(.+)$"#),
                 let j=PlanLanguage.index(m[1],in:rows),i != j,let old=d.undo,old.saved==rows[i],let before=old.original {
            // Reassign only the very last budget edit. Do not guess how to
            // undo unrelated earlier work.
            guard let value=rows[i].taskBudget,rows[j].taskBudget==nil,old.saved.id==before.id else{return false}
            restore=before;displaced=rows[i]
            target=j;amount=value
        }
        if let price=amount {
            update(origin){$0.restricted=true}
            guard let i=target else{askBudgetTarget(price,rows:rows,d);return true}
            d.planFocus=PlanFocus(ids:ids,budgetOn:ids[i])
            let current=rows[i]
            if var draft {
                draft.rows[i].taskBudget=price
                draft.skipped.removeAll{$0==current.id};d.review=draft
                respond("给「\(current.text)」留 \(budgetLabel(price,false))。这样记吗？","\(budgetLabel(price,true)) for \(current.text). Save these?",d,buttons:["yes","no"])
            }else if var p=proposal {
                p.taskBudget=price;propose(p,d)
            }else{
                if current.taskBudget != price {
                    var changed=current;changed.taskBudget=price
                    var next=book
                    guard let to=next.entries.firstIndex(where:{$0.id==current.id}) else{return false}
                    next.entries[to]=changed
                    if let restore {
                        guard let from=next.entries.firstIndex(where:{$0.id==restore.id}) else{return false}
                        next.entries[from]=restore
                    }
                    book=next
                    guard !storageFailed,item(current.id)==changed else{return true}
                    d.undo=Correction(original:current,saved:changed,reassignedFrom:displaced,restoredTask:restore)
                }
                d.source=current.id;d.day=current.day;d.scope = .task
                respond("「\(current.text)」\(budgetLabel(price,false))。","\(current.text) — \(budgetLabel(price,true)).",d,buttons:d.undo?.original != nil ? ["undo"]:[],reference:current.id)
            }
            return true
        }
        if proposal==nil,let match=q.match(#"^(.{1,32}?)(?:改到|挪到|挪去|改成|推到|推迟到|放到|调到|改为| to )(.+)$"#),
           let i=PlanLanguage.index(match[1],in:rows) {
            let time=Moment(match[2],now:now)
            guard !time.invalid,time.rest.speech.dropPattern("吧$").isEmpty,time.clock != nil || time.date != nil,
                  dayStart(time.date ?? now)>=dayStart(now) else{return false}
            let m=rows[i]
            d.planFocus=PlanFocus(ids:ids)
            if var draft {
                draft.rows[i].planned=time.date ?? m.day ?? now;draft.rows[i].unscheduled=false
                draft.rows[i].time=time.clock ?? m.time;d.review=draft
                respond("这样排呢？","How about this?",d,buttons:["yes","no"]);return true
            }
            propose(Proposal(item:m.id,title:m.text,day:time.date ?? m.day,time:time.clock ?? m.time,track:m.track,origin:origin,original:m),d)
            return true
        }
        return false
    }

    private func askBudgetTarget(_ amount:Int,rows:[Item],_ state:Dialogue) {
        var d=state
        d.planFocus=PlanFocus(ids:rows.map(\.id),pendingAmount:amount)
        respond("\(budgetLabel(amount,false)) 给哪一件？","Which one gets the \(budgetLabel(amount,true).lowercased())?",d)
    }
}
