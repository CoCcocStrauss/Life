import Foundation

extension Store {
    static let columns=["taste","firsts","editions","later","lessons"]
    func columnTitle(_ key:String)->String?{
        guard let n=Self.columns.firstIndex(of:key) else{return nil}
        return (en ? ["Taste notes","Firsts","Release notes","Later on","Field notes"]:["审美研究所","第一次","更新日志","后来","经验簿"])[n]
    }
    // Copies, quotes and replies retain the visibility of every source.
    func allowsSources(_ item: Item, _ allowed: (Item) -> Bool) -> Bool {
        guard allowed(item) else { return false }
        if item.link == nil && item.reference == nil && item.replyTo == nil { return true }
        var pending = [item]
        var seen = Set<UUID>()
        while let row = pending.popLast() {
            guard seen.insert(row.id).inserted else { continue }
            // A boundary links to its rule, not a record.
            for id in [row.kind == .boundary ? nil : row.link, row.reference, row.replyTo].compactMap({ $0 }) {
                guard let source = self.item(id), allowed(source) else { return false }
                pending.append(source)
            }
        }
        return true
    }
    func visible(_ m:Item)->Bool {
        allowsSources(m) { row in
            if row.restricted == true || row.privateNote == true || row.workspace != nil ||
                row.file?.desk == "therapy" || row.file?.desk == "letter" { return false }
            if row.confidential && book.showPrivate != true { return false }
            return row.kind != .chat || book.showChat == true
        }
    }
    func canSummarize(_ m:Item)->Bool {
        allowsSources(m) { row in
            !row.confidential && row.kind != .chat && !row.hidden &&
            active(row.track) && !voice(resolved(row).actor).muted
        }
    }
    func projected(_ m:Item)->Item?{
        guard m.file != nil || m.kind == .journal || m.kind == .memory else{return nil}
        var out=m
        if m.file?.desk=="lesson" {out.publisher="lessons"}
        else if m.file?.desk=="first" || (m.kind == .journal && m.text.hasPrefix("第一次")) {out.publisher="firsts"}
        else if m.file?.desk=="version" || m.special=="edition" {out.publisher="editions"}
        else if m.kind == .wish && m.done {out.publisher="later";out.date=m.completed ?? m.date}
        else if m.kind == .clips && m.file?.tag.clean.isEmpty==false {out.publisher="taste"}
        else {return nil}
        return out
    }
    func editionCopy(_ until:Date)->(String,String)? {
        let entries=book.entries.filter{m in m.file != nil && canSummarize(m) && m.file?.desk != "version" && m.date<=until && m.date>=shiftDay(until,-30)}
        let picks=entries.filter{$0.kind == .clips}
        let firsts=entries.filter{$0.file?.desk=="first"}
        let done=entries.filter{$0.kind == .wish && $0.done}
        let tries=entries.filter{$0.kind == .wish && $0.stage==2}
        guard entries.count>=3,picks.count+firsts.count+done.count+tries.count>0 else{return nil}
        var cn=["过去 30 天的更新记录"],english=["The last 30 days"]
        if let x=firsts.last {cn.append("新增了 \(firsts.count) 个第一次。最近一次是「\(x.text.brief())」。");english.append(firsts.count == 1 ? "Your first this month was “\(x.display(true).brief())”." : "\(firsts.count) firsts. The latest was “\(x.display(true).brief())”.")}
        if let x=done.last {cn.append("心愿单里有 \(done.count) 件已经实现了，包括「\(x.text.brief())」。");english.append(done.count == 1 ? "One wish came true. You can check off “\(x.display(true).brief())”." : "\(done.count) wishes came true, including “\(x.display(true).brief())”.")}
        if !tries.isEmpty {cn.append("还有 \(tries.count) 件，你决定放下了。");english.append("You let go of \(tries.count) too.")}
        if let x=picks.last {cn.append("收了 \(picks.count) 条灵感。最后一条是「\(x.text.brief())」。");english.append(picks.count == 1 ? "You saved “\(x.display(true).brief())”." : "\(picks.count) new saves. The latest was “\(x.display(true).brief())”.")}
        return (cn.joined(separator:"\n\n"),english.joined(separator:"\n\n"))
    }
    func refreshEdition(){
        guard !book.entries.contains(where:{$0.special=="edition" && $0.date>shiftDay(now,-30)}),
              editionCopy(Date()) != nil else{return}
        // Compute from the current source records at display time.
        add(Item(kind:.memory,text:"版本回顾",english:"Release notes",date:Date(),special:"edition",publisher:"editions"))
    }
    func article(_ m:Item)->String? {
        let title=m.display(en)
        let detail=m.file?.note.clean ?? ""
        let extra=detail.isEmpty ? "":"\n\n"+detail
        if let log=m.review,let earlier=log.past.last,!detail.isEmpty,m.file?.desk.isMedia==true{
            let then=String(repeating:"★",count:max(0,min(earlier.stars,5)))
            let now=String(repeating:"★",count:max(0,min(log.stars,5)))
            return [title,shortDate(earlier.date,en)+"   "+then,earlier.note,tr("这一次","This time")+"   "+now,detail].filter{!$0.isEmpty}.joined(separator:"\n\n")
        }
        switch m.actor {
        case "taste":
            guard let tag=m.file?.tag.clean,!tag.isEmpty else{return nil}
            let similar=book.entries.filter{$0.kind == .clips && !$0.hidden && visible($0) && $0.file?.tag.folded==tag.folded && $0.date<m.date}
            guard let old=similar.first else{return title+extra}
            return tr("第 \(similar.count+1) 次见到「\(tag)」了。今天你存的是「\(title)」。\n\n往前翻，\(shortDate(old.date,false)) 最早留下的那条叫「\(old.text.brief())」。把这两条放一起看，你最喜欢的是不是同一个细节？","Save number \(similar.count+1) under “\(tag)”. Today it was “\(title)”.\n\nOn \(shortDate(old.date,true)) it was “\(old.display(true).brief())”. I wonder if the same detail caught your eye both times.")
        case "firsts":
            let count=book.entries.filter{$0.file?.desk=="first" && !$0.hidden && visible($0) && $0.date<=m.date && Calendar.current.isDate($0.date,equalTo:m.date,toGranularity:.year)}.count
            return count>0 && m.file?.desk=="first" ? tr("今年记下的第 \(count) 个第一次。\n\n\(title)","Firsts you’ve marked this year, number \(count).\n\n\(title)")+extra:title+extra
        case "editions":
            if m.special=="edition",let copy=editionCopy(m.date){return en ? copy.1:copy.0}
            return title+extra
        case "later":
            let initial=item(m.id)?.date ?? m.date
            let days=Calendar.current.dateComponents([.day],from:dayStart(initial),to:dayStart(m.date)).day ?? 0
            return tr("\(shortDate(initial,false))，你写下了一个心愿。\n\n「\(title)」\n\n"+(days>0 ? "隔了 \(days) 天，今天翻到它，旁边已经打上了勾。":"这一次，想做和做到碰巧在同一天。"),"On \(shortDate(initial,true)), you made a wish.\n\n“\(title)”\n\n"+(days>0 ? "You checked it off \(days) days later.":"You made it happen the very same day."))+extra
        case "lessons":
            return tr("给下次遇到这件事的你留个口信。\n\n「\(title)」","A note you left for next time.\n\n“\(title)”")+extra
        default:
            if let f=m.file {return title+extra+(f.place.isEmpty ? "":"\n\n"+f.place)}
            return nil
        }
    }
    func checkIn(force:Bool=false) {
        let t=Date()
        let frequency=book.frequency ?? 2
        guard frequency>0, !book.quiet,!thread.listening,thread.pending==nil,thread.queued==nil,thread.review==nil, panel==nil,tab==0,
              composer.clean.isEmpty,waitingFor==nil,editKind == .chat,book.session==nil,
              (book.snoozeUntil ?? .distantPast)<=t else{return}
        if !force && plannedGreeting(t){return}
        if !force {
            if let date=lastLine?.date,t.timeIntervalSince(date)<100{return}
            if let date=book.lastHello,t.timeIntervalSince(date)<(frequency==2 ? 3:24)*3600{return}
        }
        let seen=Set(book.surfaced ?? [])
        let pool=book.entries.reversed().filter{m in
            guard m.file != nil,!m.confidential,!m.hidden,!m.done,!seen.contains(m.id),m.stage != 2,
                  !voice(resolved(m).actor).muted,!m.searchKey.folded.hasAny(book.avoid ?? []) else{return false}
            return force || t.timeIntervalSince(m.date)>120
        }
        if !force && suggestGrouping(pool,t){return}
        var reply:(Item,String,String)?
        for m in pool {
            guard let f=m.file else{continue}
            let name=m.text.brief()
            if m.kind == .clips {
                let place=f.place.clean
                if !place.isEmpty && pool.filter({$0.kind == .clips && $0.file?.place==place}).count>=2 {
                    reply=(m,"最近又看见「\(place)」了。你是有点想去，还是单纯喜欢看那边的日常？","\(place) keeps turning up in your saves. Planning a trip or just enjoying the view?")
                } else if !m.person.isEmpty {
                    reply=(m,"刚翻到你给 \(m.person) 留着的「\(name)」。你们后来聊起过这个吗？","I found “\(name)” in your saves for \(m.person). Did it ever come up?")
                } else {
                    reply=(m,"随手翻到「\(name)」。"+(f.note.isEmpty ? "当时是哪一点让你想存下来呀？":"你当时在旁边写了句「\(f.note.brief())」。"),"I came across “\(name)”. "+(f.note.isEmpty ? "What caught your eye?":"You wrote “\(f.note.brief())” beside it."))
                }
            } else if m.kind == .wish {
                reply=(m,"「\(name)」还在你的心愿单里。现在再看到，还是会心动吗？","“\(name)” is still on your wish list. Does it still have that pull?")
            } else if f.desk=="decision" {
                reply=(m,"你那天写的「\(name)」，后来怎么样啦？","How did “\(name)” turn out?")
            } else if f.desk=="closet" && (f.wears ?? []).count>=3 {
                reply=(m,"这件「\(name)」已经穿过 \(f.wears!.count) 次了。好奇你最喜欢配哪一件。","You've worn “\(name)” \(f.wears!.count) times. What's your favorite pairing?")
            } else if f.desk=="go" {reply=(m,"周末要是还没想好去哪儿，我刚翻到你存的「\(name)」。","I just found “\(name)” in your places. A thought for the weekend.")}
            if reply != nil {break}
        }
        guard let (m,cn,eng)=reply else{return}
        var state=book;state.lastHello=t
        state.surfaced=Array(((state.surfaced ?? [])+[m.id]).suffix(180))
        book=state
        respond(cn,eng,Dialogue(topic:"hello",source:m.id,scope:m.kind),buttons:["read","laterHello","skipHello"],reference:m.id)
    }
}
