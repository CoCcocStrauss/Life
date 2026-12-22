import SwiftUI
#if os(iOS)
import UserNotifications
#endif

func sameDay(_ lhs:Date, _ rhs:Date) -> Bool { Calendar.current.isDate(lhs,inSameDayAs:rhs) }
func shiftDay(_ date:Date,_ n:Int)->Date {Calendar.current.date(byAdding:.day,value:n,to:date) ?? date}
func dayStart(_ date:Date)->Date {Calendar.current.startOfDay(for:date)}
func clockLabel(_ minutes:Int)->String { String(format:"%02d:%02d",minutes/60,minutes%60) }
func shortDate(_ date:Date, _ en:Bool)->String {
    date.formatted(.dateTime.month().day().locale(Locale(identifier:en ? "en_US":"zh_CN")))
}
enum Pace:String, Codable, CaseIterable, Identifiable {
    case drive, keep, explore, rest, closed
    var id:String {rawValue}
    var inactive:Bool {self == .rest || self == .closed}
    var rank:Int {Self.allCases.firstIndex(of:self) ?? 2}
    func label(_ en:Bool)->String {
        (en ? ["Advance","Maintain","Explore","Pause","Graduate"] : ["推进","维持","探索","暂停","毕业"])[rank]
    }
}
struct Track:Codable,Identifiable,Equatable {
    var id=UUID()
    var name=""
    var alt:String?
    var icon="flag"
    var pace=Pace.drive
    var since=Date()
    func title(_ en:Bool)->String {en ? alt ?? name : name}
}
struct Voice:Codable,Equatable {
    var alias=""
    var followed=false
    var muted=false
    var favorite:Kind?
    var route:Kind?
}
struct Mix:Codable {
    var recency=1.0
    var history=1.0
    var goals=1.0
}
struct Boundary:Codable,Identifiable,Equatable {
    var id=UUID()
    var name:String
    var alt:String?
    var icon:String
    var minute:Int
    var enabled=false
    var later:Date?
    var weekdays:Set<Int>?
    var track:UUID?
    var notify:Bool?
    var resumeAt:Date?
    static let work:Set<Int>=[2,3,4,5,6]
    static let rest:Set<Int>=[1,7]
    static let daily=Set(1...7)
    static let order=[2,3,4,5,6,7,1]
    static func labels(_ en:Bool)->[String] { en ? ["Sun","Mon","Tue","Wed","Thu","Fri","Sat"]:["日","一","二","三","四","五","六"] }
    var days:Set<Int>{weekdays ?? Self.daily}
    func cadence(_ en:Bool)->String {
        if days==Self.daily {return en ? "Daily":"每天"}
        if days==Self.work {return en ? "Workdays":"工作日"}
        if days==Self.rest {return en ? "Days off":"休息日"}
        return Self.order.filter{days.contains($0)}.map{Self.labels(en)[$0-1]}.joined(separator:" ")
    }
    func occurs(_ day:Date,overrides:[String:Bool]?)->Bool {
        let dayNumber=Calendar.current.component(.weekday,from:day)
        if let work=overrides?[ymd(day)] {
            if days==Self.work {return work}
            if days==Self.rest {return !work}
        }
        return days.contains(dayNumber)
    }
    func title(_ en:Bool)->String {en ? alt ?? name : name}
    func due(_ day:Date)->Date {
        let at = Calendar.current.date(bySettingHour:minute/60,minute:minute%60,second:0,of:day) ?? day
        if let later, sameDay(later,day) {return max(later,at)}
        return at
    }
    static var defaults:[Boundary] {[
        Boundary(name:"起床",alt:"Wake up",icon:"sunrise",minute:480),
        Boundary(name:"出门",alt:"Head out",icon:"door.left.hand.open",minute:530),
        Boundary(name:"开始工作",alt:"Start work",icon:"play",minute:570),
        Boundary(name:"停止工作",alt:"Stop work",icon:"moon",minute:1110)
    ]}
}

