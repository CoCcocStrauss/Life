import SwiftUI

extension Store {
    var sources:[String] {
        var ids=["master","me"]
        ids.append(contentsOf:Self.columns)
        ids.append(contentsOf:book.accounts ?? [])
        ids.append(contentsOf:tracks.map{$0.id.uuidString})
        ids.append(contentsOf:Kind.allCases.filter{$0 != .chat && $0 != .mail}.map(\.rawValue))
        return ids
    }
    func voice(_ id:String)->Voice {book.voices?[id] ?? Voice()}
    func author(_ id:String,original:Bool=false)->String {
        if !original && !voice(id).alias.isEmpty {return voice(id).alias}
        if let column=columnTitle(id){return column}
        if let t=track(UUID(uuidString:id)) {return t.title(en)+(t.icon=="briefcase" ? tr("部"," desk"):"")}
        if (book.accounts ?? []).contains(id) {return tr("自定义账号","Custom account")}
        if id=="master" {return "Master"}
        if id=="me" {return book.name.isEmpty ? tr("我","Me"):book.name}
        if id=="memory" {return tr("过去的我","Past me")}
        if id=="note" {return tr("人生杂物间","The drawer")}
        return Kind(rawValue:id)?.title(en) ?? id
    }
    func avatar(_ id:String)->String {
        if (book.accounts ?? []).contains(id) {return voice(id).route?.icon ?? "at"}
        if let i=Self.columns.firstIndex(of:id){return ["eyeglasses","sparkles","arrow.triangle.2.circlepath","arrow.uturn.forward","lightbulb"][i]}
        if id=="master" {return "pawprint.fill"}
        return track(UUID(uuidString:id))?.icon ?? Kind(rawValue:id)?.icon ?? "person"
    }
    var digestTasks: [Item] { today.filter { canSummarize($0) } }
    var dailyCopy: [String] {
        let rows = digestTasks
        let n = rows.count, done = rows.filter(\.done).count
        let mins = book.entries.filter {
            $0.kind == .focus && sameDay($0.date,now) && canSummarize($0)
        }.reduce(0) { $0 + (Int($1.time.prefix(while: { $0.isNumber })) ?? 0) }
        if n == 0 && mins == 0 {
            if (personal || book.entries.isEmpty) && !book.entries.contains(where: { $0.special == "digest" && sameDay($0.date,now) }) { return [] }
            return ["今天这页，先留白。", "A little room on today’s page."]
        }
        let cn = n == 0 ? "" : "今天排了 \(n) 件事，已经划掉 \(done) 件。"
        let en = n == 0 ? "" : "You finished \(done) of \(n) planned \(n == 1 ? "task" : "tasks") today."
        let zhTime = mins > 0 ? "计时器记下了 \(mins) 分钟。" : ""
        let enTime = mins > 0 ? (n > 0 ? " " : "") + "You logged \(mins) minutes." : ""
        return [cn + zhTime, en + enTime]
    }
    func digestStory(_ m: Item) -> String {
        guard sameDay(m.date, now) else { return m.display(en) }
        let copy = dailyCopy
        guard !copy.isEmpty else { return "" }
        let head = copy[en ? 1 : 0]
        let rows = digestTasks
        let next = rows.first { !$0.done && $0.id == selected } ?? rows.first { !$0.done }
        if let next {
            return head + tr("\n\n接下来轮到「\(next.display(false))」。如果你是来这里躲它的，那我们俩刚好打了个照面。",
                             "\n\nNext up is “\(next.display(true))”. If you came here to hide from that one, this is a slightly awkward place for us to meet.")
        }
        if rows.isEmpty { return head }
        return head + tr("\n\n我又翻了一遍，确实都划掉了。剩下的时间归你。", "\n\nI checked twice. All ticked off. The rest of the day is yours.")
    }
    func refreshDigest(){
        let copy=dailyCopy
        guard !copy.isEmpty else {return}
        if let i=book.entries.lastIndex(where:{$0.special=="digest" && sameDay($0.date,now)}) {
            guard book.entries[i].text != copy[0] || book.entries[i].english != copy[1] else {return}
            var m=book.entries[i];m.text=copy[0];m.english=copy[1];book.entries[i]=m
        } else {
            book.entries.append(Item(kind:.memory,text:copy[0],english:copy[1],date:now,special:"digest"))
        }
    }
    func saveVoice(_ key:String,_ draft:Voice){
        var b=book
        var all=b.voices ?? [:]
        if let route=draft.route {
            for k in b.accounts ?? [] where all[k]?.route==route {all[k]?.route=nil}
        }
        all[key]=draft;b.voices=all;book=b
    }
    func resolved(_ original:Item)->Item {
        if original.publisher==nil,let column=projected(original){return column}
        guard original.publisher==nil,original.track==nil,original.special==nil,
              let key=book.accounts?.first(where:{voice($0).route==original.kind}) else {return original}
        var item=original;item.publisher=key;return item
    }
    func stream(_ mode:Int)->[Item] {
        let entries=book.entries.reversed().filter{m in
            if !visible(m) || m.kind == .chat && m.link != nil {return false}
            if m.special=="edition" && editionCopy(m.date)==nil {return false}
            return true
        }.map{resolved($0)}
        if mode==4 {return entries.filter(\.saved)}
        let sorted=entries.sorted{$0.date>$1.date}
        if mode==2 {return sorted}
        let pool=sorted.filter {m in
            let v=voice(m.actor)
            if let parent=item(m.replyTo),parent.hidden || !active(parent.track) || voice(resolved(parent).actor).muted {return false}
            if m.hidden || v.muted {return false}
            if mode==0 && book.mix?.history==0 && m.date<shiftDay(now,-14) {return false}
            if !active(m.track) && m.special != "farewell" {return false}
            if book.quiet && (m.special=="digest" || m.kind == .task || m.kind == .boundary) {return false}
            if mode==1 {return v.followed}
            if mode==3 {return m.date<shiftDay(now,-14) && m.special != "digest"}
            return m.special != "digest" || sameDay(m.date,now)
        }
        if mode==1 || mode==3 {return pool}
        let settings=book.mix ?? Mix()
        var actions=[String:Int]()
        for m in entries {
            if m.hidden {actions[m.actor,default:0] -= 3}
            else if m.saved {actions[m.actor,default:0] += 2}
        }
        func score(_ m:Item)->Double {
            let v=voice(m.actor)
            let days=max(0,now.timeIntervalSince(m.date)/86400)
            var rank=10*settings.recency/(1+days*0.65)
            if v.followed {rank+=2}
            if m.kind == v.favorite {rank+=4}
            if Self.columns.contains(m.actor){rank+=7}
            if m.kind == .memory {rank+=4}
            if m.replyTo != nil {rank-=8}
            if m.special=="farewell" && days<2 {rank+=9}
            if m.mine && m.kind == .memory && days<1 && m.replyTo==nil {rank+=10}
            if m.kind == .chat {rank-=3}
            if let t=track(m.track) {rank+=settings.goals*Double(3-t.pace.rank)}
            if days >= 14 {rank+=settings.history*4}
            rank+=Double(max(-7,min(6,actions[m.actor] ?? 0)))
            return rank
        }
        var seen=Set<Date>()
        let batched=pool.filter{m in m.kind != .chat || seen.insert(dayStart(m.date)).inserted}
        var queue=batched.map{($0,score($0))}.sorted{$0.1>$1.1}.map{$0.0}
        var result=[Item]()
        let day=Calendar.current.ordinality(of:.day,in:.era,for:now) ?? 0
        if settings.history > 0 {
            let old=queue.filter{$0.date<shiftDay(now,-14)}
            if !old.isEmpty {
                let pick=old[day % old.count]
                queue.removeAll{$0.id==pick.id}
                queue.insert(pick,at:min(settings.history>1.3 ? 1:3,queue.count))
            }
        }
        while !queue.isEmpty && result.count<50 {
            let idx=queue.firstIndex{m in !result.suffix(2).contains{$0.actor==m.actor}} ?? queue.firstIndex{$0.actor != result.last?.actor} ?? 0
            result.append(queue.remove(at:idx))
        }
        return result
    }

