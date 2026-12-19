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
