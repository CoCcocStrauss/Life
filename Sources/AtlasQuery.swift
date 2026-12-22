import Foundation

// Relative windows are resolved again every time a saved question is opened.
enum AtlasWindow: Codable,Equatable {
    case all,days(Int),priorDay(Int),months(Int),week(Int),month(Int),year(Int),between(Date,Date)
    func range(_ now:Date,calendar:Calendar = .current)->ClosedRange<Date> {
        var c=calendar
        c.firstWeekday=2
        let day=c.startOfDay(for:now)
        func block(_ unit:Calendar.Component,_ offset:Int)->ClosedRange<Date> {
            let d=c.date(byAdding:unit,value:offset,to:now) ?? now
            guard let span=c.dateInterval(of:unit,for:d) else{return day...now}
            return span.start...max(span.start,min(now,span.end.addingTimeInterval(-0.001)))
        }
        switch self {
        case .all:return Date.distantPast...now
        case .priorDay(let n):
            let start=c.date(byAdding:.day,value:-n,to:day) ?? day
            return start...((c.date(byAdding:.day,value:1,to:start) ?? day).addingTimeInterval(-0.001))
        case .days(let n):return (c.date(byAdding:.day,value:1-max(n,1),to:day) ?? day)...now
        case .months(let n):return (c.date(byAdding:.month,value:-max(n,1),to:day) ?? day)...now
        case .week(let n):return block(.weekOfYear,n)
        case .month(let n):return block(.month,n)
        case .year(let n):return block(.year,n)
        case .between(let a,let b):
            return a...max(a,(c.date(byAdding:.day,value:1,to:b) ?? b).addingTimeInterval(-0.001))
        }
    }
    func title(_ en:Bool)->String {
        switch self {
        case .all:return en ? "All time":"全部时间"
        case .priorDay(let n):return n==1 ? (en ? "Yesterday":"昨天"):(en ? "Two days ago":"前天")
        case .days(let n):return n==1 ? (en ? "Today":"今天") : (en ? "Last \(n) days":"近\(n)天")
        case .months(let n):return en ? "Last \(n) months":n==6 ? "近半年":"近\(n)个月"
        case .week(let i):return i==0 ? (en ? "This week":"本周"):(en ? "Last week":"上周")
        case .month(let i):return i==0 ? (en ? "This month":"本月"):(en ? "Last month":"上月")
        case .year(let i):return i==0 ? (en ? "This year":"今年"):(en ? "Last year":"去年")
        case .between(let a,let b):return sameDay(a,b) ? ymd(a):ymd(a)+" – "+ymd(b)
        }
    }
}
enum AtlasMetric:String,Codable {
    case count,share,paid,due,price,measure,wears,perWear,number,minutes
    var money:Bool{[.share,.paid,.due,.price,.perWear].contains(self)}
}
enum AtlasGroup:String,Codable {
    case person,place,month,category,weekday,track,entry
}
struct AtlasPlan:Codable,Equatable {
    var kind:Kind
    var desk:String?
    var window:AtlasWindow = .all
    var metric:AtlasMetric = .count
    var group:AtlasGroup?
    var person=""
    var term=""
    var excluded=""
    var place=""
    var track:UUID?
    var status:Bool?
    var incoming:Bool?
    var average=false
    var ascending=false
    var withVisit=false
    var sameDayOnly=false
    var onDays:String?
    var project:UUID?
    var field:UUID?
    var fieldName=""
    var projectName=""
    var dateField:UUID?
    var asthmaFilter:String?
    var savedWork:Bool?
    var ratedStars:Int?
    var mealContext:String?
    var gapDays:Int?
    var stockMode:String?
    var visits:Bool {desk=="visit"}
    static var meetings:AtlasPlan {AtlasPlan(kind:.people,desk:"visit")}
    func title(_ en:Bool)->String {
        if let stockMode {return stockMode=="losses" ? (en ? "Inventory losses":"库存损失"):(en ? "Inventory value":"库存价值")}
        if gapDays != nil {return en ? "Days since last meetup":"距上次见面"}
        if !projectName.isEmpty{return [projectName,fieldName].filter{!$0.isEmpty}.joined(separator:" ")}
        if desk=="asthma"{
            switch asthmaFilter{
            case "clear":return en ? "No daytime symptoms":"白天无症状"
            case "symptoms":return en ? "Daytime symptoms":"白天有症状"
            case "waking":return en ? "Woke at night":"夜间醒来"
            case "limited":return en ? "Activity limited":"活动受限"
            case "uses":return en ? "Reliever uses":"缓解药次数"
            case "flow":return en ? "Peak flow":"峰流速"
            default:return en ? "Asthma":"哮喘记录"
            }
        }
        if visits {return en ? "Meetups":"见面"}
        if kind == .expense {
            switch metric {
            case .paid:return en ? "Paid":"实付"
            case .due:return en ? "Outstanding":"待收"
            case .count:return en ? "Payments":"消费笔数"
            default:return en ? "My share":"我的支出"
            }
        }
        if kind == .task,let status{return status ? (en ? "Completed tasks":"完成的待办"):(en ? "Open tasks":"未完成的待办")}
        if metric == .perWear{return en ? "Cost per wear":"单次穿着成本"}
        if metric == .wears{return en ? "Wears":"穿着次数"}
        if kind == .gift,let incoming{return incoming ? (en ? "Gifts received":"收到的礼物"):(en ? "Gifts sent":"送出的礼物")}
        return desk.flatMap{Desk.byID[$0]?.title(en)} ?? kind.title(en)
    }
}
struct AtlasBookmark:Identifiable,Codable,Equatable {
    var id=UUID()
    var name:String
    var plan:AtlasPlan
    var scope:AtlasScope
}
struct AtlasTurn:Equatable {
    var question:String
    var plan:AtlasPlan
}
struct AtlasConversation {
    var turns=[AtlasTurn]()
    var clarify=[String]()
    var pending=""
    var notice=""
    var suggestion=""
    var loading=false
    var current:AtlasTurn? {turns.last}
    mutating func clearFeedback(){
        clarify=[];pending="";notice="";suggestion="";loading=false
    }
}