    func story(_ m:Item, conversation:Bool=false)->String {
        if m.special == "digest" { return digestStory(m) }
        if let text=article(m){return text}
        let text=m.display(en)
        let previous=(m.kind == .gift || m.kind == .note) ? book.entries.filter{$0.kind==m.kind && $0.date<m.date && $0.id != m.id && visible($0) && !$0.hidden && active($0.track) && !voice(resolved($0).actor).muted}.sorted{$0.date>$1.date}:[]
        switch m.kind {
        case .application:return text+"\n\n"+m.stageName(en)
        case .measure:return text+"\n\n"+(m.measure ?? "")+" "+(m.unit ?? "")
        case .chat where conversation:
            let lines=book.entries.filter{$0.kind == .chat && visible($0) && $0.link == nil && sameDay($0.date,m.date) && !$0.hidden && !voice(resolved($0).actor).muted}
            if lines.isEmpty {return text}
            return lines.suffix(12).map{line in
                author(resolved(line).actor)+"  "+line.display(en)
            }.joined(separator:"\n\n")
        case .gift:
            let who=m.person
            if m.incomingGift {return tr("从 \(who) 那里收到「\(text)」。","A gift from \(who), “\(text)”.")}
            var line=who.isEmpty ? text:tr("给 \(who) 的礼物，\(text)。","For \(who), \(text).")
            if let value=m.cents {line+=tr("这次记下了 ¥\(money(value))。"," Logged ¥\(money(value)).")}
            let past=previous.filter{!$0.incomingGift && $0.person == who && !who.isEmpty}
            if let last=past.first {
                let when=shortDate(last.date,en)
                line+=tr("\n\n往前翻了一页。\(when) 留下的那一条是「\(last.display(false))」。算上这次，送礼簿里已经有 \(past.count+1) 条和 \(who) 有关的记录了。","\n\nOne page back, on \(when), you wrote down “\(last.display(true))”. That makes \(past.count+1) entries for \(who) in the gift book.")
            }
            return line
        case .task:
            let date=m.day.map{shortDate($0,en)} ?? tr("备选","Someday")
            var line=(m.done ? tr("完成了「\(text)」。","Finished “\(text)”."):tr("「\(text)」还在清单里。","Still on the list, “\(text)”."))
            if m.done,let day=m.finished {line+=tr("划掉它的日子是 \(shortDate(day,false))。"," Checked off on \(shortDate(day,true)).")}
            else if m.day == nil {line+=tr("先放在备选里。"," Set aside for later.")}
            else {line+=tr("原先给它留的位置是\(date) \(m.time)。"," You set aside \(date) \(m.time) for it.")}
            let steps=book.stepIDs[m.id] ?? []
            if !steps.isEmpty {line+="\n\n"+steps.joined(separator:"\n")}
            else if let minutes=m.effort {line+=tr("\n\n你给这件事留了 \(minutes) 分钟。先把第一步做完，剩下的等计时器响了再说。","\n\nYou estimated \(minutes) minutes. Take the first step, then see how you feel when the timer rings.")}
            return line
        case .note:
            if let old=previous.first(where:{$0.track==m.track}) {
                return text+tr("\n\n同一个抽屉里还有一张 \(shortDate(old.date,false)) 的纸条。上面写着「\(old.display(false))」。","\n\nAnother slip of paper in the same drawer, dated \(shortDate(old.date,true)), reads “\(old.display(true))”.")
            }
            return text
        case .expense: return text+(m.cents.map{"\n\n¥"+money($0)} ?? "")
        case .meet,.location: return m.person+"\n\n"+text
        case .birthday: return text+tr(" 的生日在 \(shortDate(m.planned ?? m.date,false))。","’s birthday falls on \(shortDate(m.planned ?? m.date,true)).")
        case .focus: return tr("给「\(text)」留了 \(m.time)。","\(m.time) for “\(text)”.")
        case .boundary: return text+"  "+m.time+"\n"+(m.done ? tr("已完成","Done"):tr("今天例外","Skipped today"))
        default:return text
        }
    }
}
struct FeedPage:View {
    @EnvironmentObject var s:Store
    private var mode:Int {s.feedMode}
    @State private var reading:UUID?
    var body:some View {
        VStack(spacing:0) {
            ChoiceBar(options:s.en ? ["For you","Following","Timeline","Past"]:["为你","关注","时间线","考古"],index:$s.feedMode,equalWidth:true)
                .padding(.bottom,4)
            if s.feedSearching {SearchLine(find:$s.feedQuery).padding(.horizontal,17).padding(.vertical,8)}
            let text=s.feedQuery.clean
            let posts=s.stream(mode).filter{item in
                text.isEmpty || s.author(item.actor).localizedCaseInsensitiveContains(text) ||
                    s.handle(item.actor).localizedCaseInsensitiveContains(text) ||
                    s.story(item,conversation:mode==0).localizedCaseInsensitiveContains(text)
            }
            ScrollView {
                LazyVStack(spacing:0){
                    ForEach(posts){ m in
                        VStack(spacing:0) {FeedRow(item:m,conversation:mode==0);Divider()}.id(m.id)
                    }
                    if posts.isEmpty {EmptyMark()}
                }.scrollTargetLayout()
            }.scrollPosition(id:$reading,anchor:.top).id(mode)
                .onAppear {reading=s.readingPosition[mode]}
                .onChange(of:s.topSignal){_,_ in reading=posts.first?.id}
                .onChange(of:mode){_,new in reading=s.readingPosition[new]}
                .onChange(of:reading){_,new in if let new,text.isEmpty {s.readingPosition[mode]=new}}
        }.simultaneousGesture(MagnifyGesture().onEnded{v in
            if v.magnification<0.78{s.density=1}
            if v.magnification>1.22{s.density=0}
        })
    }
}
struct Byline:View {
    @EnvironmentObject var s:Store
    let id:String
    var body:some View {
        ZStack {
            Circle().fill(Color.fog)
            if id=="master" {Pet().scaleEffect(0.8)}
            else {Glyph(s.avatar(id),16,.medium)}
        }.frame(width:34,height:34)
    }
}
struct FeedRow:View {
    @EnvironmentObject var s:Store
    var item:Item
    var conversation:Bool
    var inThread=false
    var body:some View {
        let actor=item.actor
        let task=s.tasks.first{$0.link==item.id}
        HStack(alignment:.top,spacing:11){
            Button {s.push(.wall(actor))} label:{Byline(id:actor)}.accessibilityLabel(s.author(actor))
            VStack(alignment:.leading,spacing:8) {
                HStack(spacing:7){
                    Button {s.push(.wall(actor))} label:{Text(s.author(actor)).font(.system(size:13.5,weight:.semibold)).lineLimit(1)}
                    Text(s.handle(actor)).font(.system(size:12)).foregroundStyle(Color.sub).lineLimit(1).layoutPriority(-1)
                    if item.byMail {Glyph("envelope",11)}
                    if item.kind != .memory {Glyph(item.kind.icon,11).foregroundStyle(Color.sub)}
                    Spacer()
                    Text(s.stamp(item.date)).fixedSize().font(.system(size:11.5)).foregroundStyle(Color.sub)
                }
                Text(s.story(item,conversation:conversation)).font(.system(size:s.density==0 || inThread ? 14:13)).lineSpacing(s.density==0 || inThread ? 4:2).lineLimit(s.density==0 || inThread ? nil:3).fixedSize(horizontal:false,vertical:true)
                    .frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
                    .onTapGesture(count:2){s.update(item.id){$0.saved.toggle()}}
                    .onTapGesture{if !inThread {s.push(.post(item.id))}}
                    .modifier(Portable(item:item))
                if item.kind == .clips {
                    Button{s.push(.viewer(item.id))}label:{
                        HStack(spacing:10){
                            Poster(m:item).frame(width:69,height:69)
                            Text(item.file?.place.isEmpty==false ? item.file!.place:item.text).lineLimit(2).font(.system(size:12.5)).multilineTextAlignment(.leading)
                            Spacer();Glyph("chevron.right",11).padding(.trailing,9)
                        }.background(Color.fog,in:RoundedRectangle(cornerRadius:12))
                    }
                } else if let origin=s.item(item.link).map({s.resolved($0)}),s.visible(origin),!origin.hidden,s.active(origin.track),!s.voice(origin.actor).muted {
                    Button {s.push(.post(origin.id))} label:{
                        VStack(alignment:.leading,spacing:6) {
                            Text(s.author(origin.actor)).fontWeight(.medium)
                            Text(origin.display(s.en)).lineLimit(3)
                        }.font(.system(size:12.5)).multilineTextAlignment(.leading)
                            .padding(11).frame(maxWidth:.infinity,alignment:.leading)
                            .overlay(RoundedRectangle(cornerRadius:12).stroke(Color.rule,lineWidth:0.8))
                    }
                }
                HStack(spacing:0) {
                    let replies=s.visibleReplies(to:item.id).count
                    Button {s.push(.replyTo(item.id))} label:{
                        HStack(spacing:4){Glyph("bubble.left",15);if replies>0{Text(String(replies)).font(.system(size:11))}}
                            .frame(minWidth:40,minHeight:40)
                    }.accessibilityLabel(s.tr("回复","Reply"))
                    Spacer()
                    IconKey("arrow.2.squarepath",s.tr("引用","Quote"),15){s.push(.write(.memory,item.id))}
                    Spacer()
                    IconKey((task != nil || (item.kind == .task && item.done)) ? "checkmark.circle.fill":"checkmark.circle",Kind.task.title(s.en),16){
                        if item.kind == .task {s.push(.task(item.id))}
                        else if let task {s.push(.task(task.id))}
                        else {s.push(.plan(s.active(item.track) ? item.track:nil,nil,s.now,item.id))}
                    }
                    Spacer()
                    IconKey(item.saved ? "bookmark.fill":"bookmark",s.tr("收藏","Save"),15){s.update(item.id){$0.saved.toggle()}}
                    Spacer()
                    IconKey(item.hidden ? "hand.thumbsdown.fill":"hand.thumbsdown",s.tr("减少推荐","See less"),15){s.update(item.id){$0.hidden.toggle()}}
                }.foregroundStyle(Color.sub).padding(.horizontal,-10)
            }
        }.padding(.horizontal,17).padding(.top,17).padding(.bottom,3)
    }
}

