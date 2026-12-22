import Foundation

extension Store {
    func saveFromChat(_ m:Item,_ initial:Dialogue,ask:Bool=false){
        var d=initial
        d.pending=nil;d.queued=nil;d.beforeReview=nil;d.undo=nil;d.meal=nil;d.existingMeal=nil
        if let existing=existing(m) {
            d.source=existing.id
            respond("已经有了，给你翻出来了。","Already here. I found the original.",d,buttons:["read"],reference:existing.id);return
        }
        let tool=m.desk
        let name=m.kind == .wish ? "心愿单":m.breathing != nil ? "哮喘记录":m.checkInMood != nil ? "心理":m.file?.desk.isMedia==true ? "豆花":tool?.cn ?? m.kind.title(false)
        let eng=m.kind == .wish ? "Wishlist":m.breathing != nil ? "Asthma":m.checkInMood != nil ? "Mind":m.file?.desk.isMedia==true ? "Douhua":tool?.english ?? m.kind.title(true)
        if ask {
            d.beforeReview=item(m.id)
            d.queued=m;d.topic="captureReview";d.filingOrigin=d.filingOrigin ?? d.lastMessage
            if let cents=m.cents,m.kind == .expense,m.paid==nil {
                let batch=m.supply.map{"   "+tr("库存 ","Stock ")+String($0.count)+(en ? "":$0.unit)} ?? ""
                let preview=m.text.brief(30)+"   ¥"+money(cents)+batch
                respond(preview,preview,d,buttons:["yes","no"]);return
            }
            if m.balance,let paid=m.paid,let share=m.cents {
                respond("\(m.text)你付了 ¥\(money(paid))，自己这份 ¥\(money(share))。把 \(m.person) 的 ¥\(money(m.outstanding)) 放进待收？","You paid ¥\(money(paid)) for \(m.text). Your share is ¥\(money(share)). Track ¥\(money(m.outstanding)) from \(m.person)?",d,buttons:["yes","no"]);return
            }
            if m.kind == .birthday {
                respond("\(m.text) 的生日记成 \(shortDate(m.planned ?? now,false))？","Save \(shortDate(m.planned ?? now,true)) as \(m.text)’s birthday?",d,buttons:["yes","no"]);return
            }
            if m.kind == .gift {
                let title=m.incomingGift ? "\(m.person) 送你\(m.text)":"你送给 \(m.person) \(m.text)"
                respond("记下「\(title)」？","Save \(m.text) \(m.incomingGift ? "from":"for") \(m.person)?",d,buttons:["yes","no"]);return
            }
            if m.kind == .measure {
                if m.reading != nil {
                    respond(m.readingSummary(false,now:now),m.readingSummary(true,now:now),d,buttons:["yes","no"]);return
                }
                let reading=[m.text,m.measure ?? "",m.unit ?? ""].filter{!$0.isEmpty}.joined(separator:"  ")
                respond(reading,reading,d,buttons:["yes","no"]);return
            }
            let title=m.person.isEmpty || m.text.contains(m.attendeeLabel) ? m.text:m.attendeeLabel+"  "+m.text
            if let state=m.visitState,state != .met {
                let note=m.pendingTopic.isEmpty ? m.text:m.pendingTopic
                let title=note.contains(m.person) ? note:m.person+"  "+note
                respond("「\(title.brief(58))」留在约见里？","Save “\(title.brief(65))” to Meetups?",d,buttons:["yes","no"]);return
            }
            if item(m.id)?.visitState != nil && m.visitState == .met {
                respond("和 \(m.person) 的那次约见，改成见过了？","Mark your meetup with \(m.person) as held?",d,buttons:["yes","no"]);return
            }
            respond("「\(title.brief(55))」记到\(name)？","Save “\(title.brief(65))” to \(eng)?",d,buttons:["yes","no"])
            return
        }
        let old=item(m.id)
        saveRecord(m)
        guard error==nil else{respond("这条没能写入本机。","I couldn’t save that here.",d);return}
        d.source=m.id;d.scope=m.kind;d.undo=Correction(original:old,saved:m);d.topic="record"
        var cn="放进\(name)了。",english="Saved in \(eng)."
        switch m.file?.desk {
        case "expense":
            if let cents=m.cents {cn="\(m.text)，¥\(money(cents))。";english="\(m.text), ¥\(money(cents))."}
        case "visit":
            if old?.pendingTopic != m.pendingTopic && !m.pendingTopic.isEmpty {
                cn="放在和\(m.person)见面要聊的事里了。";english="I’ve saved that for your next conversation with \(m.person).";break
            }
            if m.visitState != .met {
                cn=m.visitState == .date ? "见\(m.person)的时间记好了。":m.file?.intro==true ? "好，先记着想认识 "+m.person+"。":"留给下次见 "+m.person+" 的时候。"
                english="Saved for your next meetup."
                break
            }
            let dates=meetings(m.person).filter{$0.id != m.id && $0.date<m.date}
            if let previous=dates.first{
                let n=Calendar.current.dateComponents([.day],from:dayStart(previous.date),to:dayStart(m.date)).day ?? 0
                cn="记好了。"+(n>0 ? "上次见 \(m.person) 还是 \(n) 天前。":"今天又碰面啦。")
                english="Logged. Your previous meetup was \(n) days earlier."
            } else {cn="记下和 \(m.person) 的这次见面了。"}
        case "buy","try","learn","dream":
            if m.done {cn="「\(m.text.brief())」真的实现了。给当时的你打个勾。";english="You made “\(m.text.brief())” happen."}
            else if m.stage==2 {cn="那就先放下。想过这件事的那一天还留着。"}
            else {cn="好，留在心愿单里。"}
        case "video","link","board","material":
            cn="收好了。"+(m.file?.marker.isEmpty==false ? "你说的那一段也标上了。":"")
        case "edge":cn="连上了，\(m.person) 和 \(m.file?.peer ?? "")。"
        case "closet":cn=old==nil ? "「\(m.text.brief())」进衣柜了。":"今天穿的这件，记好了。"
        case "want":cn="留在「想认识」了。"
        case "lesson":cn="记下了，下次提到这件事我再翻出来。"
        default:break
        }
        respond(cn,english,d,buttons:["read","undo"],reference:m.id,filed:[m.id],compact:m.visitState == .met)
    }

