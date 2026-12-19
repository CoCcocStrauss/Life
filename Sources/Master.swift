import SwiftUI

struct MasterStrip: View {
    @EnvironmentObject var s: Store
    @Binding var expanded: Bool
    var body: some View {
        let n = s.today.count
        let count = n - s.open.count
        let tiny = (s.book.small || s.book.quiet) && !expanded
        VStack(spacing:0) {
            HStack(spacing:7) {
                ZStack {
                    Circle().stroke(Color.rule,lineWidth:2)
                    Circle().trim(from:0,to:CGFloat(count)/CGFloat(max(n,1)))
                        .stroke(Color.ink,style:StrokeStyle(lineWidth:2,lineCap:.round)).rotationEffect(.degrees(-90))
                    if s.book.quiet { Glyph("bolt.fill",7) }
                }.frame(width:13,height:13)
                if expanded { Text(s.tr("今天","Today")).fontWeight(.medium);Spacer() }
                if tiny || expanded {
                    Text("\(count)/\(n)").monospacedDigit()
                } else if let task = s.current {
                    if let track=s.track(task.track) {Glyph(track.icon,12)}
                    if !task.time.isEmpty {Text(task.time).foregroundStyle(Color.sub).monospacedDigit()}
                    Text(task.display(s.en)).fontWeight(.medium).lineLimit(1)
                } else {Text(n==0 ? s.tr("今天","Today"):s.tr("都做完了","All done"))}
                if !tiny && !expanded && s.current != nil {Text("\(count)/\(n)").monospacedDigit().foregroundStyle(Color.sub)}
                if !tiny {Glyph(expanded ? "chevron.up" : "chevron.down",10,.medium)}
            }
            .padding(.horizontal,13).frame(height:expanded ? 37 : 31)
            .font(.system(size:12)).contentShape(Rectangle())
            .onTapGesture {
                if s.book.small && !expanded && !s.book.quiet {s.book.small=false}
                else { expanded.toggle() }
            }
            .gesture(DragGesture(minimumDistance:12).onEnded { v in
                let d = v.translation
                if abs(d.width) > abs(d.height) {
                    if let id = s.current?.id,let i = s.open.firstIndex(where:{$0.id == id}) {
                        let items = s.open
                        s.selected = items[(i+items.count+(d.width<0 ? 1 : -1))%items.count].id
                        s.book.small = false
                    }
                } else {
                    expanded = d.height > 0
                    s.book.small = !expanded
                }
            })
            .accessibilityAddTraits(.isButton).accessibilityAction {expanded.toggle()}
            if expanded {
                ScrollView {
                    VStack(spacing:0) {
                        ForEach(s.groups(s.today)) { group in
                            Divider()
                            HStack {Glyph(group.icon,12); Text(group.title);Spacer()}
                                .font(.system(size:12,weight:.medium)).foregroundStyle(Color.sub).padding(.top,8)
                            ForEach(group.items){item in TaskRow(item:item)}
                        }
                    }.padding(.horizontal,14)
                }.frame(height:min(225,CGFloat(n)*70))
                Divider()
                HStack {
                    IconKey("calendar",s.tr("每日总览","Daily plan"),16){s.showDay()}
                    Spacer()
                    IconKey("flag",s.tr("主线","Tracks"),15){s.panel = .tracks}
                    Spacer()
                    IconKey("plus",s.tr("新增","New"),15){s.panel = .plan(nil,nil,s.now,nil)}
                }.padding(.horizontal,11)
            }
        }
        .frame(maxWidth:expanded ? .infinity : nil)
        .background(.white,in:RoundedRectangle(cornerRadius:15,style:.circular))
        .overlay(RoundedRectangle(cornerRadius:15,style:.circular).stroke(Color(white:0.81),lineWidth:0.8))
        .padding(.horizontal,16)
    }
}

