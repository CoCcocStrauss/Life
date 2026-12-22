import Foundation

// A receipt is a link on the original line. Labels are resolved from live records,
// so a deleted item or a language switch never leaves a stale destination.
struct ChatReceipt: Codable, Equatable {
    var id=UUID()
    var targets:[UUID]
    var undone=false
    var supplyEvent:UUID?
    var preview:UUID? // live presentation on Master’s side of the transcript
}
struct FilingReview:Codable {
    var origin:UUID
    var rows:[Item]
    var skipped=[UUID]()
    var allowChange:Bool?
    var picked:[Item] {rows.filter{!skipped.contains($0.id)}}
}

extension Store {
    func filingTitle(_ row:Item)->String {
        if let id=row.workspace,let tool=toolByID(id){return tool.name}
        if row.breathing != nil{return tr("哮喘","Asthma")}
        if row.kind == .mood{return tr("心理","Mind")}
        if row.file?.desk.isMedia==true{return tr("豆花","Douhua")}
        if row.kind == .expense {return Kind.finance.serviceTitle(en)}
        if row.kind == .wish {return Kind.wish.serviceTitle(en)}
        if row.visitState == .met {return tr("见面","Meetup")}
        return row.desk?.title(en) ?? row.kind.title(en)
    }
    func filingIcon(_ row:Item)->String {
        if row.workspace != nil {return "square.grid.2x2"}
        if row.kind == .task {return "checklist"}
        return row.desk?.symbol ?? row.kind.icon
    }
    func attachReceipt(in copy:inout Book,origin:UUID,targets:[UUID]){
        guard inUse,!storageFailed,error==nil,!targets.isEmpty,
              let i=copy.entries.lastIndex(where:{$0.id==origin && $0.kind == .chat}),
              targets.allSatisfy({id in copy.entries.contains{$0.id==id && $0.kind != .chat}}) else{return}
        var all=copy.entries[i].receipt?.targets ?? []
        for id in targets where !all.contains(id){all.append(id)}
        var mark=ChatReceipt(targets:all)
        if let pending=copy.dialogue,pending.topic=="stockChange",pending.filingOrigin==origin,
           targets.first==pending.beforeReview?.id,let row=copy.entries.first(where:{$0.id==targets.first}){
            mark.supplyEvent=row.stockEvents?.last?.id
        }
        copy.entries[i].receipt=mark
        if targets.contains(where:{id in copy.entries.first{$0.id==id}?.confidential==true}){
            copy.entries[i].restricted=true
        }
        freshReceipt=mark.id
    }
    func filingItems(_ mark:ChatReceipt)->[Item]{
        guard !storageFailed else{return []}
        return mark.targets.compactMap{item($0)}.filter{!$0.hidden && $0.kind != .chat}
    }
    func fileFromForm(_ entry:Item)->Bool {
        guard quickSource != nil || chatFormOrigin != nil, !storageFailed, error==nil else{return false}
        clearGeneration()
        var b=book
        let origin:UUID
        if let raw=quickSource {
            let m=Item(kind:.chat,text:raw,mine:true,restricted:true)
            origin=m.id;b.entries.append(m)
            composer="";seedPrice="";seedTime="";skipSyntax=false;quickSource=nil
        } else if let id=chatFormOrigin {origin=id}
        else {return false}
        chatFormOrigin=nil
        attachReceipt(in:&b,origin:origin,targets:[entry.id])
        let last=b.entries.last{$0.kind == .chat}?.id
        b.dialogue=Dialogue(topic:"record",source:entry.id,scope:entry.kind,day:entry.day,
                            undo:Correction(saved:entry,receiptOrigin:origin),choices:["undo"],
                            lastMessage:origin,lastReply:last)
        book=b
        return true
    }
    // Reject the entire undo if the user has edited, linked or started any member.
    func undoFiling(_ change:Correction)->Bool {
        let rows=[change.saved]+[change.createdVisit].compactMap{$0}+(change.companions ?? [])
        let ids=Set(rows.map(\.id))
        guard rows.allSatisfy({m in item(m.id)==m && book.session?.task != m.id &&
            (book.stepIDs[m.id] ?? []).isEmpty}),
              !book.entries.contains(where:{m in m.kind != .chat && !ids.contains(m.id) &&
                m.atlasLinks.contains(where:ids.contains)}) else{return false}
        var b=book
        if let previous=change.reassignedFrom,let restored=change.restoredTask {
            guard restored.id==previous.id,item(restored.id)==restored,let i=b.entries.firstIndex(where:{$0.id==restored.id}) else{return false}
            b.entries[i]=previous
        }
        if let before=change.original,let j=b.entries.firstIndex(where:{$0.id==before.id}) {
            b.entries[j]=before
        }
        b.entries.removeAll{ids.contains($0.id) && $0.id != change.original?.id}
        if let id=change.receiptOrigin,let i=b.entries.firstIndex(where:{$0.id==id}) {
            let remaining=b.entries[i].receipt?.targets.filter{!ids.contains($0) && !(change.saved.tied ?? []).contains($0)} ?? []
            let preview=b.entries[i].receipt?.preview
            b.entries[i].receipt=ChatReceipt(targets:remaining,undone:remaining.isEmpty,preview:preview)
        }
        book=b
        guard !storageFailed else{return false}
        if let id=selected,ids.contains(id),item(id)==nil {selected=nil}
        for m in rows where m.id != change.original?.id {cleanMedia(m)}
        return true
    }
    func reviewFiling(_ rows:[Item],origin:UUID,cn:String,english:String) {
        if rows.contains(where:{$0.confidential}) {update(origin){$0.restricted=true}}
        var d=Dialogue(topic:"filing",lastMessage:origin)
        d.filingOrigin=origin
        d.review=FilingReview(origin:origin,rows:rows)
        respond(cn,english,d,buttons:["yes","no"])
    }
    func handleFilingReview(_ q:String,_ action:String?,_ d:inout Dialogue)->Bool{
        guard let draft=d.review else{return false}
        d.review=nil;d.filingOrigin=nil
        if action=="no" || ["取消","算了","不了","不用","不要","不记","no","cancel"].contains(q){
            respond("好。","Okay.",d);return true
        }
        if draft.allowChange==true && action==nil && !["就这样","确认","记吧","收录","save"].contains(q){return false}
        guard action=="yes" || ["收录","好","对","好的","就这样","是","确认","行","嗯","记吧","可以","yes","ok","save"].contains(q) else{return false}
        guard !draft.picked.isEmpty else{respond("好。","Okay.",d);return true}
        commitFiling(draft.picked,origin:draft.origin,replyTo:d.lastMessage)
        return true
    }
    func similarRecord(_ row:Item)->Item? {
        book.entries.last { other in
            other.kind==row.kind && other.workspace==nil && !other.hidden &&
            other.text.speech==row.text.speech && other.file?.desk==row.file?.desk &&
            other.person.folded==row.person.folded && other.cents==row.cents &&
            other.time==row.time && other.paid==row.paid && (other.unscheduled==true)==(row.unscheduled==true) &&
            sameDay(other.day ?? other.date,row.day ?? row.date)
        }
    }
    func commitFiling(_ rows:[Item],origin:UUID,replyTo:UUID?=nil) {
        guard !rows.isEmpty,let source=item(origin),source.kind == .chat,source.mine,inUse,!storageFailed else{return}
        var d=Dialogue(topic:"record",lastMessage:replyTo ?? origin)
        var writing=[Item](),targets=[UUID]()
        var mapped=[UUID:UUID]()
        for row in rows {
            if writing.contains(where:{$0.kind==row.kind && $0.text.speech==row.text.speech &&
                $0.cents==row.cents && $0.time==row.time && sameDay($0.day ?? $0.date,row.day ?? row.date)}) {continue}
            if let previous=similarRecord(row) {
                mapped[row.id]=previous.id
                if row.visitState != nil {targets.append(previous.id)}
                continue
            }
            guard item(row.id)==nil else{return}
            targets.append(row.id);writing.append(row)
        }
        guard !writing.isEmpty else{
            let old=similarRecord(rows[0]);d.source=old?.id
            respond("这条已经记过了。","Already saved.",d,buttons:["read"],reference:old?.id);return
        }
        let chosen=Set(rows.map(\.id))
        for i in writing.indices {
            writing[i].tied=writing[i].tied?.filter{chosen.contains($0)}.map{mapped[$0] ?? $0}
        }
        var b=book
        b.entries+=writing
        book=b
        guard !storageFailed else{return}
        if let task=writing.first(where:{$0.kind == .task}) {selected=task.id}
        let first=writing.first{$0.kind == .expense} ?? writing[0]
        d.undo=Correction(saved:first,companions:writing.filter{$0.id != first.id})
        d.filingOrigin=origin;d.source=first.id;d.scope=first.kind;d.day=first.day
        let reply=filingReply(writing)
        respond(reply.0,reply.1,d,buttons:["undo"],reference:first.id,filed:targets,compact:writing.allSatisfy{$0.kind == .task})
    }
    func filingReply(_ rows:[Item])->(String,String) {
        if let feeling=rows.first(where:{$0.kind == .mood}),
           feeling.text.speech.hasAny(["开心","快乐","好棒","好好","真好","很好","happy","great"]),
           !feeling.text.speech.hasAny(["不开心","不快乐"]){
            if rows.contains(where:{$0.visitState == .met}){
                return ("你俩聊什么聊得这么开心呀？","What did you two get talking about?")
            }
            if let exercise=rows.first(where:{$0.file?.desk=="activity"}){
                let distance=exercise.text.match(#"(\d+(?:\.\d+)?)\s*(?:公里|km)"#)?[1]
                if let distance {return ("\(distance) 公里！今天这趟挺值呀。","\(distance) km and a good mood to go with it.")}
            }
        }
        if let bill=rows.first(where:{$0.balance}){
            let a=money(bill.outstanding)
            return ("\(bill.person)那份是 ¥\(a)。","\(bill.person)’s share is ¥\(a).")
        }
        if let mood=rows.first(where:{$0.kind == .mood}){
            if mood.text.speech.hasAny(["不开心","难过","糟","烦","焦虑","低落","sad","rough","anxious"]){
                return ("嗯，我在。想说说是哪一刻开始的吗？","I’m here. Was there a moment when it shifted?")
            }
            if mood.text.speech.hasAny(["开心","快乐","好棒","好好","真好","很好","happy","great"]){
                return ("今天最开心的是哪一刻呀？","What was the best moment?")
            }
        }
        if let bill=rows.first(where:{$0.kind == .expense}),let cents=bill.cents{
            return ("\(bill.text)，¥\(money(cents))。","\(bill.text), ¥\(money(cents)).")
        }
        if let task=rows.first(where:{$0.kind == .task}),let date=task.day{
            let when=task.time.isEmpty ? "":" "+task.time
            return ("排在\(dayLabel(date,false))\(when)。","Scheduled for \(dayLabel(date,true).lowercased())\(when).")
        }
        if rows.contains(where:{$0.file?.desk=="activity"}){
            return ("这周已经运动 \(thisWeek.count) 次了。","\(thisWeek.count) workouts this week.")
        }
        return ("记下了。","Got it.")
    }
}