    func lifeRequest(_ raw:String,_ q:String,_ action:String?,_ d:inout Dialogue)->Bool {
        if var m=d.queued {
            d.queued=nil
            if action=="yes" || (m.reading != nil && ["是的","没错","是啊","对呀","对啊","没问题","是这样"].contains(q)) || (m.visitState == .met && MeetupWords.affirmative(q)) || ["对","对的","好","好的","就这样","行","嗯","嗯嗯","确认","可以","记吧","是","yes","ok","okay"].contains(q){
                if d.topic=="captureReview" && (m.reading != nil || m.breathing != nil || m.file?.desk.isMedia==true || m.visitState == .met) {
                    let live=m.breathing==nil ? item(m.id):breathDay(m.date)
                    if live != d.beforeReview {
                        d.beforeReview=nil
                        respond("刚才这条有变化，你再看一下。","That entry changed. Please review it again.",d,reference:live?.id)
                        return true
                    }
                }
                d.beforeReview=nil
                if (d.topic=="priceFix" || d.topic=="visitBill"),let saved=d.undo?.saved,item(saved.id) != saved {
                    respond("原记录改过了，先不动。","The original changed. I left it alone.",d)
                    return true
                }
                m.reading?.tentative=false
                if let visit=d.meal {recordMeal(m,visit:visit,dialogue:d)}
                else {saveFromChat(m,d)}
                return true
            }
            d.beforeReview=nil;d.meal=nil;d.existingMeal=nil;d.filingOrigin=nil
            if action=="no" || ["不要","不","取消","算了","不用","no","cancel"].contains(q){
                respond("好，不记。","Okay, I’ll leave it.",d);return true
            }
        }
        if d.topic=="hello" && (action=="skipHello" || action=="laterHello" || ["下周再说","下周再问我","不再提","别再提了","next week","skip this"].contains(q)) {
            let later=action=="laterHello" || q.contains("下周") || q=="next week"
            if later {
                book.snoozeUntil=shiftDay(now,7)
                let id=d.source;book.surfaced?.removeAll{$0==id}
            }
            d.topic=""
            respond(later ? "行，下周再聊。":"好，这条不再翻出来了。",later ? "Next week, then.":"I’ll skip this one.",d);return true
        }
        if let v=raw.match(#"^(?:别再提|以后别提|不要再提|stop mentioning )(.+?)了?[。！!]*$"#),!v[1].clean.isEmpty{
            var list=book.avoid ?? [];list.append(v[1].clean.folded);book.avoid=list
            respond("好，我不会主动提了。","I won't bring it up.",d);return true
        }
        if ["多找我聊聊","主动一点","主动点","经常找我聊天","check in often","少找我聊天","偶尔找我","别主动找我","no check-ins"].contains(q) {
            book.frequency=q.hasAny(["别","no "]) ? 0:q.hasAny(["少","偶尔"]) ? 1:2
            respond("好，按这个节奏来。","I’ll follow that pace.",d);return true
        }
        if ["替我决定","帮我决定","pick one","十分钟","10 min","重新开始","fresh start","脑内清空","brain dump"].contains(q){
            panel=q.hasAny(["决定","pick"]) ? .pick:q.hasAny(["分钟","min"]) ? .quick:q.hasAny(["清空","dump"]) ? .batch:.reset
            respond("来。","Here you go.",d);return true
        }
        if let v=raw.match(#"^(?:以后叫我|call me )\s*([^，。,!？?！\d]{1,18})$"#),!q.hasAny(["点","起床","开始","睡觉","工作"]) {
            book.name=v[1].clean;respond("好，\(book.name)。","Okay, \(book.name).",d);return true
        }
        if let v=raw.match(#"^(?:写进说明书|加入说明书|我的说明书|add to my profile)[：:，\s]*(.+)$"#) {
            book.about=[book.about,v[1]].filter{!$0.isEmpty}.joined(separator:"\n")
            respond("写进你的说明书了。","Added to your profile.",d);return true
        }
        if let v=raw.match(#"^(?:当前阶段|当前章节|这一阶段叫|my chapter)[：:，\s]+(.+)$"#) {
            book.chapter=v[1];respond("那这一章就叫「\(v[1])」。","This chapter is “\(v[1])”.",d);return true
        }
        if let v=raw.match(#"^(?:新建主线|添加主线|new track)[：:\s]*(.+)$"#){
            if !tracks.contains(where:{$0.name==v[1]}) {saveTrack(Track(name:v[1]),voice:Voice())}
            respond("「\(v[1])」在主线里了。","“\(v[1])” is in your tracks.",d);return true
        }
        if let v=raw.match(#"^(?:打开|看看|看一下|查看|open |show )(?:我的)?(.+?)[。？?]?$"#){
            let key=v[1].speech
            if let door=ChatDoor.find(key){doorReply(door,from:d);return true}
            if let tool=activeTools.first(where:{$0.name.folded==key || $0.alias.folded==key && !$0.alias.isEmpty}){
                panel = .screen(.custom(tool.id));respond(tool.name,tool.name,d);return true
            }
            let mapping:[String:Panel]=["我":.profile,"说明书":.profile,"profile":.profile,"主线":.tracks,"生活主线":.tracks,"tracks":.tracks,"规则":.rules,"rules":.rules,"封面":.cover,"cover":.cover,"偏好":.settings,"settings":.settings,"推荐":.mix,"申请追踪":.list(.application)]
            if ["哮喘","哮喘记录","心理","心情","体重","血糖","asthma","mind","weight","glucose"].contains(key){
                metricRequest=["体重","weight"].contains(key) ? 0:["血糖","glucose"].contains(key) ? 1:["哮喘","哮喘记录","asthma"].contains(key) ? 2:3
                panel = .screen(.family("measure"))
            }
            else if ["豆花","书影音","douhua","media"].contains(key){panel = .screen(.family("media"))}
            else if let target=mapping[key] {panel=target}
            else if let room=Kind.rooms.first(where:{$0.title(false)==key || $0.title(true).folded==key || $0.serviceTitle(false)==key || $0.serviceTitle(true).folded==key}) {panel = .section(room)}
            else if let t=Desk.all.first(where:{$0.cn==key || $0.english.folded==key}){openTool(t)}
            else if let name=names.first(where:{$0.folded==key}){panel = .person(name)}
            else{return false}
            respond("在这里。","Here you go.",d);return true
        }
        if ["翻点有意思的","你想聊什么","你想聊啥","陪我聊聊","有什么新鲜事","surprise me"].contains(q) {
            let before=book.entries.count
            checkIn(force:true)
            if before==book.entries.count {return false}
            return true
        }
        if let link=WebClip.parse(raw),!q.hasAny(["别存","不收藏","不要存","don't save"]) {
            var key=q.hasAny(["视频","video"]) ? "video":"link"
            if q.hasAny(["资料","论文","pdf"]) {key="material"}
            var entry=Item(kind:.clips,text:link.title,mine:true)
            var f=Detail(desk:key,url:link.url.absoluteString)
            if let v=raw.match(#"(\d{1,3}:[0-5]\d)([^，。\n]*)"#) {f.marker=v[0].brief(45)}
            if let v=raw.match(#"(?:想和|想跟|和|跟)([^，。\s]{1,7}?)(?:一起|去看|去吃|去玩)"#){entry.person=v[1];f.note=raw.components(separatedBy:link.url.absoluteString).last?.clean ?? ""}
            entry.file=f
            saveFromChat(entry,d,ask:!link.xhs && !q.hasAny(["收藏","保存","save","存一下"]));return true
        }
        if let id=d.source,var m=item(id),var info=m.file,m.kind == .clips {
            if let a=raw.match(#"^(?:标记|记在|mark )?\s*(\d{1,3}:[0-5]\d.*)$"#) {
                info.marker=a[1]
            } else if let a=raw.match(#"^(?:这条)?(?:想和|想跟|留给|和|跟)(.{1,12}?)(?:一起.*|去吃.*|去玩.*)$"#){
                m.person=a[1];info.note=raw
            } else if let a=raw.match(#"^(标签|地点|备注|tag|place|note)[：:\s]+(.+)$"#) {
                if ["标签","tag"].contains(a[1].folded){info.tag=a[2]}
                else if ["地点","place"].contains(a[1].folded){info.place=a[2]}
                else {info.note=a[2]}
            } else if ["是视频","这是视频","video"].contains(q) {info.desk="video"}
            if info != m.file || m.person != item(id)?.person {
                m.file=info;saveFromChat(m,d);return true
            }
        }
        if let a=raw.match(#"^(?:我和|我跟|和|跟)?(.{1,12}?)(?:上次什么时候见面|上次见面是什么时候|多久没见了|见过几次|见了几次|上次见面|多久没见)[啊呀呢？?]*$"#) ?? raw.match(#"^when did i last meet (.+?)\??$"#){
            let name=canon(a[1])
            let rows=meetings(name)
            if let last=rows.first{
                d.source=last.id
                respond("记过 \(rows.count) 次。最近一次是 \(shortDate(last.date,false))，「\(last.text)」。","\(rows.count) recorded. Last met on \(shortDate(last.date,true)), “\(last.text)”.",d,buttons:["read"],reference:last.id)
            } else {respond("没翻到和 \(name) 见面的记录。","No meetups with \(name) recorded.",d)}
            return true
        }
        if socialRequest(raw,q,&d){return true}
        if let pair=raw.match(#"^(.{1,10}?)(?:和|跟)(.{1,10}?)(?:认识吗|有共同朋友吗|的共同朋友)(?:[？?])?$"#){
            let a=canon(pair[1]),b=canon(pair[2]),known=connections(a).contains(b)
            let shared=Set(connections(a)).intersection(connections(b)).sorted().joined(separator:"、")
            respond((known ? "记过，他们认识。":"还没记过他们认识。")+(shared.isEmpty ? "":"都认识 \(shared)。"),(known ? "Yes, you linked them.":"No direct link recorded.")+(shared.isEmpty ? "":" Both know \(shared)."),d);return true
        }
        if let pair=raw.match(#"^(?:记一下|记住|记录)?([^，。？? ]{1,12}?)(?:和|跟)([^，。？? ]{1,12}?)(?:互相)?认识(?:了)?[。！!]*$"#),canon(pair[1]) != canon(pair[2]),!q.hasAny(["我想","不认识","希望","介绍"]){
            let a=canon(pair[1]),b=canon(pair[2])
            var m=Item(kind:.people,text:a+" ↔ "+b,mine:true,person:a)
            m.file=Detail(desk:"edge",peer:b);saveFromChat(m,d,ask:!q.hasPrefix("记"));return true
        }
        if !d.listening,!raw.hasAny(["?","？","吗"]),MeetupWords.past(raw)==nil,let v=raw.match(#"^(?:帮我)?(?:记一下|记录|记下)?(今天|昨天|前天)?(?:我)?(?:和|跟)([^，。 ]{1,10}?)(见面了|见了面|吃了饭|吃饭了|去吃了|去吃饭了|喝了咖啡|见面，|见面 |去了|一起去了)(.*)$"#) ?? raw.match(#"^(?:i )?met ([^ ,]+)(.*)()()$"#){
            let english=v[4].isEmpty && raw.lowercased().contains("met ")
            let name=canon(english ? v[1]:v[2])
            let text=english ? (v[2].clean.isEmpty ? "Met "+name:v[2].clean):v[3]+v[4]
            let previous=previousPlan(name)
            var m=visitDraft(previous,name:name,stage:.met)
            m.text=text;m.english=nil;m.date=shiftDay(Date(),v[1]=="昨天" ? -1:v[1]=="前天" ? -2:0)
            saveFromChat(m,d,ask:previous != nil || !q.hasAny(["记一下","记录","记下"]));return true
        }
        if let v=raw.match(#"^(?:我)?(?:买到了|买了|实现了|不想买了|不想要了|got it|bought it|let it go)\s*(.*?)[！!。]*$"#){
            let choices=records(.wish).filter{!$0.done && (v[1].clean.isEmpty ? $0.id==d.source:$0.text.localizedCaseInsensitiveContains(v[1].clean))}
            if choices.count==1,var m=choices.first {
                let done = !q.hasAny(["不想","let it go"])
                m.done=done;m.stage=done ? 3:2;m.completed=done ? Date():nil
                saveFromChat(m,d);return true
            }
        }
        if !raw.contains("？"),let v=raw.match(#"^(?:我)?今天穿(?:了|的是)?(.+?)[。！!]*$"#),!q.hasAny(["什么","啥","怎么","?","？"]){
            let clothes=records(.things).filter{$0.file?.desk=="closet" && ($0.text.contains(v[1]) || v[1].contains($0.text))}
            if clothes.count==1,var m=clothes.first{
                var dates=m.file?.wears ?? []
                if dates.contains(where:{sameDay($0,now)}){respond("今天已经记过这件了。","Already logged today.",d);return true}
                dates.append(Date());m.file?.wears=dates;saveFromChat(m,d);return true
            }
        }
        if let v=raw.match(#"^(?:记账|花销|花了|spent|expense)[：:，\s]*([^\d¥]*?)\s*¥?(\d{1,9}(?:\.\d{1,2})?)(?:元|块)?(?:[，, ]*(.*))?$"#),let amount=Double(v[2]) {
            let title=(v[1]+v[3]).clean
            let m=Item(kind:.expense,text:title.isEmpty ? tr("消费","Purchase"):title,mine:true,cents:Int((amount*100).rounded()))
            saveFromChat(m,d,ask:q.hasPrefix("花了"));return true
        }
        if let v=raw.match(#"^(?:记录|记一下|记)?(血糖|体重|体温|glucose|weight)\s*[：:]?\s*(\d+(?:\.\d+)?)\s*(.*)$"#){
            let typed=v[3].clean
            let key=v[1].folded
            let glucose=["血糖","glucose"].contains(key)
            let known=glucose ? ["mmol/l","mg/dl"]:["体重","weight"].contains(key) ? ["kg","公斤","千克","斤","lb","lbs"]:["°c","℃","度","°f"]
            let timing=["空腹","餐后","餐前","睡前","fasting","after meal"].first{typed.lowercased().contains($0)}
            let unit=timing.map{typed.replacingOccurrences(of:$0,with:"",options:.caseInsensitive).clean} ?? typed
            guard (unit.isEmpty || known.contains(unit.folded)),let number=Double(v[2]),number.isFinite,number>0 else{
                respond("数值和单位再告诉我一次？","What were the reading and unit?",d);return true
            }
            let m=Item(kind:.measure,text:v[1],mine:true,category:timing,measure:v[2],unit:unit);saveFromChat(m,d,ask:true);return true
        }
        if (q.hasPrefix("想买") || q.hasPrefix("我想买")),quickConversation(raw,q,&d) {return true}
        if let v=raw.match(#"^(?:帮我)?(?:记一下|记录|记下|记住|添加)?(?:我)?(想认识|想买|想学|想体验|想成为|想去|加入衣柜|放进衣柜|我的第一次|经验|心愿|wishlist |i want to buy |i want to meet |wardrobe |lesson )\s*[：:，]?\s*(.+?)[。！!]*$"#),raw.match("[?？]")==nil,!q.hasAny(["要不要","怎么办","还是","推荐","吗","帮我选","但不","不知道"]) {
            let map=["想认识":"want","想买":"buy","想学":"learn","想体验":"try","想成为":"dream","想去":"go","我的第一次":"first","加入衣柜":"closet","放进衣柜":"closet","心愿":"dream","经验":"lesson","wishlist":"dream","i want to buy":"buy","i want to meet":"want","wardrobe":"closet","lesson":"lesson"]
            if let key=map[v[1].speech] {
                let t=Desk.named(key)
                var m=Item(kind:t.room,text:v[2],mine:true,person:t.isPerson ? v[2]:"")
                m.file=Detail(desk:key);saveFromChat(m,d,ask:!q.hasAny(["记","衣柜","wardrobe","心愿","wishlist","经验","lesson"]));return true
            }
        }
        for t in Desk.all where !t.virtual && t.id != "saved" {
            let prefix=t.cn
            if let v=raw.match("^(?:帮我)?(?:记一下|记录|记个|新增|记)?(?:"+prefix+"|"+t.english+")[：:\\s]+(.+)$") {
                let value=v[1].clean
                if value.isEmpty {continue}
                if t.legacy != nil && ["birthday","gift","location","measure","application","expense"].contains(t.id) {
                    chatFormOrigin=d.lastMessage;composeSeed=value;openTool(t,create:true)
                    respond("看看还差什么。","Here’s a draft.",d);return true
                }
                if ["visit","want","meet"].contains(t.id){chatFormOrigin=d.lastMessage;panel = .appointment(nil,value,.idea);respond("好，看看这次约见。","Here’s a meetup draft.",d);return true}
                if t.room == .finance || (t.room == .people && !t.isPerson){
                    chatFormOrigin=d.lastMessage;panel = .entry(t.id,nil,value)
                    respond("还有几个细节，填在这儿就好。","Here’s a draft.",d);return true
                }
                var m=Item(kind:t.kind,text:value,mine:true,person:t.isPerson ? canon(value):"")
                if t.legacy==nil || t.id=="outfit" {m.file=Detail(desk:t.id)}
                saveFromChat(m,d);return true
            }
        }
        return false
    }
    func canon(_ name:String)->String {
        if name.clean=="小林" && names.contains("Lin") && !names.contains("小林") {return "Lin"}
        return names.first{$0.folded==name.clean.folded} ?? name.clean
    }
}