extension Item {
    var atlasPlace:String {file?.place.clean ?? ""}
    var atlasTag:String {
        if let tag=file?.tag.clean,!tag.isEmpty{return tag}
        return category?.clean ?? ""
    }
    var atlasLinks:[UUID] {(tied ?? [])+[link,reference].compactMap{$0}}
    var atlasText:String {[text,english ?? "",atlasTag,atlasPlace,file?.note ?? ""].joined(separator:" ").folded}
    func mentions(_ word:String)->Bool {
        guard !word.isEmpty else{return true}
        let key=word.folded
        let t=atlasText
        if ["体重","weight"].contains(key) && numericMetric(0){return true}
        if ["血糖","glucose"].contains(key) && numericMetric(1){return true}
        if t.contains(key){return true}
        if let pair=AtlasIndex.categories.first(where:{$0.first==key}){return t.hasAny(pair)}
        return false
    }
}
enum AtlasEvidence { case explicit, inferred, sameDay, possible }
struct AtlasMatch {
    let visit:Item
    let evidence:AtlasEvidence
}
struct AtlasRow:Identifiable {
    var id:UUID {item.id}
    let item:Item
    var match:AtlasMatch?
    var value:Double
    var date:Date
    var person:String {match?.visit.attendeeLabel ?? item.attendeeLabel}
    var place:String {
        if let m=match,!m.visit.atlasPlace.isEmpty{return m.visit.atlasPlace}
        return item.atlasPlace
    }
}
struct AtlasBucket:Identifiable {
    let id:String
    let label:String
    let rows:[AtlasRow]
    let value:Double
}
struct AtlasAnswer {
    let plan:AtlasPlan
    var rows=[AtlasRow]()
    var possible=[AtlasRow]()
    var groups=[AtlasBucket]()
    var unit=""
    var unknownUnits=false
    var people:[String]{groups.filter{!$0.id.isEmpty}.map(\.label)}
    var leaders:[String] {
        guard plan.group == .person,let top=groups.first(where:{!$0.id.isEmpty}) else{return []}
        return groups.filter{!$0.id.isEmpty && $0.value==top.value}.map(\.label)
    }
    func aggregate(_ entries:[AtlasRow])->Double {
        let sum=entries.reduce(0.0){$0+$1.value}
        return plan.average && !entries.isEmpty ? sum/Double(entries.count):sum
    }
    func formatted(_ value:Double)->String {
        if unknownUnits{return "—"}
        if plan.metric.money {return String(format:"¥%.2f",value/100)}
        return (value.rounded()==value ? String(format:"%.0f",value):String(format:"%.2f",value))+unit
    }
}

