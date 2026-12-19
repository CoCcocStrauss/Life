import SwiftUI
extension Store {
    func propose(_ p:Proposal,_ initial:Dialogue){
        var d=initial
        d.pending=p;d.source=p.item;d.topic="draft"
        let date=p.day ?? now
        let when=(p.time.isEmpty ? "":" "+p.time)
        let name=p.title.brief(76)
        let cn:String,eng:String
        if p.kind != .task {
            cn="「\(name)」\n存进\(p.kind.title(false))？"
            eng="“\(name)”\nSave to \(p.kind.title(true))?"
        } else if p.done != nil {
            cn="划掉「\(name)」？";eng="Check off “\(name)”?"
        } else {
            let suffix=p.remind ? "我能记进日程，不能保证到点弹通知。\n":""
            let note=p.remind ? "I can add it to your plan, without a timed alert.\n":""
            cn=suffix+(p.item == nil ? "「\(name)」排在":"「\(name)」挪到")+dayLabel(date,false)+when+"，对吗？"
            eng=note+(p.item == nil ? "Schedule":"Move")+" “\(name)” for "+dayLabel(date,true).lowercased()+when+"?"
        }
        respond(cn,eng,d,buttons:["yes","no"])
    }
    func handleProposal(_ raw:String,_ q:String,_ action:String?,_ d:inout Dialogue)->Bool {
        if action=="undo" || ["撤销","撤回","撤销刚才的","undo","undo that"].contains(q) {
            guard let u=d.undo,item(u.saved.id)==u.saved,
                  book.session?.task != u.saved.id,
                  !(book.stepIDs[u.saved.id]?.isEmpty==false),
                  !book.entries.contains(where:{$0.link==u.saved.id && $0.kind != .chat}) else{
                respond("这条已经变过，或者没有刚才的操作可以撤销。我没动它。","Nothing I can safely undo here.",d);return true
            }
            if let before=u.original {update(before.id){$0=before};d.source=before.id}
            else {book.entries.removeAll{$0.id==u.saved.id};d.source=nil}
            d.undo=nil;d.pending=nil;d.topic=""
            respond("撤回了。","Undone.",d);return true
        }
        guard var p=d.pending else{return false}
        if action=="no" || ["算了","不","不用了","不用","不要","取消","no","never mind","cancel"].contains(q) {
            d.pending=nil;d.topic=""
            respond("好，不动。","Okay, leaving it alone.",d);return true
        }
        if action=="yes" || ["好","好的","嗯","嗯嗯","行","是","是的","对","对的","对啊","确认","就这样","可以","可以的","没错","帮我记吧","记吧","yes","yeah","ok","okay","please","do it"].contains(q) {
            d.pending=nil;d.topic="record"
            if let previous=p.original,item(previous.id) != previous {
                respond("这件事刚改过。先看看现在的版本？","That changed. Want to see it now?",d,reference:previous.id);return true
            }
            guard active(p.track) else {respond("这条主线在休息。还没把事情排进去。","That track is paused, so I didn’t schedule anything.",d);return true}
            if let id=p.item,book.session?.task==id {respond("这件事还在计时。我先不改它。","That timer is still running. I left it alone.",d);return true}
            var m=p.original ?? Item(kind:p.kind,text:p.title,mine:true,link:p.origin,track:p.track)
            if p.kind == .task {
                if p.done==true {m.done=true;m.completed=Date()}
                else {m.planned=p.day ?? now;m.unscheduled=false;m.time=p.time}
            }
            if p.item==nil,let existing=book.entries.last(where:{other in
                other.kind==m.kind && other.text==m.text && other.track==m.track && !other.done &&
                other.time==m.time && sameDay(other.day ?? .distantPast,m.day ?? .distantFuture)
            }) {
                d.source=existing.id;d.undo=nil
                respond("已经有这一条了。我没重复记。","That’s already in here. I didn’t add another.",d,buttons:["read"],reference:existing.id);return true
            }
            if p.item != nil {update(m.id){$0=m}}
            else {add(m)}
            d.undo=Correction(original:p.original,saved:m);d.scope=m.kind;d.day=m.day;d.source=m.id
            var buttons=["undo"]
            let cn:String,eng:String
            if p.kind != .task {
                cn="收进\(p.kind.title(false))了。";eng="Saved to \(p.kind.title(true))."
            } else if p.done==true {cn="划掉了。";eng="Checked off."}
            else {
                let date=m.day ?? now
                let at=m.time.isEmpty ? "":" "+m.time
                cn=(p.item==nil ? "记好了，":"改好了，")+dayLabel(date,false)+at+"。";eng="All set for "+dayLabel(date,true).lowercased()+at+"."
                buttons.append("plan")
            }
            respond(cn,eng,d,buttons:buttons,reference:m.id);return true
        }
        if p.kind == .task && p.done==nil {
            let moment=Moment(raw,now:now)
            if moment.invalid {respond("这个时间没读准。再说一次几点？","I missed the time. What time did you mean?",d,buttons:["no"]);return true}
            if moment.date != nil || moment.clock != nil {
                if !moment.rest.isEmpty && !moment.rest.speech.dropPattern("^(不对|不是|改成|改到|换到|换成|不|就|挪到|放到|再|算了|那|，|,|到|还是|吧|改为|instead|make it|no|on|for|\\s)+$").isEmpty {
                    d.pending=nil;return false
                }
                p.day=moment.date ?? p.day;p.time=moment.clock ?? p.time
                propose(p,d);return true
            }
        }
        d.pending=nil;return false
    }

