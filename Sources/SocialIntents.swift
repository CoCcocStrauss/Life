import Foundation

extension Store {
    func socialRequest(_ raw:String,_ q:String,_ d:inout Dialogue)->Bool{
        if let a=raw.match(#"^(?:我)?(?:想认识|想见|想约|i want to meet )\s*([^，。,！!？?\s]{1,16})[。！!]*$"#),!q.hasAny(["谁","吗","怎么","但是","还是","不想"]) {
            let name=canon(a[1])
            if let old=previousPlan(name){
                d.source=old.id;respond("还记着呢。","It's already in Meetups.",d,buttons:["read"],reference:old.id);return true
            }
            var m=visitDraft(nil,name:name,stage:.idea)
            m.text=raw;m.file?.intro=q.contains("认识") || q.contains("want to meet")
            saveFromChat(m,d,ask:true);return true
        }
        if let a=raw.match(#"^(?:约了|约好和|跟|和)(.{1,12}?)(?:约了|约好)?(今天|明天|后天)(.{0,30})$"#),!raw.hasAny(["？","?","吗","想和","不知道"]),q.hasAny(["约","见面","吃饭","见一面","喝咖啡"]){
            let name=canon(a[1])
            let moment=Moment(a[2]+a[3],now:Date())
            guard let day=moment.date,!moment.invalid else{return false}
            var m=visitDraft(previousPlan(name),name:name,stage:.date)
            let clock=moment.clock ?? "12:00"
            let p=clock.split(separator:":").compactMap{Int($0)}
            m.date=p.count==2 ? Calendar.current.date(bySettingHour:p[0],minute:p[1],second:0,of:day) ?? day:day
            m.time=moment.clock ?? ""
            m.text=a[2]+a[3];m.english=nil
            saveFromChat(m,d,ask:true);return true
        }
        if !raw.hasAny(["什么","啥","？","?"]),let a=raw.match(#"^下次(?:和|跟|见到|见)?(.{1,12}?)(?:见面时|见面|的时候|时|，|,)?((?:记得|想|要|提醒我)?(?:问|聊|说|带|还|告诉).+)$"#){
            let who=canon(a[1])
            let before=previousPlan(who)
            var m=visitDraft(before,name:who,stage:before?.visitState ?? .idea)
            if m.text.isEmpty {m.text="下次见";m.english="Next time"}
            let open=m.pendingTopic
            m.file?.topic=[open,a[2]].filter{!$0.isEmpty}.joined(separator:"\n")
            m.file?.discussed=false
            saveFromChat(m,d,ask:true);return true
        }
        if q.hasAny(["下次","还没问","想问","没聊","见面聊","next time"]),
           let name=names.first(where:{q.contains($0.folded) || ($0=="Lin" && q.contains("小林"))}) {
            let open=withPerson(name).filter{!$0.pendingTopic.isEmpty}
            if let top=open.first {
                d.source=top.id
                let text=open.map(\.pendingTopic).joined(separator:"\n")
                respond(text,text,d,buttons:["read"],reference:top.id);return true
            }
        }
        if let b=raw.match(#"^(?:记一下|记住)?(.{1,14}?)(?:的)?生日(?:是)?\s*(\d{1,2})[月./-](\d{1,2})日?[。]?$"#),let month=Int(b[2]),let day=Int(b[3]) {
            let calendar=Calendar.current
            guard let date=calendar.date(from:DateComponents(year:2000,month:month,day:day)),calendar.component(.month,from:date)==month,calendar.component(.day,from:date)==day else{
                respond("这一天好像不存在，再核对一下？","Could you check that date?",d);return true
            }
            let name=canon(b[1])
            var m=withPerson(name).first{$0.kind == .birthday} ?? Item(kind:.birthday,text:name,mine:true)
            m.planned=date
            saveFromChat(m,d,ask:true);return true
        }
        if let a=raw.match(#"^(?:今天|昨天|上次)?(.{1,12}?)(?:送了我|送我了|送给我了?|给我送了|送我|送过我)(.+?)[。！!]*$"#) {
            let name=canon(a[1])
            if a[2].hasAny(["什么","啥","吗","？","?"]) {
                let gifts=withPerson(name).filter{$0.incomingGift}
                if let m=gifts.first{
                    d.source=m.id
                    respond("\(shortDate(m.date,false))，\(name) 送了你\(m.text)。","On \(shortDate(m.date,true)), \(name) gave you \(m.text).",d,buttons:["read"],reference:m.id)
                }else {respond("还没记过从 \(name) 那里收到的礼物。","No gifts from \(name) recorded.",d)}
                return true
            }
            if !q.hasAny(["想让","想要","假如","如果","希望","要是","不要"]) {
                var m=Item(kind:.gift,text:a[2],date:shiftDay(Date(),q.hasPrefix("昨天") ? -1:0),mine:true,person:name)
                m.received=true
                saveFromChat(m,d,ask:true);return true
            }
        }
        if let a=raw.match(#"^(?:今天|昨天)?(?:我)?(?:送了|送给)(.{1,12}?)(一(?:个|条|支|份|本|束|张|对|盒|套|只).+?)[。！!]*$"#),!q.hasAny(["什么","吗","啥"]),!raw.hasAny(["？","?"]) {
            let m=Item(kind:.gift,text:a[2],date:shiftDay(Date(),q.hasPrefix("昨天") ? -1:0),mine:true,person:canon(a[1]))
            saveFromChat(m,d,ask:true);return true
        }
        return false
    }
}