// No guesses are written back. A manual link or refusal takes precedence on the next query.
struct AtlasIndex {
    static let categories=[
        ["餐饮","吃饭","饭钱","午餐","餐厅","晚餐","早餐","午饭","晚饭","早饭","下午茶","咖啡","火锅","外卖","dining","coffee","restaurant","dinner","lunch","breakfast","food"],
        ["旅行","旅游","出游","机票","酒店","travel","trip","hotel","flight"],
        ["交通","打车","地铁","公交","出租车","transport","taxi","metro"],
        ["礼物","送礼","礼品","gift","present"],
        ["娱乐","电影","演出","音乐会","cinema","movie","concert","entertainment"],
        ["购物","买衣服","服装","shopping","clothes"]
    ]
    let entries:[Item]
    let now:Date
    let calendar:Calendar
    var visits=[UUID:Item]()
    var days=[Date:[Item]]()
    var linked=[UUID:[UUID]]()
    init(_ source:[Item],now:Date,calendar:Calendar = .current) {
        self.now=now;self.calendar=calendar
        entries=source.filter{!$0.hidden && $0.special==nil && $0.replyTo==nil && $0.kind != .chat}
        for m in entries where m.visitState == .met && !m.person.clean.isEmpty && m.date<=now {
            visits[m.id]=m
            days[calendar.startOfDay(for:m.date),default:[]].append(m)
            for id in m.atlasLinks{linked[id,default:[]].append(m.id)}
        }
    }
    func matches(_ m:Item,sameDayContext:Bool=false)->[AtlasMatch] {
        let direct=Set(m.atlasLinks+(linked[m.id] ?? [])).compactMap{visits[$0]}
        if !direct.isEmpty{return direct.map{AtlasMatch(visit:$0,evidence:.explicit)}}
        let names=m.person.clean.folded
        let candidates=days[calendar.startOfDay(for:m.date)] ?? []
        let place=m.atlasPlace.folded
        var options=[AtlasMatch]()
        for v in candidates where m.ignoredMeetups?.contains(v.id) != true {
            let people=v.attendees.map{$0.folded}
            let commonPlace = !place.isEmpty && v.atlasPlace.folded==place
            if !names.isEmpty && !people.contains(names) {continue}
            if sameDayContext {
                options.append(AtlasMatch(visit:v,evidence:.sameDay));continue
            }
            if !place.isEmpty && !v.atlasPlace.isEmpty && !commonPlace {continue}
            guard m.kind == .expense || m.kind == .places || m.kind == .mood || m.kind == .outfit else{continue}
            let named=people.contains(names)
            let mentioned=people.contains{$0.count>=2 && m.atlasText.contains($0)}
            let venue=commonPlace || (v.atlasPlace.count>=2 && m.atlasText.contains(v.atlasPlace.folded))
            let shared=m.paid != nil && m.paid != m.cents
            let unrelated=m.mentions("礼物") || m.atlasText.hasAny(["转账","退款","转款","还款","还钱","transfer","refund","repayment"])
            if unrelated {continue}
            let meal=m.mentions("餐饮") && v.mentions("餐饮")
            let sharedActivity=meal || (m.mentions("娱乐") && v.mentions("娱乐")) || (m.mentions("旅行") && v.mentions("旅行"))
            guard named || venue || mentioned || (sharedActivity && m.kind == .expense) else{continue}
            let strong = (named && (shared || sharedActivity || venue)) || (venue && (mentioned || sharedActivity))
            options.append(AtlasMatch(visit:v,evidence:strong ? .inferred:.possible))
        }
        if sameDayContext{return options}
        let good=options.filter{$0.evidence == .inferred}
        if good.count==1 {return good}
        return options.map{AtlasMatch(visit:$0.visit,evidence:.possible)}
    }