struct TaskRow: View {
    @EnvironmentObject var s: Store
    var item: Item
    var more=false
    var body: some View {
        HStack(spacing:0) {
            Button { s.toggle(item.id) } label:{
                Glyph(item.done ? "checkmark.circle.fill":"circle",17).frame(width:30,height:41,alignment:.leading)
            }.accessibilityLabel(s.tr("完成","Complete"))
            Button {s.push(.task(item.id))} label: {
                HStack(spacing:6) {
                    VStack(alignment:.leading,spacing:3) {
                        Text(item.display(s.en)).lineLimit(1).strikethrough(item.done)
                        if more {
                            HStack(spacing:9){
                                if s.byCategory {Text(s.track(item.track)?.title(s.en) ?? s.tr("收件箱","Inbox"))}
                                else if let c=item.category,!c.isEmpty {Text(s.category(c))}
                                if let m=item.effort {Text("\(m) min")}
                                if s.scope==2 {Text(item.day.map{shortDate($0,s.en)} ?? s.tr("备选","Later"))}
                            }.font(.system(size:11)).foregroundStyle(Color.sub).lineLimit(1)
                        }
                    }
                    Spacer()
                    Text(item.time).font(.system(size:12)).foregroundStyle(Color.sub).monospacedDigit()
                }.frame(height:more ? 52:41)
            }
        }.font(.system(size:13.5)).foregroundStyle(item.done ? Color.sub : .ink)
    }
}

struct Tail: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to:CGPoint(x:4,y:0))
        path.addQuadCurve(to:CGPoint(x:0,y:16),control:CGPoint(x:5,y:14))
        path.addQuadCurve(to:CGPoint(x:16,y:6),control:CGPoint(x:12,y:16))
        return path
    }
}
struct Bubble: View {
    @EnvironmentObject var s: Store
    var entry: Item
    var body: some View {
        let mine = entry.mine
        let linked = s.item(entry.link)
        let color = mine ? Color.ink : Color.fog
        VStack(spacing:10) {
            if !entry.time.isEmpty {
                Text(entry.time).font(.system(size:11,weight:.medium)).foregroundStyle(Color.sub).monospacedDigit().padding(.top,5)
            }
            HStack {
                if mine { Spacer(minLength:54) }
                HStack(spacing:7) {
                    if let linked {
                        Glyph(linked.done ? "checkmark.circle.fill":linked.kind.icon,15)
                        Text(linked.display(s.en)).strikethrough(linked.done)
                    } else {
                        VStack(alignment:.leading,spacing:6){
                            Text(entry.display(s.en))
                            if entry.weatherSource==true {Link("Open-Meteo",destination:URL(string:"https://open-meteo.com/")!).font(.system(size:10)).foregroundStyle(Color.sub)}
                        }
                    }
                }
                .font(.system(size:14.5)).lineSpacing(2).fixedSize(horizontal:false,vertical:true)
                .padding(.horizontal,13).padding(.vertical,9)
                .foregroundStyle(mine ? Color.white : .ink)
                .background(color,in:RoundedRectangle(cornerRadius:17,style:.continuous))
                .background(alignment:mine ? .bottomTrailing:.bottomLeading){
                    Tail().fill(color).frame(width:16,height:16).scaleEffect(x:mine ? -1 : 1,y:1).offset(x:mine ? 4 : -4)
                }
                .onTapGesture {
                    if let id=linked?.id ?? entry.reference, s.item(id) != nil {s.panel = .task(id)}
                }
                .modifier(Portable(item:linked ?? entry))
                .contextMenu {
                    Button{s.push(.screen(.related((linked ?? entry).id)))}label:{Label(s.tr("来源与关联","Connections"),systemImage:"link")}
                    Button { s.derive(linked ?? entry) } label: { Label(Kind.task.title(s.en),systemImage:Kind.task.icon) }
                    Button { s.derive(linked ?? entry,kind:.note) } label:{ Label(Kind.note.title(s.en),systemImage:Kind.note.icon) }
                }
                if !mine { Spacer(minLength:54) }
            }
        }
    }
}

