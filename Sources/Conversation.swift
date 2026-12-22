import SwiftUI

extension Store {
    func handleLookup(_ raw:String,_ q:String,_ action:String?,_ d:inout Dialogue)->Bool {
        let date=Moment(raw,now:now)
        let another=action=="switch" || action=="next" || ["换一件","下一件","换一个","another"].contains(q)
        let day=date.date ?? (another ? d.day:nil) ?? now
        let followDay=["明天呢","后天呢","那今天呢","那明天呢","昨天呢","今天呢","tomorrow","and tomorrow","today"].contains(q)
        let scheduleWords=["待办","有啥安排","有什么安排","有什么事","要干嘛","做什么","该干啥","还剩什么","还剩几件","还没做","要做啥","要做什么","有啥事","忙什么","有什么计划","做了什么","完成了什么","有什么要","我的安排","我今天有什么","今天有啥","明天有啥","my day","my agenda","my tasks","what's next","what do i have","my schedule"]
        if another || action=="today" || action=="tomorrow" || (followDay && d.topic=="agenda") || q.hasAny(scheduleWords) && !SkillPolicy.explicitAction(raw) && q.count<65 && !q.hasAny(["穿什么","天气","温度"]) {
            let lane=tracks.first{q.contains($0.title(en).folded)}
            let all=planned(day).filter{lane==nil || $0.track==lane?.id}
            let completed=q.hasAny(["做了什么","完成了什么","做完了什么"])
            let rows=completed ? tasks.filter{m in m.finished.map{sameDay(day,$0)}==true && (lane==nil || m.track==lane?.id)}:all.filter{!$0.done}
            let index=(another ? (rows.firstIndex{$0.id==d.source} ?? -1)+1:0)%max(1,rows.count)
            let first=rows.isEmpty ? nil:rows[index]
            d=Dialogue(topic:"agenda",source:first?.id,day:day,track:lane?.id,matches:rows.map(\.id),lastMessage:d.lastMessage)
            if let m=first,another {
                selected=m.id
                respond("那就看「\(m.display(false))」。"+(m.time.isEmpty ? "":"你留的是 \(m.time)。"),"How about “\(m.display(true))”?",d,buttons:rows.count>1 ? ["switch","change"]:["change"],reference:m.id)
                return true
            }
            func report(_ e:Bool)->String {
                let date=dayLabel(day,e)
                if rows.isEmpty {
                    if completed {return e ? "Nothing checked off yet.":"还没有划掉的记录。"}
                    if !all.isEmpty {return e ? "Everything on that page is done.":"\(date)那页都划完啦。"}
                    return e ? "\(date) is open.":"\(date)还没排事。"
                }
                let count=rows.count
                let intro=completed ? (e ? "\(count) finished":"\(date)完成了 \(count) 件。"):(e ? "\(date), \(count) open":"\(date)还有 \(count) 件。")
                let lines=rows.prefix(5).map{m in (m.time.isEmpty ? "":m.time+"  ")+m.display(e).brief(45)}
                return ([intro]+lines).joined(separator:"\n")
            }
            respond(report(false),report(true),d,buttons:rows.count==1 && !completed ? ["change","done"]:["plan","tomorrow"])
            return true
        }
        let before=action=="prev" || action=="more" || ["再上一次","再上一次呢","上次呢","再之前","那上次呢","再之前呢","上一次呢","再往前呢","之前呢","还有呢","还有吗","and before","earlier","more"].contains(q)
        let total=action=="sum" || q.hasAny(["一共","多少钱","花了多少","总共","合计","total","how much"])
        let alias=q.replacingOccurrences(of:"小林",with:"lin")
        let people=Set(book.entries.map(\.person).filter{!$0.isEmpty})
        let who=people.sorted{$0.count>$1.count}.first{q.contains($0.folded) || alias.contains($0.folded)}
        let topic:Kind?
        if q.hasAny(["送过","送了","礼物","上次送","gift","give lin","gave "]) {topic = .gift}
        else if q.hasAny(["生日","birthday"]) {topic = .birthday}
        else if q.hasAny(["花销","花了多少钱","花了多少","花了几块","支出","账单","spending","spent"]) && !(d.scope == .gift && total) {topic = .expense}
        else if q.hasAny(["下次见","见面聊","要还","next time"]) {topic = .meet}
        else if q.hasAny(["放哪","放在哪","东西在哪","where did i put"]) {topic = .location}
        else if q.hasAny(["投了几","投递","面试","申请进度","applications"]) {topic = .application}
        else if q.hasAny(["最近的日记","日记里","翻日记","上次日记","last journal"]) {topic = .journal}
        else if q.hasAny(["上次穿","之前穿","穿过","搭配记录","我的穿搭","saved outfits","wore last","outfit history"]) {topic = .outfit}
        else if q.hasAny(["上次血糖","查指标","上次指标","最近血糖","last measurement"]) {topic = .measure}
        else if (before || total || (who != nil && q.hasSuffix("呢")) || followDay) && d.topic=="lookup" {topic=d.scope}
        else {topic=nil}
        if let kind=topic {
            let follow=kind==d.scope && d.topic=="lookup"
            if kind == .gift && who == nil && !follow && !q.hasAny(["送过","送了","一共","上次","gift history"]) {return false}
            if kind == .gift && who != nil && !total && !before && !q.hasAny(["上次","之前","送过","送了","查","gift history","last time","give "]) && !follow {return false}
            if kind == .application && !q.hasAny(["几个","几份","了几","多少","进度","记录","查查","status","how many"]) {return false}
            if kind == .birthday && !q.hasAny(["哪天","几号","什么时间","什么时候","多久","几月","最近","下一个","when","date"]) {return false}
            let person=who ?? (follow ? d.person:nil)
            if (kind == .gift || kind == .birthday) && who==nil && !follow && (q.contains("送给") || q.contains("生日")) && !q.hasAny(["一共","最近","下一个"]) {
                let name=book.entries.first{$0.kind == .birthday && q.contains($0.text.folded)}?.text
                if name==nil {respond("没找到这个人的对应记录。","I couldn’t match that person to a record.",d);return true}
            }
            let month=q.hasAny(["这个月","本月","this month"])
            let values=book.entries.filter{m in
                guard m.kind==kind else{return false}
                if kind == .gift && m.incomingGift {return false}
                if kind == .gift || kind == .meet,let person {return m.person==person}
                if kind == .birthday {
                    if let who=person ?? book.entries.first(where:{$0.kind == .birthday && q.contains($0.text.folded)})?.text {return m.text.folded.contains(who.folded)}
                }
                if kind == .expense && month {return Calendar.current.isDate(now,equalTo:m.date,toGranularity:.month)}
                if kind == .expense && date.date != nil {return sameDay(day,m.date)}
                if kind == .location {
                    let word=q.dropPattern("帮我找|我的|放哪了|放哪|放在哪里|放在哪|在哪|哪里|东西|where did i put|my ")
                    return word.isEmpty || word.contains(m.text.folded) || m.text.folded.contains(word)
                }
                return true
            }.sorted{$0.date>$1.date}
            let index=before && follow ? (values.firstIndex{$0.id==d.source} ?? -1)+1:0
            guard values.indices.contains(index) else{
                let msg=index>0 ? "再往前就没记录了。":"我翻了\(kind.title(false))，没找到对应的记录。"
                respond(msg,index>0 ? "That’s the oldest one.":"Nothing matching in \(kind.title(true)).",d);return true
            }
            let m=values[index]
            d=Dialogue(topic:"lookup",source:m.id,person:person,scope:kind,matches:values.map(\.id),lastMessage:d.lastMessage)
            let price=m.cents.map{"¥"+($0 % 100==0 ? String($0/100):money($0))} ?? ""
            var buttons=[String]()
            if index+1<values.count {buttons.append("prev")}
            if kind == .gift && !total {buttons.append("sum")}
            buttons.append("read")
            let dayCN=shortDate(m.date,false),dayEN=shortDate(m.date,true)
            if kind == .expense || kind == .gift && total {
                let amounts=values.compactMap(\.cents)
                let sum=money(amounts.reduce(0,+))
                let unsaid=values.count-amounts.count
                let missing=unsaid>0 ? "还有 \(unsaid) 条没记金额。":""
                respond("能查到的 \(amounts.count) 笔合起来是 ¥\(sum)。"+missing,"¥\(sum) across \(amounts.count) entries with amounts.",d,buttons:buttons,reference:m.id);return true
            }
            let cn:String,eng:String
            switch kind {
            case .gift:
                cn=before ? "再往前是\(dayCN)的\(m.display(false))"+(price.isEmpty ? "。":"，\(price)。"):"\(dayCN)送给 \(m.person) 的是\(m.display(false))"+(price.isEmpty ? "。":"，\(price)。")
                eng="\(m.display(true)) for \(m.person) on \(dayEN). "+price
            case .birthday:
                let b=m.birthday(now)
                cn=m.text+" 的生日是 "+shortDate(b,false)+"。";eng=m.text+"’s birthday is "+shortDate(b,true)+"."
            case .measure:
                let number=(m.measure ?? "")+" "+(m.unit ?? "")
                cn="\(dayCN)  \(m.text)  \(number)";eng="\(dayEN)  \(m.text)  \(number)"
            case .application:
                cn=values.prefix(4).map{$0.text+"  "+$0.stageName(false)}.joined(separator:"\n")
                eng=values.prefix(4).map{$0.text+"  "+$0.stageName(true)}.joined(separator:"\n")
            case .meet,.location:
                cn=m.text+"  "+m.person;eng=m.display(true)+"  "+m.person
            default:cn=dayCN+"记的是「"+m.display(false).brief(90)+"」。";eng=dayEN+" — "+m.display(true).brief(120)
            }
            respond(cn,eng,d,buttons:buttons,reference:m.id)
            return true
        }
        if q.hasAny(["我刚才说","我刚刚说","上次聊","刚聊到","last time","what did i say"]) {
            let line=book.entries.dropLast().last{$0.kind == .chat && $0.mine && !$0.text.isEmpty}
            if let m=line {d.anchor=m.id;d.source=nil;respond("你上一句是「\(m.text.brief(110))」。","You said “\(m.display(true).brief(140))”.",d,buttons:["diary"])}
            else {respond("还没翻到更早的消息。","There isn’t an earlier message here yet.",d)}
            return true
        }
        if let hit=raw.match(#"^(?:帮我)?(?:查一下|搜一下|找一下|搜搜|翻翻|找找|search for |find )(.+)$"#) {
            let term=hit[1].speech
            if let result=book.entries.dropLast().reversed().first(where:{$0.display(en).folded.contains(term) && $0.special==nil && ($0.kind != .chat || $0.mine)}) {
                d.source=result.id;d.scope=result.kind
                respond("找到这条了。\n"+result.display(false).brief(100),"Found this.\n"+result.display(true).brief(120),d,buttons:["read"],reference:result.id)
            } else {respond("没搜到「\(term)」。换个词试试？","No matches for “\(term)”. Another word?",d)}
            return true
        }
        return false
    }