extension Item {
    var day:Date? {unscheduled == true ? nil : (planned ?? date)}
    var finished:Date? {done ? (completed ?? date) : nil}
    var actor:String {
        if let publisher {return publisher}
        if special=="digest" {return "master"}
        if let track {return track.uuidString}
        if kind == .chat {return mine ? "me":"master"}
        if kind == .memory && mine {return "me"}
        return kind.rawValue
    }
    func stageName(_ en:Bool)->String {
        (en ? ["Draft","Applied","Interview","Offer","Closed"]:["准备","已投递","面试","Offer","结束"])[min(4,max(0,stage ?? 0))]
    }
    func birthday(_ today:Date)->Date {
        let c=Calendar.current
        let md=c.dateComponents([.month,.day],from:planned ?? date)
        return c.nextDate(after:dayStart(today).addingTimeInterval(-1),matching:md,matchingPolicy:.nextTime) ?? today
    }
}

extension Book {
    mutating func prepare(){
        // 0.5 embedded the selected task title in the second paragraph.
        for i in entries.indices where entries[i].special == "digest" && entries[i].text.contains("\n\n接下来轮到「") {
            entries[i].text = entries[i].text.components(separatedBy: "\n\n")[0]
            entries[i].english = entries[i].english?.components(separatedBy: "\n\n").first
        }
        guard tracks == nil else {return}
        let career=Track(name:"实习申请",alt:"Internships",icon:"briefcase",since:shiftDay(Date(),-35))
        let study=Track(name:"论文",alt:"Thesis",icon:"graduationcap",pace:.keep,since:shiftDay(Date(),-55))
        let people=Track(name:"朋友",alt:"Friends",icon:"person.2",pace:.keep,since:shiftDay(Date(),-70))
        let photo=Track(name:"胶片",alt:"Film",icon:"camera",pace:.explore,since:shiftDay(Date(),-42))
        tracks=[career,study,people,photo]
        rules=Boundary.defaults
        voices=[career.id.uuidString:Voice(followed:true),photo.id.uuidString:Voice(followed:true),"master":Voice(followed:true)]
        let demo=entries.contains{$0.english=="Edit résumé" && $0.kind == .task}
        if !demo {return}
        for i in entries.indices {
            switch entries[i].english {
            case "Edit résumé": entries[i].track=career.id; entries[i].category="写作";entries[i].effort=25
            case "Pick a gift for Lin": entries[i].track=people.id;entries[i].category="跑腿";entries[i].effort=10
            case "Reply to advisor": entries[i].track=study.id;entries[i].category="联络";entries[i].effort=5
            case "Sort last month’s film scans": entries[i].track=photo.id
            default:break
            }
        }
        let now=Date()
        entries.append(contentsOf:[
            Item(kind:.memory,text:"第一次一个人带相机出门，总觉得得拍到点什么才算值回这卷胶片。结果走了两个小时，最喜欢的一张是在等红灯的时候随手按的。\n\n一个小孩站在斑马线那边，特别认真地把地上的落叶一片一片塞进妈妈的购物袋。绿灯亮了，她们拎着一整袋秋天走了。\n\n我想把这张洗出来，夹在今年的日历里。下次出门，给最后两张留点运气吧。",english:"The first time I went out with a film camera on my own, I felt I owed the roll a good photograph. Two hours later my favorite frame was the one I took waiting for the lights.\n\nAcross the road a little girl was putting fallen leaves into her mum’s shopping bag, one by one, very seriously. The light changed and off they went with a whole bag of autumn.\n\nI want to print that one and slip it into this year’s calendar. Next time I’ll leave the last two frames to chance.",date:now.addingTimeInterval(-3600),track:photo.id),
            Item(kind:.memory,text:"昨天翻出第一版简历，发现上面写得最顺的一段，居然是帮社团临时救场那次。\n\n当时场地被取消，十几个人在群里问怎么办。我挨个给附近的咖啡店打电话，最后借到一间二楼的空教室。可到了写简历的时候，这件事只剩下六个字，「负责活动协调」。\n\n今天改简历有个新规矩。先把当时发生了什么讲给一个朋友听，再把里面最具体的那句话留下来。",english:"I found my first résumé yesterday. The only part I could talk about without checking my notes was the night our student society lost its venue.\n\nA dozen people were asking what to do. I called the cafés nearby until one of them offered us an empty classroom upstairs. On my résumé this entire evening had become “coordinated events.”\n\nOne new rule for today. Tell a friend what actually happened first, then keep the most specific sentence.",date:now.addingTimeInterval(-7600),track:career.id),
            Item(kind:.memory,text:"Lin 突然发来一张照片。前年送她的那束花，居然还有一朵被压在书里。花瓣已经退成了很浅的米色，她说翻到那一页，还能想起来我们那天吃了什么。\n\n我一直在送礼簿里记价格和名字，刚刚又想加一栏，叫「后来呢」。这才是下次挑礼物的时候，最想翻出来看的东西。",english:"Lin just sent a photo. She pressed one flower from that bunch I gave her two years ago between the pages of a book. It’s gone almost cream. She says she can still remember what we ate that day.\n\nI keep names and prices in my gift book. Now I want one more column called “And then?” That’s what I’d actually like to read next time I’m choosing something for her.",date:shiftDay(now,-3),track:people.id),
            Item(kind:.memory,text:"今天试着把论文打印出来。屏幕上来回拖了三天都没搞懂的两段，在餐桌上摊开一看，原来只是顺序反了。\n\n剪刀、胶带，还有两只压住纸角的杯子。等我把那段文字真正挪到前面，后面的两页突然全都读得通了。\n\n给下次卡住的自己留个办法，先离开电脑，去找张足够大的桌子。",english:"I printed my draft today. Two paragraphs I’d shuffled around on screen for three days were simply in the wrong order. I could see it as soon as I spread the pages out on the kitchen table.\n\nScissors, tape and two cups to hold the corners down. The moment I physically moved that piece of paper the next two pages made sense.\n\nA note for the next time I get stuck. Leave the computer and find a bigger table.",date:shiftDay(now,-18),track:study.id)
        ])
    }
}