struct ActionStrip: View {
    @EnvironmentObject var s: Store
    @State var dial: Int?
    var body: some View {
        HStack(spacing:8) {
            if let run = s.book.session {
                TimelineView(.periodic(from:.now,by:1)) { context in
                    let secs = run.left ?? max(0,Int(ceil(run.end.timeIntervalSince(context.date))))
                    HStack(spacing:2) {
                        if !run.later {
                            IconKey(run.left == nil ? "pause.fill":"play.fill",s.tr("暂停或继续","Pause or resume"),13){s.pause()}
                        } else {Glyph("clock",16).padding(.leading,11)}
                        Text(String(format:"%02d:%02d",secs/60,secs%60)).monospacedDigit().padding(.horizontal,6)
                        IconKey("xmark",s.tr("取消","Cancel"),12) { s.cancel() }
                    }.background(Color.fog,in:Capsule())
                }
            } else if s.book.checkIn {
                ForEach([0,1,2],id:\.self) { i in
                    let l = s.en ? ["Done","Progress","Later"] : ["完成","写了一点","稍后"]
                    Button(l[i]) {
                        if i == 0, let id = s.book.checkedTask {if s.item(id)?.done == false {s.toggle(id)}}
                        if i == 2 {s.panel = .snooze}
                        s.book.checkIn = false
                        s.add(Item(kind:.chat,text:l[i],mine:true))
                    }.padding(.horizontal,12).frame(height:34).background(Color.fog,in:Capsule())
                }
            } else {
                let minutes = dial ?? s.book.minutes
                HStack(spacing:10) {
                    Button { s.start(minutes:minutes) } label:{
                        Glyph("play.fill",11).padding(.leading,1).frame(width:29,height:29).foregroundStyle(.white)
                            .background(Color.ink,in:Circle())
                    }.accessibilityLabel(s.tr("开始","Start"))
                    HStack(spacing:2.5) {
                        ForEach(1...25,id:\.self) { i in
                            Capsule().fill(i<=minutes ? Color.ink:Color(white:0.73))
                                .frame(width:1.1,height:i==minutes ? 18 : (i%5 == 0 ? 13 : 7))
                        }
                    }.frame(height:34).contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance:0).onChanged { value in
                            dial = min(25,max(1,1+Int((value.location.x/3.6).rounded())))
                        }.onEnded{_ in s.book.minutes = dial ?? s.book.minutes; dial = nil})
                        .accessibilityLabel(s.tr("分钟","Minutes"))
                        .accessibilityAdjustableAction {direction in
                            s.book.minutes = min(25,max(1,minutes + (direction == .increment ? 1 : -1)))
                        }
                    Button {s.book.minutes = [3,5,10,15,25].first{$0>minutes} ?? 3} label: {
                        Text(String(format:"%02d:00",minutes)).monospacedDigit().frame(height:34)
                    }
                }.padding(.leading,4).padding(.trailing,11).frame(height:37).background(Color.fog,in:Capsule())
                IconKey("clock",s.tr("稍后","Later"),17){ s.panel = .snooze }
                if let item = s.current {
                    IconKey("checklist",s.tr("拆分","Steps"),17) { s.panel = .split(item.id) }
                }
            }
        }.font(.system(size:12.5,weight:.medium)).frame(maxWidth:.infinity,alignment:.leading)
    }
}

