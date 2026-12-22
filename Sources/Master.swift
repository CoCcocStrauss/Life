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
                        if more || item.taskBudget != nil {
                            HStack(spacing:9){
                                if let amount=item.taskBudget {Text(budgetLabel(amount,s.en))}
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
    @Environment(\.chatColors) private var colors
    @EnvironmentObject var s: Store
    var entry: Item
    var body: some View {
        let mine = entry.mine
        let linked = s.item(entry.link)
        let color = mine ? colors.outgoing : colors.incoming
        VStack(spacing:entry.receipt==nil ? 10:0) {
            if !entry.time.isEmpty {
                Text(entry.time).font(.system(size:11,weight:.medium)).foregroundStyle(colors.secondary).monospacedDigit().padding(.top,5)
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
                            if entry.weatherSource==true {Link("Open-Meteo",destination:URL(string:"https://open-meteo.com/")!).font(.system(size:10)).foregroundStyle(colors.dark ? Color.white:Color.sub)}
                        }
                    }
                }
                .font(.system(size:14.5)).lineSpacing(2).fixedSize(horizontal:false,vertical:true)
                .padding(.horizontal,13).padding(.vertical,9)
                .foregroundStyle(mine ? colors.onOutgoing : colors.onIncoming)
                .background(color,in:RoundedRectangle(cornerRadius:17,style:.continuous))
                .background(alignment:mine ? .bottomTrailing:.bottomLeading){
                    Tail().fill(color).frame(width:16,height:16).scaleEffect(x:mine ? -1 : 1,y:1).offset(x:mine ? 4 : -4)
                }
                .onTapGesture {
                    if let id=linked?.id ?? entry.reference, s.item(id) != nil {s.panel = .task(id)}
                }
                .modifier(Portable(item:linked ?? entry))
                .contextMenu {
                    if let by=entry.handledBy {
                        Label(by=="local" ? s.tr("本机处理","On device"):by,systemImage:by=="local" ? "internaldrive":"cloud")
                        Divider()
                    }
                    Button{s.push(.screen(.related((linked ?? entry).id)))}label:{Label(s.tr("来源与关联","Connections"),systemImage:"link")}
                    Button { s.derive(linked ?? entry) } label: { Label(Kind.task.title(s.en),systemImage:Kind.task.icon) }
                    Button { s.derive(linked ?? entry,kind:.note) } label:{ Label(Kind.note.title(s.en),systemImage:Kind.note.icon) }
                }
                if !mine,entry.id==s.thread.lastReply,entry.id==s.lastLine?.id,let key=s.thread.sideAction {
                    Button{
                        guard entry.id==s.lastLine?.id,s.thread.sideAction==key else{return}
                        s.send(key)
                    }label:{
                        Glyph(key=="undo" ? "arrow.uturn.backward":"xmark",12,.medium).foregroundStyle(colors.secondary)
                            .frame(width:36,height:40).contentShape(Rectangle())
                    }.accessibilityLabel(s.line(key))
                    Spacer(minLength:0)
                } else if !mine { Spacer(minLength:54) }
            }
            if let count=entry.resultCount,entry.report != nil {
                Button{s.showReport(entry)}label:{
                    HStack(spacing:7){
                        Glyph("tray.full",13)
                        Text(s.tr("已查到 \(count) 条记录","\(count) records found"))
                        Glyph("arrow.up.right",11)
                    }.font(.system(size:12,weight:.medium)).foregroundStyle(colors.text)
                    .padding(.horizontal,11).frame(height:33).background(colors.control,in:Capsule())
                }.frame(maxWidth:.infinity,alignment:.leading).transition(.scale(scale:0.88,anchor:.topLeading).combined(with:.opacity))
            }
            if let receipt=entry.receipt,receipt.preview==nil || s.item(receipt.preview)==nil {
                ChatMark(origin:entry.id,mark:receipt,mine:mine).id(receipt.id)
            }
        }
    }
}

struct ActionStrip: View {
    @Environment(\.chatColors) private var colors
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
                    }.background(colors.control,in:Capsule())
                }
            } else if s.book.checkIn {
                ForEach([0,1,2],id:\.self) { i in
                    let l = s.en ? ["Done","Progress","Later"] : ["完成","写了一点","稍后"]
                    Button(l[i]) {
                        if i == 0, let id = s.book.checkedTask {if s.item(id)?.done == false {s.toggle(id)}}
                        if i == 2 {s.panel = .snooze}
                        s.book.checkIn = false
                        s.add(Item(kind:.chat,text:l[i],mine:true))
                    }.padding(.horizontal,12).frame(height:34).background(colors.control,in:Capsule())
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
                }.padding(.leading,4).padding(.trailing,11).frame(height:37).background(colors.control,in:Capsule())
                IconKey("clock",s.tr("稍后","Later"),17){ s.panel = .snooze }.foregroundStyle(colors.text)
                if let item = s.current {
                    IconKey("checklist",s.tr("拆分","Steps"),17) { s.panel = .split(item.id) }.foregroundStyle(colors.text)
                }
            }
        }.font(.system(size:12.5,weight:.medium)).frame(maxWidth:.infinity,alignment:.leading)
    }
}