    func run(_ q:AtlasPlan,scope:AtlasScope,en:Bool,tracks:[UUID:String]=[:])->AtlasAnswer {
        var answer=AtlasAnswer(plan:q)
        var units=Set<String>()
        let interval=q.window.range(now,calendar:calendar)
        if let mode=q.stockMode {
            for m in entries where m.supply != nil && m.date<=now && scope.matches(m) {
                let cost:Int,stamp:Date
                if mode=="losses" {
                    let losses=(m.stockEvents ?? []).filter{$0.lost && interval.contains($0.date)}
                    guard let last=losses.last else{continue}
                    if losses.contains(where:{$0.cost==nil}) {answer.unknownUnits=true}
                    cost=losses.compactMap(\.cost).reduce(0,+);stamp=last.date
                }else{
                    guard m.supplyLeft>0 else{continue}
                    if m.remainingValue==nil {answer.unknownUnits=true}
                    cost=m.remainingValue ?? 0;stamp=m.date
                }
                answer.rows.append(AtlasRow(item:m,value:Double(cost),date:stamp))
            }
            answer.rows.sort{$0.date>$1.date}
            return answer
        }
        let contextDays:Set<Date>?=q.onDays.map{desk in
            Set(entries.filter{(desk=="focus" ? $0.kind == .focus:$0.file?.desk==desk) && $0.date<=now}.map{calendar.startOfDay(for:$0.date)})
        }
        var grouped=[String:[AtlasRow]]()
        var labels=[String:String]()
        func allows(_ visit:Item?,_ m:Item)->Bool {
            if let t=q.track,t != m.track && t != visit?.track{return false}
            if let t=scope.track,t != m.track && t != visit?.track{return false}
            for p in [scope.person,q.person] where !p.isEmpty {
                if let visit {if !visit.hasPerson(p.clean){return false}}
                else if !AtlasScope(person:p).matches(m){return false}
            }
            if !scope.word.clean.isEmpty && !m.searchKey.localizedCaseInsensitiveContains(scope.word.clean) &&
                visit?.searchKey.localizedCaseInsensitiveContains(scope.word.clean) != true {return false}
            if !q.place.isEmpty && m.atlasPlace.folded != q.place.folded && visit?.atlasPlace.folded != q.place.folded{return false}
            if !q.term.isEmpty && !m.mentions(q.term) && visit?.mentions(q.term) != true{return false}
            if !q.excluded.isEmpty && (m.mentions(q.excluded) || visit?.mentions(q.excluded)==true){return false}
            return true
        }
        for m in entries {
            guard m.workspace==q.project,m.kind==q.kind else{continue}
            if let desk=q.desk,m.file?.desk != desk{continue}
            if q.desk=="asthma"{
                guard let a=m.breathing else{continue}
                if q.asthmaFilter=="symptoms" && a.symptoms.isEmpty{continue}
                if q.asthmaFilter=="clear" && !a.clear{continue}
                if q.asthmaFilter=="waking" && a.night != true{continue}
                if q.asthmaFilter=="limited" && a.limited != true{continue}
            }
            if let stars=q.ratedStars,m.workInfo.stars != stars{continue}
            if let favorite=q.savedWork,m.workInfo.favorite != favorite{continue}
            if let context=q.mealContext,m.readingPhase != context{continue}
            if q.visits && visits[m.id]==nil {continue}
            if q.kind == .people && q.desk==nil && m.file?.desk != "profile"{continue}
            if let done=q.status,m.done != done {continue}
            if let incoming=q.incoming,m.incomingGift != incoming{continue}
            if q.metric == .due && (!m.balance || m.settled==true){continue}
            var date=m.date
            if q.kind == .task {date=q.status==true ? m.finished ?? m.date : m.day ?? m.date}
            if let field=q.dateField {guard let stamp=parseYMD(m.answers?[field]) else{continue};date=stamp}
            var match:AtlasMatch?
            var choices=[AtlasMatch]()
            if q.withVisit {
                choices=matches(m,sameDayContext:q.sameDayOnly).filter{interval.contains($0.visit.date) && allows($0.visit,m)}
                guard let first=choices.sorted(by:{$0.visit.date<$1.visit.date}).first else {continue}
                match=first
                date=first.visit.date
            } else if !allows(nil,m) {continue}
            if ![AtlasMetric.wears,.perWear].contains(q.metric) {
                if !interval.contains(date) || date>now {continue}
            }
            if let contextDays,!contextDays.contains(calendar.startOfDay(for:date)){continue}
            var value=1.0
            switch q.metric {
            case .count:break
            case .minutes:
                guard let key=m.time.match(#"^(\d+)\s*(min|分钟)"#),let minutes=Double(key[1]) else{continue}
                value=minutes
                answer.unit=en ? " min":" 分钟"
            case .share,.price,.paid:
                guard let amount=q.metric == .paid ? (m.paid ?? m.cents):m.cents else{continue}
                value=Double(amount)
            case .due:value=Double(m.stillDue)
            case .measure,.number:
                let raw:String?
                if q.desk=="asthma",let log=m.breathing{
                    raw=(q.asthmaFilter=="flow" ? log.flow:log.uses).map(String.init)
                    answer.unit=q.asthmaFilter=="flow" ? " L/min":(en ? " uses":" 次")
                }else{raw=q.field.flatMap{m.answers?[$0]} ?? (q.metric == .measure ? m.measure:nil)}
                guard let raw,let n=Double(raw.clean.replacingOccurrences(of:",",with:".")),n.isFinite else{continue}
                value=n
                if q.metric == .measure {
                    let index=m.numericMetric(0) ? 0:m.numericMetric(1) ? 1:nil
                    let key=index.map{m.numericUnit($0).lowercased()+"|"+String($0)} ?? ((m.unit ?? "").clean.folded+"|"+m.text.clean.folded)
                    units.insert(key+"|"+(m.category ?? ""))
                }
            case .wears,.perWear:
                let uses=(m.file?.wears ?? []).filter{interval.contains($0) && $0<=now}
                if q.metric == .perWear {
                    guard let price=m.cents,!uses.isEmpty else{continue}
                    value=Double(price)/Double(uses.count)
                } else {value=Double(uses.count)}
            }
            let row=AtlasRow(item:m,match:match,value:value,date:date)
            if match?.evidence == .possible {
                for option in choices {var other=row;other.match=option;answer.possible.append(other)}
                continue
            }
            answer.rows.append(row)
            guard let group=q.group else{continue}
            let name:String
            var key:String?
            switch group {
            case .person:
                let guests=(match?.visit ?? m).attendees
                if guests.count>1 {
                    for guest in guests {
                        labels[guest.folded]=guest
                        grouped[guest.folded,default:[]].append(row)
                    }
                    continue
                }
                name=row.person.clean
            case .place:name=row.place
            case .month:name=String(ymd(date).prefix(7))
            case .weekday:
                let index=calendar.component(.weekday,from:date)-1
                name=(en ? ["Sun","Mon","Tue","Wed","Thu","Fri","Sat"]:["周日","周一","周二","周三","周四","周五","周六"])[index]
            case .category:
                name=m.atlasTag
            case .track:name=(m.track ?? match?.visit.track).flatMap{tracks[$0]} ?? ""
            case .entry:name=m.display(en);key=m.id.uuidString
            }
            let id=key ?? name.folded
            labels[id]=name.isEmpty ? (en ? "Unspecified":"未标注"):name
            grouped[id,default:[]].append(row)
        }
        answer.rows.sort{$0.date>$1.date}
        if q.metric == .measure {
            answer.unknownUnits=units.count>1
            answer.unit=answer.rows.first?.item.unit ?? ""
        }
        for (id,rows) in grouped {
            let sorted=rows.sorted{$0.date>$1.date}
            var value=answer.aggregate(rows)
            if let threshold=q.gapDays,let latest=sorted.first {
                guard !MeetupWords.unspecified(id) else{continue}
                let days=calendar.dateComponents([.day],from:calendar.startOfDay(for:latest.date),to:calendar.startOfDay(for:now)).day ?? 0
                guard days>=threshold else{continue}
                value=Double(days)
            }
            let bucket=AtlasBucket(id:id,label:labels[id] ?? id,rows:sorted,value:value)
            answer.groups.append(bucket)
        }
        if q.gapDays != nil {
            let ids=Set(answer.groups.flatMap{$0.rows.map(\.id)})
            answer.rows.removeAll{!ids.contains($0.id)}
        }
        answer.groups.sort{a,b in
            if a.id.isEmpty != b.id.isEmpty {return b.id.isEmpty}
            if q.group == .month {return a.id>b.id}
            if a.value==b.value{return a.label.localizedStandardCompare(b.label) == .orderedAscending}
            return q.ascending ? a.value<b.value:a.value>b.value
        }
        return answer
    }
}