struct ChatPage: View {
    @EnvironmentObject var s: Store
    @State private var expanded = false
    @State private var choose = false
    @FocusState private var typing: Bool
    var body: some View {
        let height: CGFloat = s.book.cover == 0 || typing ? 42 : 69
        VStack(spacing:0) {
            if let rule=s.dueRule {RulePrompt(rule:rule)}
            ZStack(alignment:.top) {
                VStack(spacing:0) {
                    CoverArt(style:typing ? 0 : s.book.cover,photo:s.book.photo)
                        .frame(height:height).contentShape(Rectangle()).onTapGesture{s.panel = .cover}
                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(spacing:10) {
                                ForEach(s.book.entries.filter{$0.kind == .chat}) { m in
                                    if m.id != s.arriving {Bubble(entry:m).id(m.id)}
                                }
                                if s.arriving != nil || s.waitingFor != nil {
                                    if s.fragment.isEmpty {TypingDots()}
                                    else {Bubble(entry:Item(kind:.chat,text:s.fragment))}
                                } else if let d=s.book.dialogue,d.lastReply==s.lastLine?.id,let options=d.choices,!options.isEmpty {
                                    Suggestions(options:options)
                                }
                                ActionStrip().id("end")
                            }.padding(.horizontal,16).padding(.vertical,9)
                        }.scrollIndicators(.hidden)
                        .defaultScrollAnchor(.bottom)
                        .onChange(of:s.topSignal){_,_ in proxy.scrollTo("end",anchor:.bottom)}
                        .onChange(of:s.fragment){_,v in if !v.isEmpty {proxy.scrollTo("end",anchor:.bottom)}}
                        .onChange(of:s.arriving){_,v in if v==nil {withAnimation(.easeOut(duration:0.15)){proxy.scrollTo("end",anchor:.bottom)}}}
                        .onChange(of:s.book.entries.count){_,_ in withAnimation(.easeOut(duration:0.2)){proxy.scrollTo("end",anchor:.bottom)}}
                        .onTapGesture { typing = false;choose = false }
                    }
                }
                if expanded {
                    Color.white.opacity(0.72).onTapGesture {expanded = false}
                }
                MasterStrip(expanded:$expanded).padding(.top,expanded ? 3 : (height-31)/2)
            }
            WordPreview()
            if choose {
                WordStrip(choose:$choose)
                HStack(spacing:2) {
                    ForEach([Kind.chat,.task,.note,.journal]){ k in
                        Button {s.editKind = k;choose = false;typing = true} label: {
                            VStack(spacing:4){Glyph(k.icon,16);Text(k.title(s.en)).font(.system(size:11))}
                                .frame(maxWidth:.infinity).frame(height:49)
                                .background(s.editKind == k ? Color.fog:.white,in:RoundedRectangle(cornerRadius:12))
                        }
                    }
                    Button {choose=false;typing=false;s.panel = .capture} label:{
                        VStack(spacing:4){Glyph("text.bubble",16);Text(s.tr("导入","Import")).font(.system(size:11))}.frame(maxWidth:.infinity).frame(height:49)
                    }
                }.padding(.horizontal,13).transition(.opacity)
            }
            if s.editKind != .chat {
                HStack {TrackChoice(id:$s.composeTrack);Spacer()
                    if s.editKind == .task {
                        IconKey("calendar",s.tr("日程","Plan"),15){s.showDay()}
                    }
                }.padding(.horizontal,20)
            }
            compose
        }
        .animation(.easeInOut(duration:0.21),value:expanded)
        .animation(.easeOut(duration:0.15),value:choose)
        .onChange(of:s.composer){_,text in if text.isEmpty {s.skipSyntax=false}}
        .onChange(of:s.panel){_,v in if v != nil {typing = false;expanded = false}}
    }
    var compose: some View {
        let empty = s.composer.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty
        return HStack(spacing:8) {
            Button {s.panel = .mail(.note)} label: {
                Glyph("envelope",16).frame(width:35,height:35).background(Color.fog,in:Circle())
            }.accessibilityLabel(Kind.mail.title(s.en))
            HStack(spacing:8) {
                Button {choose.toggle()} label: {
                    HStack(spacing:4){Text(s.editKind.title(s.en)).font(.system(size:12.5,weight:.medium));Glyph("chevron.down",9,.medium)}
                        .fixedSize().frame(height:29)
                }
                Rectangle().fill(Color.rule).frame(width:1,height:14)
                TextField("",text:$s.composer,axis:.vertical).textFieldStyle(.plain).font(.system(size:14))
                    .lineLimit(1...3).focused($typing).onSubmit{s.send()}
                Button {s.send();choose = false} label:{
                    Glyph("arrow.up",14,.semibold).frame(width:26,height:26)
                        .background(empty ? Color.fog:Color.ink,in:Circle()).foregroundStyle(empty ? Color.sub:.white)
                }.disabled(empty).accessibilityLabel(s.tr("发送","Send"))
            }.padding(.leading,12).padding(.trailing,5).padding(.vertical,4)
                .overlay(RoundedRectangle(cornerRadius:18,style:.circular).stroke(Color(white:0.8),lineWidth:0.8).allowsHitTesting(false))
        }.padding(.horizontal,14).padding(.top,6).padding(.bottom,11)
    }
}