// A meal is one visit, even when several people were there. Never make a
// contact called "friends" or use the current task to resolve a meal.
enum MeetupWords {
    static let vague=["朋友","朋友们","几个朋友","我的朋友","一群朋友","好朋友","一个朋友","同学","同事","大家","他们","她们","别人","朋友一起","friends","some friends","a friend","my friends"]
    static func unspecified(_ value:String)->Bool {value.clean.isEmpty || vague.contains(value.clean.folded)}
    static func affirmative(_ value:String)->Bool {
        value.speech.match(#"^(?:好[的啊呀哇哒嘞啦]?|行啊?|可以[呀啊的]?|嗯嗯?|对[呀的啊]?|是的|没错|确认|就这样|记吧|yes|yeah|ok(?:ay)?)$"#) != nil
    }
    static func finished(_ q:String)->Bool {
        q.match(#"^(?:(?:不是|不对|我说的是|我|那顿饭|那件事|这件事|这顿饭|和朋友一起吃饭|和朋友吃饭)[，,！! ]*)*(?:我)?(?:已经|早就|刚刚|刚|已)?(?:做完|完成|吃完|吃过|见过|结束|搞定)了?[啦啊呀]?$|^(?:i )?(?:already )?(?:did it|finished it|ate|had dinner)$"#) != nil
    }
    static func past(_ raw:String)->(who:String,what:String,offset:Int)? {
        guard !raw.hasAny(["?","？","\n"]),raw.count<=105 else{return nil}
        let line=raw.dropPattern(#"[，,。！!~～.\s]+$"#)
        let cn=line.match(#"^(?:帮我)?(?:记一下|记录|记下)?(?:我)?(今天|今日|昨晚|昨天|前天|今晚|刚才|刚刚)?(?:我)?(?:已经|刚刚|刚)?(?:和|跟|与)\s*(.{1,48}?)(?:一起)?(吃饭了|吃过饭了?|吃完饭了?|吃了(?:个|顿)?(?:早饭|午饭|晚饭|晚餐|午餐|早餐|饭|火锅|日料)|去吃饭了|见了面|见面了|喝了(?:杯)?咖啡|看了(?:场)?电影)(?:了|呢|啦|呀|啊|哦)*$"#)
        if let a=cn,!a[2].hasAny(["不是","已经","可能","要去","不想","刚才","没有","打算","没","要","别","谁","想","约好","明天","后天","下周"]) {
            return (a[2].clean,a[3],a[1]=="前天" ? -2:["昨天","昨晚"].contains(a[1]) ? -1:0)
        }
        if let a=line.match(#"^(?:(today|yesterday) )?i (?:had|ate) (dinner|breakfast|lunch) with (.+?)(?: (today|yesterday))?$"#){
            return (a[3],a[2],(a[1]+a[4]).folded=="yesterday" ? -1:0)
        }
        return nil
    }
}
extension Store {
    func guestList(_ text:String,allowSingle:Bool)->[String]?{
        let raw=text.dropPattern(#"^[\s:：,，!！]+|[\s。！!~～.]+$"#)
        guard !raw.isEmpty,raw.count<=108,!raw.hasAny(["?","？","\n","不是","不对","不确定","算了","取消","不记","的话","明天","今天","昨天","后天","已经","指的是","具体","约见","不想","一起","开心","我想","时间","吃饭","做完","好呀","谁","什么","是否","可能","还有吗","改到","不对","不用","没有","还没","就是","见面","换成","待办","并且","提醒","我说","花了","是指","不去","并非","的话","应该","我和","我们","先别"]),
              !MeetupWords.affirmative(raw),!MeetupWords.unspecified(raw) else{return nil}
        if let exact=names.first(where:{$0.folded==raw.folded}) {return [exact]}
        let clean=raw.replacingOccurrences(of:#"(?:[、，,;；/＋+&\s]+|\band\b|以及|还有|和|跟)"#,with:" ",options:[.regularExpression,.caseInsensitive])
        let parts=clean.split(separator:" ").map(String.init)
        guard (1...12).contains(parts.count),allowSingle || parts.count>1 else{return nil}
        var people=[String]()
        for word in parts {
            guard !MeetupWords.unspecified(word),!MeetupWords.affirmative(word),
                  word.match(#"^(?:[A-Za-z][A-Za-z_.-]{0,18}|[\p{Han}]{1,5}|[a-zA-Z\p{Han}][a-zA-Z\p{Han}0-9_]{1,8})$"#) != nil,
                  !["and","with","please","no","cancel","never","mind","maybe","i","me","不","了","好","这个","那件事","啊","随便","我","忘了","不知道","第一个","第二个","再说","没事","算啦"].contains(word.folded) else{return nil}
            let p=canon(word)
            if !people.contains(where:{$0.folded==p.folded}) {people.append(p)}
        }
        return people.isEmpty ? nil:people
    }

    func askGuests(_ m:Item,_ initial:Dialogue,again:Bool=false){
        var d=initial
        d.queued=m;d.topic="guestPrompt";d.pending=nil;d.matches=nil;d.query=nil
        d.filingOrigin=d.filingOrigin ?? d.lastMessage
        let meal=m.text.hasAny(["饭","餐","吃","lunch","dinner","breakfast"])
        respond(again ? "嗯，是这次见面。都有谁呀？":meal ? "和谁一起吃的呀？":"这次见到谁啦？",
                meal ? "Who did you eat with?":"Who did you meet?",d,buttons:["no"])
    }

    func offerVisit(_ draft:Item,_ people:[String],_ initial:Dialogue,confirmed:Bool){
        var d=initial,m=draft
        let origin=d.filingOrigin ?? d.lastMessage
        if let id=d.lastMessage {update(id){$0.restricted=true}}
        if let id=origin {update(id){$0.restricted=true}}
        if let prior=item(m.id),Set(prior.attendees) != Set(people) {m.id=UUID();m.file=Detail(desk:"visit")}
        m.setAttendees(people)
        if let existing=book.entries.first(where:{entry in
            entry.visitState == .met && sameDay(entry.date,m.date) && entry.text==m.text &&
            Set(entry.attendees.map(\.folded))==Set(m.attendees.map(\.folded))
        }) {
            d.queued=nil;d.source=existing.id;d.topic="record";d.undo=nil
            respond("这次见面已经记过了。","That meetup is already saved.",d,reference:existing.id);return
        }
        if people.count==1,let previous=previousPlan(m.person),previous.attendees.count==1 {
            let label=m.text,day=m.date
            m=visitDraft(previous,name:m.person,stage:.met);m.text=label;m.date=day;m.english=nil
        }
        d.filingOrigin=origin
        saveFromChat(m,d,ask:!confirmed || item(m.id) != nil)
    }

    func guestReply(_ raw:String,_ q:String,_ action:String?,_ d:inout Dialogue)->Bool {
        guard !d.listening else{return false}
        let explain=q.hasAny(["具体的人","具体朋友","约见的人","见面的人","具体的朋友"]) && q.hasAny(["是指","指的是","我说的","我是说"])
        if action==nil,d.topic=="record",let saved=item(d.source),saved.visitState == .met,explain {
            if let id=d.lastMessage{update(id){$0.restricted=true}}
            respond("嗯，\(saved.attendeeLabel) 都在这次见面里。","Yes, this meetup includes \(saved.attendees.joined(separator:", ")).",d,reference:saved.id)
            return true
        }
        if var m=d.queued,m.visitState == .met,d.meal==nil {
            let missing=MeetupWords.unspecified(m.person)
            if missing {m.setAttendees([])}
            if action=="no" || ["取消","算了","不用","不要","先不记","不记了","no","cancel"].contains(q){
                d.queued=nil;d.topic="";d.filingOrigin=nil
                respond("好，没记。","Okay, nothing saved.",d);return true
            }
            if explain || MeetupWords.finished(q) || (missing && (action=="yes" || MeetupWords.affirmative(q))) {
                if missing {askGuests(m,d,again:true)}
                else {offerVisit(m,m.attendees,d,confirmed:false)}
                return true
            }
            if action==nil,MeetupWords.affirmative(q),!missing{ return false }
            if action==nil,!raw.hasAny(["?","？","\n"]),MeetupWords.past(raw)==nil {
                let split=raw.match(#"^(好[的啊呀哇哒嘞啦]?|对[的呀啊]?|没错|是的|嗯嗯?|可以呀?|行啊?|确认|yes|yeah|okay|ok)(?:[，,。！!：:\s]+|(?=具体|朋友|就是|分别|名字))(.+)$"#)
                let piece=split?[2] ?? raw
                let marked=piece.match(#"^(?:不对[，, ]*|不是[，, ]*|其实)?(?:具体的?朋友|具体的?人|一起吃饭的(?:人)?|一起的(?:人)?|朋友(?:的名字)?|约见的(?:具体的?)?人|名字|见面的(?:人)?|同行的(?:人)?|还有|分别|具体|是|就是|with|friends?|it was|they were)(?:分别)?(?:是|有|叫)?[：:\s]*(.+)$"#)
                let candidate=marked?[1] ?? piece
                let allowSingle=marked != nil || names.contains(where:{$0.folded==candidate.speech}) || candidate.speech.match(#"^(?:[a-z]{2,12}|[小阿老][\p{Han}]{1,3})$"#) != nil
                if (missing || marked != nil || split != nil),let list=guestList(candidate,allowSingle:allowSingle) {
                    let people=piece.hasPrefix("还有") ? m.attendees+list:list
                    offerVisit(m,people,d,confirmed:split != nil && !q.hasAny(["不对","不是","不确定","先别"]));return true
                }
                if marked != nil || split != nil && !raw.hasAny(["明天","后天","下周"]) {
                    if let id=d.lastMessage{update(id){$0.restricted=true}}
                    if missing {askGuests(m,d,again:true)}
                    else {offerVisit(m,m.attendees,d,confirmed:false)}
                    return true
                }
            }
        }
        guard action==nil else{return false}
        if let p=d.pending,p.kind == .task,p.item==nil,MeetupWords.finished(q),
           let a=MeetupWords.past("和"+p.title.dropPattern(#"^(?:和|跟)"#).dropPattern(#"了$"#)+"了"),p.title.match(#"^(和|跟)"#) != nil {
            var next=Dialogue(lastMessage:d.lastMessage)
            next.filingOrigin=d.filingOrigin ?? p.origin
            return startVisit(a,next)
        }
        guard let event=MeetupWords.past(raw),book.automaticFiling != false || raw.hasAny(["记一下","记录","记下"]) else{return false}
        return startVisit(event,Dialogue(lastMessage:d.lastMessage),explicit:raw.hasAny(["记一下","记录","记下"]))
    }
    private func startVisit(_ event:(who:String,what:String,offset:Int),_ d:Dialogue,explicit:Bool=false)->Bool {
        if let id=d.lastMessage{update(id){$0.restricted=true}}
        let row=Item(kind:.people,text:event.what,date:shiftDay(now,event.offset),mine:true,stage:2,file:Detail(desk:"visit"))
        if MeetupWords.unspecified(event.who){askGuests(row,d);return true}
        guard let people=guestList(event.who,allowSingle:true) else{askGuests(row,d,again:true);return true}
        offerVisit(row,people,d,confirmed:explicit)
        return true
    }
}