struct Mixer:View {
    @EnvironmentObject var s:Store
    @State private var mix=Mix()
    var body:some View {
        ScrollView {
            VStack(spacing:6){
                Toggle(s.tr("对话进入动态","Chats in feed"),isOn:Binding(get:{s.book.showChat==true},set:{s.book.showChat=$0})).toggleStyle(.switch)
                Toggle(s.tr("人际、健康和财务进入动态","People, health and money in feed"),isOn:Binding(get:{s.book.showPrivate==true},set:{s.book.showPrivate=$0})).toggleStyle(.switch)
                Divider().padding(.vertical,5)
                knob(s.tr("新鲜度","Recency"),$mix.recency)
                knob(s.tr("回忆","Memories"),$mix.history)
                knob(s.tr("主线","Tracks"),$mix.goals)
                Divider().padding(.vertical,7)
                Button {s.push(.account)} label:{HStack{Glyph("plus",15).frame(width:34);Text(s.tr("新账号","New account"));Spacer()}.frame(height:38)}
                ForEach(s.sources,id:\.self){ key in
                    Button {s.push(.voice(key))} label:{
                        HStack(spacing:12) {
                            Byline(id:key);Text(s.author(key)).lineLimit(1);Spacer()
                            if s.voice(key).followed {Glyph("checkmark",13)}
                            if s.voice(key).muted {Glyph("speaker.slash",13)}
                            Glyph("chevron.right",11)
                        }.frame(height:43)
                    }
                }
            }
        }.frame(idealHeight:425,maxHeight:475).onAppear{mix=s.book.mix ?? Mix()}
    }
    func knob(_ label:String,_ value:Binding<Double>)->some View {
        HStack{
            Text(label).frame(width:72,alignment:.leading)
            Slider(value:value,in:0...2,step:0.25,onEditingChanged:{editing in if !editing {s.book.mix=mix}}).accessibilityLabel(label)
            Text("\(Int(value.wrappedValue*100))%").font(.system(size:12)).monospacedDigit().frame(width:42)
        }.frame(height:35)
    }
}
struct VoiceEdit:View {
    @EnvironmentObject var s:Store
    let key:String
    @State private var voice=Voice()
    var body:some View {
        VStack(spacing:10) {
            VoiceForm(voice:$voice,placeholder:s.author(key,original:true))
            if (s.book.accounts ?? []).contains(key){Routing(voice:$voice)}
            HStack{
                if let id=s.track(UUID(uuidString:key))?.id {IconKey("flag",s.tr("主线","Track")){s.push(.track(id))}}
                Spacer()
                IconKey("checkmark",s.tr("保存","Save")) {
                    s.saveVoice(key,voice);s.back()
                }
            }
            Divider()
            ScrollView{
                LazyVStack(spacing:0){
                    ForEach(s.stream(2).filter{$0.actor==key}){m in EntryRow(item:m);Divider()}
                }
            }.frame(idealHeight:210,maxHeight:245)
        }.onAppear{voice=s.voice(key)}
    }
}

struct Routing:View {
    @EnvironmentObject var s:Store
    @Binding var voice:Voice
    var body:some View {
        HStack{
            Text(s.tr("自动取材","Auto source"))
            Spacer()
            Menu {
                Button(s.tr("仅手写","Manual only")){voice.route=nil}
                ForEach(Kind.allCases.filter{$0 != .mail}){k in
                    Button(k.title(s.en)){voice.route=k}
                }
            } label:{Text(voice.route?.title(s.en) ?? s.tr("仅手写","Manual only"))}
                .menuStyle(.borderlessButton).frame(width:120)
        }.frame(height:37).font(.system(size:13))
    }
}
struct NewAccount:View {
    @EnvironmentObject var s:Store
    @State private var draft=Voice(followed:true)
    var body:some View {
        VStack(spacing:9) {
            VoiceForm(voice:$draft,placeholder:s.tr("账号名","Account name"))
            Routing(voice:$draft)
            IconKey("checkmark",s.tr("创建","Create")){
                let key=UUID().uuidString
                s.book.accounts=(s.book.accounts ?? [])+[key]
                s.saveVoice(key,draft);s.back()
            }.disabled(draft.alias.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
        }
    }
}