    func converse(_ raw:String,_ q:String,_ action:String?,_ initial:Dialogue,_ old:UUID?) {
        var d=initial
        d.topic="chat";d.source=nil;d.anchor=d.lastMessage;d.scope=nil;d.matches=nil
        if action=="quiet" || ["低电量","开启低电量","别催我","不要催我","low power"].contains(q) {
            book.quiet=true
            respond("好，先安静一会儿。清单原样留着。","Quiet for now. Everything’s still on your list.",d,buttons:["back"]);return
        }
        if action=="back" || ["恢复正常","退出低电量","我有电了","back to normal"].contains(q) {
            book.quiet=false;respond("回来啦。","Welcome back.",d);return
        }
        if action=="listen" || q.hasAny(["听我说","只想说说","不想听建议","不想要建议","不想被管","别教我","just listen"]) {
            d.listening=true
            if action==nil,remoteEnabled,raw.count>12,MasterContext.allowed(raw),!PersonalReading.decline(q) {
                generateConversation(raw,d);return
            }
            respond("嗯，我听着。","I’m listening.",d);return
        }
        if q.hasAny(["给点建议","你觉得呢","你说呢","怎么办","怎么做","建议一下","what do you think"]) {d.listening=false}
        if action==nil && remoteEnabled {
            d.source=initial.source;d.scope=initial.scope
            generateConversation(raw,d);return
        }
        let nickname=book.name.isEmpty ? "":"，"+book.name
        if ["hi","hey","hello","master","你好","嗨","哈喽","在吗","在不在","早安","早","晚上好","早上好","在嘛"].contains(q) {
            if q.hasPrefix("在") && d.turn % 2==0 {respond("在呢。","Right here.",d);return}
            if ["你好","嗨","hello","hey","哈喽"].contains(q) && d.turn % 2==0 {respond("嘿"+nickname+"。","Hey there.",d);return}
            let hello=q.hasPrefix("早") ? "早"+nickname+"。昨晚睡得怎么样？":q.hasPrefix("在") ? "在。怎么啦？":"嗨"+nickname+"，今天过得怎么样？"
            respond(hello,book.name.isEmpty ? "Hey. How’s it going?":"Hey, \(book.name). How’s your day?",d)
            return
        }
        if ["谢谢","好哒","谢谢你","好","好呀","算了","好吧","ok","thanks","thank you","晚安","拜拜","good night"].contains(q) {
            let night=q=="晚安" || q=="good night"
            respond(night ? "晚安，明天见。":q.contains("谢") ? "不客气呀。":"好。",night ? "Sleep well.":q.contains("thank") ? "Of course.":"Okay.",d);return
        }
        if q.hasAny(["好累","好困","很累","累死","没电","累了","疲惫","exhausted","so tired"]) || q=="累" {
            d.topic="tired"
            respond(d.listening ? "嗯。今天先不分析，想说什么就说什么。":q.hasAny(["困","睡"]) ? "困到懒得从沙发挪到床上的那种吗。":"今天先不问你进度。让我在这儿陪你歇会儿。",
                    d.listening ? "I’m listening. No need to make it tidy.":"No progress report today. Let’s just sit here for a bit.",d);return
        }
        if initial.topic=="tired" && q.hasAny(["都有","都是","都累","人和事","心累","后者","both","latter"]) {
            respond("那就不用把今天从头讲一遍。现在脑子里还在转的，是哪件事？","You don’t need to unpack the whole day. What’s still on your mind?",d);return
        }
        if q.hasAny(["你能干嘛","你能做什么","能帮我什么","what can you do"]) {
            respond("可以陪你聊，也能翻你记过的事。比如「上次送小林什么了」「明天有什么安排」。要改日程，我会先问你。","We can talk, look up past gifts or check tomorrow’s plans. I’ll ask before changing your schedule.",d);return
        }
        generateConversation(raw,d)
    }
}