struct TaskGroup:Identifiable {
    let id:String
    let title:String
    let icon:String
    let track:UUID?
    var items:[Item]
}
extension Store {
    var tracks:[Track] {(book.tracks ?? []).sorted{$0.pace.rank < $1.pace.rank}}
    func track(_ id:UUID?)->Track? { book.tracks?.first{$0.id == id} }
    func active(_ id:UUID?)->Bool {track(id)?.pace.inactive != true}
    var live:[Track] {tracks.filter{!$0.pace.inactive}}
    func category(_ value:String?)->String {
        guard let value,!value.isEmpty else {return tr("未分类","Unsorted")}
        return en ? (["写作":"Writing","跑腿":"Errands","联络":"Messages"][value] ?? value) : value
    }
    func planned(_ day:Date)->[Item] {
        tasks.filter{t in
            (t.done || active(t.track)) && t.day.map{sameDay(day,$0)} == true
        }.sorted { a,b in
            if a.done != b.done {return !a.done}
            let p=track(a.track)?.pace.rank ?? 1, q=track(b.track)?.pace.rank ?? 1
            if p != q {return p < q}
            return (a.time.isEmpty ? "99":a.time) < (b.time.isEmpty ? "99":b.time)
        }
    }
    var today:[Item] { planned(now) }
    func groups(_ items:[Item], categories:Bool=false)->[TaskGroup] {
        if categories {
            let map=Dictionary(grouping:items,by:{$0.category ?? ""})
            return map.keys.sorted().map{TaskGroup(id:$0,title:category($0),icon:"number",track:nil,items:map[$0] ?? [])}
        }
        let list:[Track?]=tracks.map{Optional($0)} + [nil]
        return list.compactMap{ t in
            let rows=items.filter{$0.track==t?.id}
            return rows.isEmpty ? nil:TaskGroup(id:t?.id.uuidString ?? "inbox",title:t?.title(en) ?? tr("收件箱","Inbox"),icon:t?.icon ?? "tray",track:t?.id,items:rows)
        }
    }
    func saveTrack(_ draft:Track, voice:Voice){
        var all=book.tracks ?? []
        var b=book, t=draft
        if let idx=all.firstIndex(where:{$0.id==t.id}) {
            let old=all[idx]
            if t.pace.inactive && !old.pace.inactive {
                if let id=book.session?.task, item(id)?.track==t.id {cancel(); b=book}
                if item(book.checkedTask)?.track==t.id {b.checkIn=false;b.checkedTask=nil}
                if composeTrack==t.id {composeTrack=nil}
                for i in b.entries.indices where b.entries[i].track==t.id && b.entries[i].kind == .task && !b.entries[i].done {
                    b.entries[i].unscheduled=true
                    b.entries[i].time=""
                }
            }
            if t.pace == .closed && old.pace != .closed {
                let history=b.entries.filter{$0.track==t.id}
                let count=history.filter{$0.kind == .task && ($0.finished ?? .distantPast) >= t.since}.count
                let mins=history.filter{$0.kind == .focus && $0.date >= t.since}.reduce(0){$0+(Int($1.time.prefix(while:{$0.isNumber})) ?? 0)}
                let apps=history.filter{$0.kind == .application && $0.date >= t.since && ($0.stage ?? 0)>0}
                let interviews=apps.filter{($0.stage ?? 0)==2 || ($0.stage ?? 0)==3}.count
                let offers=apps.filter{$0.stage==3}.count
                let recap=apps.isEmpty ? "" : "\n\n投递 \(apps.count) 份，进入面试或录用阶段 \(interviews) 份，收到 \(offers) 份 Offer。"
                let recapEN=apps.isEmpty ? "" : "\n\n\(apps.count) \(apps.count == 1 ? "application" : "applications"), \(interviews) at interview or offer stage, \(offers) \(offers == 1 ? "offer" : "offers")."
                let days=max(1,(Calendar.current.dateComponents([.day],from:dayStart(t.since),to:dayStart(now)).day ?? 0)+1)
                b.entries.append(Item(kind:.memory,text:"本账号已完成阶段性任务。\n\n陪你度过了 \(days) 天，完成了 \(count) 件事，留下了 \(mins) 分钟的专注记录。\(recap)\n\n从今天起，没划掉的那几行先放回抽屉。等下一次你想起我，我们就从那天开始。\n\n辛苦啦！",english:"This chapter is complete.\n\nWe spent \(days) days together, finished \(count) tasks and logged \(mins) minutes of focus.\(recapEN)\n\nI’ve tucked the unfinished things away. If we meet again, we’ll start from that day.\n\nTake care!",date:now,track:t.id,special:"farewell"))
            }
            if old.pace.inactive && !t.pace.inactive {
                if old.pace == .closed {t.since=now}
                for i in (b.rules ?? []).indices where b.rules?[i].track==t.id {
                    b.rules?[i].resumeAt=now
                    b.rules?[i].later=nil
                }
            }
            all[idx]=t
        } else {all.append(t)}
        b.tracks=all
        var voices=b.voices ?? [:];voices[t.id.uuidString]=voice;b.voices=voices
        book=b
        if rules.contains(where:{$0.track==t.id}) {renewRules()}
    }
    func shelve(){
        let rows=open
        guard !rows.isEmpty else {return}
        if rows.contains(where:{$0.id==book.session?.task}) {cancel()}
        if rows.contains(where:{$0.id==book.checkedTask}) {book.checkIn=false;book.checkedTask=nil}
        var b=book
        b.shelved=rows
        for i in b.entries.indices where rows.contains(where:{$0.id==b.entries[i].id}) {b.entries[i].unscheduled=true}
        book=b
    }
    func undoShelve(){
        var b=book
        for old in b.shelved ?? [] {
            if let i=b.entries.firstIndex(where:{$0.id==old.id && $0.unscheduled == true && !$0.done}),active(b.entries[i].track) {
                b.entries[i].unscheduled=false;b.entries[i].planned=old.day
            }
        }
        b.shelved=nil;book=b
    }
    var rules:[Boundary] {(book.rules ?? []).sorted{$0.minute<$1.minute}}
    func response(_ rule:Boundary, on day:Date)->Item? {
        book.entries.last{$0.kind == .boundary && $0.link==rule.id && sameDay($0.date,day)}
    }
    func scheduledRules(on day:Date)->[Boundary] {
        let exceptions=book.studio?.workdays
        return rules.filter { r in
            guard r.enabled,active(r.track),r.occurs(day,overrides:exceptions) else{return false}
            if let since=r.resumeAt,r.due(day)<since,response(r,on:day)==nil{return false}
            return true
        }
            .sorted { $0.due(day)<$1.due(day) }
    }
    var dueRule:Boundary? {scheduledRules(on:now).first{$0.due(now)<=now && response($0,on:now)==nil}}
    func saveRule(_ rule:Boundary) {
        guard !rule.name.clean.isEmpty, (0..<1440).contains(rule.minute), !rule.days.isEmpty else{return}
        var all=book.rules ?? []
        if let index=all.firstIndex(where:{$0.id==rule.id}) {all[index]=rule}
        else {all.append(rule)}
        book.rules=all
        renewRules()
    }
    func removeRule(_ id:UUID){
        book.rules?.removeAll{$0.id==id}
        renewRules()
    }
    func setWorkday(_ day:Date,_ isWork:Bool?){
        var list=studio.workdays ?? [:]
        list[ymd(day)]=isWork
        studio.workdays=list
        renewRules()
    }
    func answer(_ rule:Boundary,_ action:Int,at instant:Date?=nil) {
        guard var r=scheduledRules(on:now).first(where:{$0.id==rule.id}) else{return}
        if action==2 {
            let later=(instant ?? now).addingTimeInterval(600)
            guard sameDay(later,now), response(r,on:now)==nil else{return}
            r.later=later
        } else {
            r.later=nil
            if let old=response(r,on:now) {book.entries.removeAll{$0.id==old.id}}
            else {
                let parts=Calendar.current.dateComponents([.hour,.minute],from:now)
                add(Item(kind:.boundary,text:r.name,english:r.alt,date:now,time:clockLabel((parts.hour ?? 0)*60+(parts.minute ?? 0)),done:action==0,link:r.id,track:r.track))
            }
        }
        saveRule(r)
    }
    func reminderQueue(from date:Date)->[(Boundary,Date)] {
        var queue=[(Boundary,Date)]()
        for i in 0..<14 {
            let day=shiftDay(date,i)
            for r in scheduledRules(on:day) where r.notify != false && response(r,on:day)==nil {
                let time=r.due(day)
                if time>date {queue.append((r,time))}
                if queue.count==60 {return queue}
            }
        }
        return queue
    }
    #if os(iOS)
    var alertPrefix:String {personal ? "life-personal-rule-":"life-demo-rule-"}
    func clearRuleAlerts(){
        let old=rules.flatMap { rule in (0..<14).map{"boundary-"+rule.id.uuidString+"-"+String($0)} }
        let ids=(0..<60).map{alertPrefix+String($0)}
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers:old+ids)
    }
    #endif
    func renewRules(){
        #if os(iOS)
        guard inUse,!storageFailed,url != nil else{return}
        let prior=reminderTask
        prior?.cancel()
        reminderTask=Task { [weak self] in
            await prior?.value
            guard let self,self.inUse,!Task.isCancelled else{return}
            self.clearRuleAlerts()
            let queue=self.reminderQueue(from:Date())
            guard !queue.isEmpty else{return}
            let center=UNUserNotificationCenter.current()
            do {
                let permission=await center.notificationSettings()
                if permission.authorizationStatus == .notDetermined {
                    guard try await center.requestAuthorization(options:[.alert,.sound]) else {
                        self.error=self.tr("仅应用内提醒","In-app reminders only");return
                    }
                } else if permission.authorizationStatus == .denied {return}
                for (index,pair) in queue.enumerated() {
                    guard !Task.isCancelled,self.inUse else{return}
                    let body=UNMutableNotificationContent()
                    body.title="Master";body.body=pair.0.title(self.en);body.sound = .default
                    let parts=Calendar.current.dateComponents([.year,.month,.day,.hour,.minute,.second],from:pair.1)
                    let key=self.alertPrefix+String(index)
                    let trigger=UNCalendarNotificationTrigger(dateMatching:parts,repeats:false)
                    try await center.add(UNNotificationRequest(identifier:key,content:body,trigger:trigger))
                    if Task.isCancelled || !self.inUse {center.removePendingNotificationRequests(withIdentifiers:[key]);return}
                }
            }catch{if !Task.isCancelled {self.error=error.localizedDescription}}
        }
        #endif
    }
    func showDay(){planDate=now;scope=0;panel = .list(.task)}
}