// Text edits should only redraw the input and its inline shortcut preview.
@MainActor final class ChatDraft:ObservableObject {
    @Published var text=""
}

private struct LiveBubble:View {
    @ObservedObject var draft:ChatDraft
    let end:()->Void
    var body:some View {
        Group {
            if draft.text.isEmpty {TypingDots()}
            else {Bubble(entry:Item(kind:.chat,text:draft.text))}
        }.background {
            GeometryReader{size in
                Color.clear.onChange(of:size.size.height){_,_ in end()}
            }
        }
    }
}

struct ChatPage: View {
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.chatColors) private var colors
    @EnvironmentObject var s: Store
    @State private var expanded = false
    @State private var choose = false
    @FocusState private var typing: Bool
    var body: some View {
        let photo = s.book.cover==3 ? s.book.photo:nil
        let decorated = !s.book.design.stickers.isEmpty || photo != nil
        let height:CGFloat = !typing && decorated ? 98:42
        VStack(spacing:0) {
            ZStack(alignment:.top) {
                VStack(spacing:0) {
                    Color.clear.frame(height:height)
                        .overlay {
                            if decorated && !typing {
                                CoverArt(style:s.book.design,photo:photo).allowsHitTesting(false)
                            }
                        }.contentShape(Rectangle()).onTapGesture{s.panel = .cover}
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(spacing:10) {
                                if s.personal && s.lastLine == nil && s.arriving == nil && s.waitingFor == nil {
                                    Bubble(entry:Item(kind:.chat,text:"今天想先聊点什么？",english:"What’s on your mind today?"))
                                        .allowsHitTesting(false)
                                }
                                let d=s.thread
                                let last=s.lastLine?.id
                                ForEach(s.book.entries.filter{$0.kind == .chat && ($0.foldedStatus != true || $0.previewOrigin != nil)}) { m in
                                    if let origin=m.previewOrigin {
                                        if let mark=s.item(origin)?.receipt,mark.preview==m.id {
                                            ChatMark(origin:origin,mark:mark,mine:false).id(mark.id)
                                                .transition(.opacity.combined(with:.scale(scale:0.95,anchor:.leading)))
                                        }
                                        if m.foldedStatus != true {Bubble(entry:m).id(m.id)}
                                    }else if let code=m.doorID,let door=ChatDoor(rawValue:code) {
                                        HStack{
                                            Button{s.openDoor(door)}label:{
                                                HStack(spacing:8){
                                                    Glyph(door.info.icon,14)
                                                    Text(m.display(s.en))
                                                    Glyph("arrow.up.right",11)
                                                }.font(.system(size:13,weight:.medium)).padding(.horizontal,13).frame(height:36)
                                                    .foregroundStyle(colors.onIncoming).background(colors.incoming,in:Capsule())
                                            }
                                            Spacer()
                                        }.id(m.id)
                                    }else if m.id==d.lastReply,d.lookup != nil,m.id==last {
                                        LookupPrompt(m:m).id(m.id)
                                    }else if m.id==d.lastReply,let row=d.shoppingReview,m.id==last {
                                        ShoppingCheck(row:row,replyID:m.id).id(m.id)
                                    }else if m.id==d.lastReply,let preview=d.inlineSave,m.id==last {
                                        ReviewAction(draft:preview,replyID:m.id).id(m.id)
                                    }else if m.id==d.lastReply,m.id==last,let focus=d.planFocus,focus.pendingAmount != nil {
                                        BudgetQuestion(entry:m,focus:focus).id(m.id)
                                    }else if m.id==d.lastReply,m.id==last,d.asksToSave {
                                        SaveQuestion(entry:m,d:d).id(m.id)
                                    }else if m.id != s.arriving {Bubble(entry:m).id(m.id)}
                                }
                                if s.arriving != nil || s.waitingFor != nil {
                                    LiveBubble(draft:s.replyDraft){proxy.scrollTo("end",anchor:.bottom)}
                                } else if let d=s.book.dialogue,d.lastReply==s.lastLine?.id,let options=d.choices,!options.isEmpty {
                                    if !d.asksToSave && d.sideAction==nil && d.inlineSave == nil && d.shoppingReview == nil {
                                        let filed=options.contains("undo") && d.undo?.receiptOrigin.flatMap{s.item($0)?.receipt} != nil
                                        let visible=filed ? options.filter{$0 != "undo" && $0 != "read"}:options
                                        if !visible.isEmpty {Suggestions(options:visible)}
                                    }
                                }
                                if let rule=s.dueRule {RulePrompt(rule:rule).id(rule.id)}
                                ActionStrip().id("end")
                            }.padding(.horizontal,16).padding(.vertical,9)
                             .animation(reduced || s.book.quiet ? nil:.easeInOut(duration:0.2),value:s.fetchingReport)
                        }.scrollIndicators(.hidden)
                        .defaultScrollAnchor(.bottom)
                        .onChange(of:s.dueRule?.id){_,id in if id != nil && !typing && !expanded {proxy.scrollTo("end",anchor:.bottom)}}
                        .onChange(of:s.book.dialogue?.undo?.receiptOrigin){_,id in
                            if id != nil {proxy.scrollTo("end",anchor:.bottom)}
                        }
                        .onChange(of:s.fetchingReport){_,_ in proxy.scrollTo("end",anchor:.bottom)}
                        .onChange(of:s.book.dialogue?.review?.origin){_,key in if key != nil {proxy.scrollTo("end",anchor:.bottom)}}
                        .onChange(of:s.topSignal){_,_ in proxy.scrollTo("end",anchor:.bottom)}
                        .onChange(of:s.waitingFor){_,key in if key != nil {proxy.scrollTo("end",anchor:.bottom)}}
                        .onChange(of:s.arriving){_,v in if v==nil {withAnimation(.easeOut(duration:0.15)){proxy.scrollTo("end",anchor:.bottom)}}}
                        .onChange(of:s.book.entries.count){_,_ in withAnimation(.easeOut(duration:0.2)){proxy.scrollTo("end",anchor:.bottom)}}
                        .onTapGesture { typing = false;choose = false }
                    }
                }
                if expanded {
                    colors.page.opacity(0.72).onTapGesture {expanded = false}
                }
                MasterStrip(expanded:$expanded).padding(.top,expanded ? 3 : (height-31)/2)
            }
            WordPreview(draft:s.chatDraft).foregroundStyle(colors.text)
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
                }.padding(.horizontal,13).background(Color.white,in:RoundedRectangle(cornerRadius:14)).padding(.horizontal,12).transition(.opacity)
            }
            if s.editKind != .chat {
                HStack {TrackChoice(id:$s.composeTrack);Spacer()
                    if s.editKind == .task {
                        IconKey("calendar",s.tr("日程","Plan"),15){s.showDay()}
                    }
                }.foregroundStyle(colors.text).tint(colors.text).padding(.horizontal,20)
            }
            ChatInput(draft:s.chatDraft,choose:$choose,typing:$typing)
        }
        .animation(.easeInOut(duration:0.21),value:expanded)
        .animation(.easeOut(duration:0.15),value:choose)
        .onChange(of:s.panel){_,v in if v != nil {typing = false;expanded = false}}
    }
}