    func namedTasks(_ q:String)->[Item] {
        let candidates=tasks.filter{!$0.done && active($0.track)}
        let direct=candidates.filter{q.contains($0.text.folded) || ($0.english.map{q.contains($0.folded)} ?? false)}
        if !direct.isEmpty{return direct}
        let stripped=Moment(q,now:now).rest
            .dropPattern("帮我|给我|麻烦|能不能|请|那件|这个|推迟到|推到|挪到|移到|改到|改成|改为|换到|放到|已经|做完了|弄完了|完成了|划掉|把|吧|的事|安排|移至|放在|做完|完成|\\b(move|to|reschedule|shift|done|the|my|please|finish)\\b").speech
        guard stripped.count>=2 else{return []}
        return candidates.filter{$0.text.folded.contains(stripped) || ($0.english?.folded.contains(stripped) ?? false)}
    }
    func handleRequests(_ raw:String,_ q:String,_ action:String?,_ d:inout Dialogue)->Bool {
        let moment=Moment(raw,now:now)
        let move=action=="change" || q.hasAny(["改到","换到","挪到","推到","推迟到","改成","改为","放到明天","挪去","改明天","推迟一天","明天再做","移到","改一下时间","reschedule","move it","move my","move the","tomorrow instead"])
        let finish=action=="done" || ["我做完了","我搞定了","我完成了","搞定了","做完了","好了我做完了","已完成","完成","完成了","done","finished","i finished","i'm done"].contains(q) || q.hasPrefix("划掉") || q.hasSuffix("做完了")
        if !q.hasAny(["没做完","没有做完","不想做","别改","不要改","不改","还没","没完成","没搞定","didn't","not done"]) && (move || finish) {
            let found=namedTasks(q)
            var target=found.count==1 ? found[0]:nil
            let subject=moment.rest.speech.dropPattern("帮我|给我|请|那件|这件事|这个|这件|它|推迟到|推到|挪到|移到|改到|改成|改为|换到|放到|把|一下|吧|推迟一天|再做|那个|\\b(move|it|instead|to|reschedule)\\b")
            if found.isEmpty && (subject.isEmpty || action != nil || finish && ["完成","完成了","做完了","搞定了","我做完了","done","i'm done"].contains(q)) {
                if let x=item(d.source),x.kind == .task,!x.done {target=x}
                else if d.matches?.count != 1 && d.topic=="agenda" && (d.matches?.count ?? 0)>1 {target=nil}
                else {target=current}
            }
            guard let m=target else {
                let options=found.isEmpty ? open:found
                d.topic="choose";d.matches=options.map(\.id);d.day=moment.date;d.query=finish ? "finish":"move";d.person=moment.clock
                if options.isEmpty {respond("没找到对应的待办。它叫什么？","I can’t place that task. What’s it called?",d)}
                else {respond("你说的是哪一件？\n"+options.prefix(4).map{$0.display(false).brief(22)}.joined(separator:"\n"),"Which one?\n"+options.prefix(4).map{$0.display(true).brief(36)}.joined(separator:"\n"),d)}
                return true
            }
            guard !moment.invalid else {respond("时间没读准。你想改到几点？","What time did you mean?",d);return true}
            if !finish && moment.date==nil && moment.clock==nil && !q.contains("推迟一天") {
                d.source=m.id;d.topic="when";respond("「\(m.display(false))」改到哪天？","When should I move “\(m.display(true))” to?",d);return true
            }
            propose(Proposal(item:m.id,title:m.display(en),day:moment.date ?? (q.contains("推迟一天") ? shiftDay(m.day ?? now,1):m.day ?? now),time:moment.clock ?? m.time,track:m.track,done:finish ? true:nil,original:m),d)
            return true
        }
        if d.topic=="choose" || d.topic=="when" || d.topic=="agenda" {
            let options=(d.matches ?? []).compactMap{item($0)}
            let ordinal=["第一件","第二件","第三件","第四件","第五件","第六件"].firstIndex(of:q.replacingOccurrences(of:"个",with:"件"))
            let found=options.filter{$0.display(en).folded.contains(q) && q.count>=2}
            let explicit=ordinal.flatMap{options.indices.contains($0) ? options[$0]:nil} ?? (found.count==1 ? found[0]:nil)
            let chosen=d.topic=="when" && (moment.date != nil || moment.clock != nil) ? item(d.source):explicit
            if let m=chosen,m.kind == .task {
                if d.topic=="agenda" {
                    d.source=m.id;d.topic="record"
                    respond("嗯，「\(m.display(false))」。","Okay, “\(m.display(true))”.",d,buttons:["change","done"],reference:m.id);return true
                }
                if m.done || !active(m.track) {respond("它现在不在进行中。","That’s no longer active.",d);return true}
                propose(Proposal(item:m.id,title:m.display(en),day:moment.date ?? d.day ?? m.day ?? now,time:moment.clock ?? (d.topic=="choose" ? d.person:nil) ?? m.time,track:m.track,done:d.query=="finish" ? true:nil,original:m),d);return true
            }
        }
        if q.hasAny(["不用提醒","不要提醒","别提醒","不要记","不用记","不想记","别记","don't remind","do not remind"]) {return false}
        let reminder=(q.hasAny(["提醒我","remind me"]) || (q.contains("叫我") && moment.clock != nil)) && !q.hasAny(["你叫我","以后叫我","为什么叫我"])
        let record=q.match(#"^(?:请|麻烦|能不能)?(?:帮我|给我)?(?:记住|记录一下|记录|记一下|记下|记个|写进日记|记日记|加个待办|新建待办|待办|备忘|take a note|note to self|add a task|remember that)"#) != nil
        if reminder || record {
            let journal=q.hasAny(["日记","journal"])
            let timed=reminder || q.hasAny(["待办","add a task"]) || (moment.date != nil || moment.clock != nil) && !journal && !q.hasAny(["昨天","前天","yesterday"])
            let kind:Kind=journal ? .journal:timed ? .task:.note
            var title=(timed ? moment.rest:raw).dropPattern(#"^(?:请|麻烦|能不能|帮我|给我|记住|记录一下|记录|记一下|记下|记个|写进日记|记日记|加个待办|新建待办|待办|备忘|提醒我|叫我|take a note|note to self|add a task|remember that|remind me to|remind me|to\s|[:：，,\s])+"#)
            if timed && moment.invalid {respond("没读准日期或时间，先没记。","I couldn’t place the time. Nothing saved yet.",d);return true}
            if title.isEmpty {d.topic="capture";d.scope=kind;d.day=moment.date;d.query=moment.clock;respond("记什么？","What should I keep?",d);return true}
            if timed && title.hasSuffix("吧") {title.removeLast()}
            let lane=live.first{title.folded.contains($0.title(en).folded)}?.id
            propose(Proposal(kind:kind,title:title,day:moment.date ?? now,time:moment.clock ?? "",track:lane,origin:d.lastMessage,remind:reminder),d)
            return true
        }
        if d.topic=="capture",let kind=d.scope,!["算了","取消","cancel"].contains(q) {
            propose(Proposal(kind:kind,title:raw,day:d.day ?? now,time:d.query ?? "",origin:d.lastMessage),d)
            return true
        }
        return false
    }
}
