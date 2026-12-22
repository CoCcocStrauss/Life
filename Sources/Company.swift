import Foundation

extension Store {
    func companyQuestion(_ q:String)->Bool {
        guard !q.hasAny(["上次","以前","去年","见面最多","见过","花了","谁认识","跟谁去过","和谁去过","是谁","who did","who was","who knows","last time","和谁吃过","跟谁吃过","跟谁见","和谁见","礼物","借","结婚","分手"]) else{return false}
        return q.match(#"(?:^|[，,！! ]|但是|可是|那|应该|想|可以|要|能|该|打算|明天|今天|今晚|推荐|适合|到底|还是|我)(?:找谁|和谁|跟谁|叫谁|约谁|邀请谁)(?:去|好|呢|呀|啊|比较好|合适|一起|吃|喝|逛|看|玩|出去|$)|\bwho (?:should|could|can|would) (?:i|we) (?:ask|invite|bring|take|go|eat|meet)|\bwho with\b"#) != nil
    }
    func suggestCompany(_ d:inout Dialogue,confirmed:Bool=false,receipt:UUID?=nil,excluding:String?=nil) {
        if let id=d.lastMessage {update(id){$0.restricted=true}}
        // Only completed, visible encounters count. A draft, a bill or an
        // address-book entry alone is never evidence of meeting someone.
        var latest=[String:Date]()
        let avoid=Set((book.avoid ?? []).map(\.folded))
        var hidden=Set<String>()
        for row in book.entries where row.file?.desk=="profile" && (row.hidden || row.privateNote==true || row.restricted==true) {
            hidden.insert(row.person.folded)
        }
        for row in book.entries where row.visitState == .met && !row.hidden && row.privateNote != true && row.restricted != true && row.date<=now {
            for name in row.attendees where name != excluding && !hidden.contains(name.folded) && !avoid.contains(name.folded) {
                latest[name]=max(latest[name] ?? .distantPast,row.date)
            }
        }
        let candidate=latest.sorted{$0.value==$1.value ? $0.key<$1.key:$0.value<$1.value}.first
        d.person=candidate?.key;d.topic="company"
        let pending=d.pending != nil
        var zh="",english=""
        if confirmed,let date=d.day {
            zh=dayLabel(date,false)+"的安排记好了。"
            english="Scheduled for "+dayLabel(date,true).lowercased()+". "
        }
        if let (name,date)=candidate {
            let days=Calendar.current.dateComponents([.day],from:dayStart(date),to:dayStart(now)).day ?? 0
            let when=days==0 ? "今天":days==1 ? "昨天":"\(days) 天前"
            let whenEN=days==0 ? "today":days==1 ? "yesterday":"\(days) days ago"
            zh+="要不要约 \(name)？你们上次记录见面是\(when)。"
            english+="How about \(name)? Your last recorded meetup was \(whenEN)."
        } else {
            zh+=excluding==nil ? "我还没找到见面记录。你有想约的人吗？":"暂时没找到其他有见面记录的朋友。"
            english+=excluding==nil ? "No meetups on record yet. Anyone in mind?":"I couldn’t find another friend with a recorded meetup."
        }
        if pending {zh+=" 这条计划还没保存。";english+=" The plan is still a draft."}
        let buttons=pending ? ["yes","no"]:(d.undo == nil ? []:["undo","plan"])
        respond(zh,english,d,buttons:buttons,reference:receipt,filed:receipt.map{[$0]} ?? [])
    }
    func companyFollowup(_ q:String,_ d:inout Dialogue)->Bool {
        guard d.topic=="company" else{return false}
        if ["换一个","还有谁","别人呢","换个人","还有别人吗","someone else","anyone else"].contains(q) {
            suggestCompany(&d,excluding:d.person);return true
        }
        guard let person=d.person,["那就"+person.folded,"那就"+person.folded+"吧","就"+person.folded,"就"+person.folded+"吧","约"+person.folded,"那就约"+person.folded+"吧","let's ask "+person.folded].contains(q) else{return false}
        if let id=d.lastMessage {update(id){$0.restricted=true}}
        if var plan=d.pending {
            plan.companion=person
            propose(plan,d)
        } else if var task=item(d.source),task.kind == .task,task.person.isEmpty,!task.done,d.undo?.saved==task {
            let before=task
            task.person=person
            update(task.id){$0=task}
            d.undo=Correction(original:before,saved:task)
            d.topic="record"
            respond("把 \(person) 记在这条计划里了，还没发邀请。","Added \(person) to the plan. No invitation sent.",d,buttons:["undo","plan"],reference:task.id,filed:[task.id])
        } else {
            respond("可以直接问问 \(person) 有没有空。","You could ask \(person) if they’re free.",d)
        }
        return true
    }
}