private struct ChatInput:View {
    @Environment(\.chatColors) private var colors
    @EnvironmentObject var s:Store
    @ObservedObject var draft:ChatDraft
    @Binding var choose:Bool
    @FocusState.Binding var typing:Bool
    var body:some View {
        let empty = draft.text.clean.isEmpty
        return HStack(spacing:8) {
            Button {s.panel = .mail(.note)} label: {
                Glyph("envelope",16).frame(width:35,height:35).background(colors.control,in:Circle())
            }.accessibilityLabel(Kind.mail.title(s.en))
            HStack(spacing:8) {
                Button {choose.toggle()} label: {
                    HStack(spacing:4){Text(s.editKind.title(s.en)).font(.system(size:12.5,weight:.medium));Glyph("chevron.down",9,.medium)}
                        .fixedSize().frame(height:29)
                }
                Rectangle().fill(Color.rule).frame(width:1,height:14)
                TextField("",text:$draft.text,axis:.vertical).textFieldStyle(.plain).font(.system(size:14))
                    .lineLimit(1...3).focused($typing).onSubmit{s.send()}
                    .onChange(of:draft.text){_,text in if text.isEmpty && s.skipSyntax {s.skipSyntax=false}}
                Button {s.send();choose = false} label:{
                    Glyph("arrow.up",14,.semibold).frame(width:26,height:26)
                        .background(empty ? Color.fog:Color.ink,in:Circle()).foregroundStyle(empty ? Color.sub:.white)
                }.disabled(empty).accessibilityLabel(s.tr("发送","Send"))
            }.padding(.leading,12).padding(.trailing,5).padding(.vertical,4)
                .background(Color.white,in:RoundedRectangle(cornerRadius:18,style:.circular))
                .overlay(RoundedRectangle(cornerRadius:18,style:.circular).stroke(colors.plain ? Color(white:0.8):Color.clear,lineWidth:0.8).allowsHitTesting(false))
        }.padding(.horizontal,14).padding(.top,6).padding(.bottom,11)
    }
}
