import SwiftUI
import PhotosUI

struct Tray: View {
    @EnvironmentObject var s:Store
    let p:Panel
    @AppStorage(SpaceSelection.key) private var personalSpace = true
    @State private var confirmingSpace = false
    @State private var bodyText = ""
    @State private var person = ""
    @State private var incomingGift=false
    @State private var to:Kind = .note
    @State private var draw:UUID?
    @State private var custom = ""
    @State private var time = ""
    @State private var cost = ""
    @State private var limit = ""
    @State private var measureNote = ""
    @State private var elapsed = ""
    @State private var track:UUID?
    @State private var category=""
    @State private var when=Date()
    @State private var scheduled=true
    @State private var effort:Int?
    @State private var stage=0
    @State private var number=""
    @State private var unit=""
    @State private var publisher:String?
    @FocusState private var typing: Bool
    var title:String {
        switch p {
        case .screen(let dest):s.routeTitle(dest)
        case .appointment:s.tr("约见","Meetup")
        case .personAction(let what,_):what=="birthday" ? s.tr("生日","Birthday"):s.tr("礼物往来","Gifts")
        case .section(let room):room.serviceTitle(s.en)
        case .layout(let room):room?.serviceTitle(s.en) ?? s.tr("门户","Manage Tools")
        case .desk(let key),.entry(let key,_,_):Desk.named(key).title(s.en)
        case .person(let name):name
        case .viewer:s.tr("收藏","Collection")
        case .wall(let key): s.author(key)
        case .replyTo: s.tr("回复","Reply")
        case .capture: s.tr("聊天导入","Import")
        case .local: "Master"
        case .city: s.tr("天气城市","Weather city")
        case .account: s.tr("新账号","New account")
        case .tracks: s.tr("生活主线","Life tracks")
        case .track(let id): id == nil ? s.tr("新建主线","New track"):s.tr("主线","Track")
        case .rules: s.tr("规则","Rules")
        case .rule(let id): id == nil ? s.tr("新增规则","New rule"):s.tr("编辑规则","Edit rule")
        case .reset: s.tr("重新开始","Fresh start")
        case .batch: s.tr("脑内清空","Brain dump")
        case .quick: s.tr("十分钟","10 minutes")
        case .mix: s.tr("推荐与账号","Feed & accounts")
        case .voice(let key): s.author(key)
        case .plan: Kind.task.title(s.en)
        case .post(let id): s.item(id).map{s.author(s.resolved($0).actor)} ?? ""
        case .mail: Kind.mail.title(s.en)
        case .write(let k,_): k == .memory ? s.tr("新动态","Post"):k.title(s.en)
        case .cover: s.tr("封面","Cover")
        case .list(.expense):Kind.finance.serviceTitle(s.en)
        case .list(.measure),.list(.mood):Family.name("measure",s.en)
        case .list(let k): k == .task ? s.tr("总览","Overview"):k == .chat ? s.tr("收藏","Saved") : k.title(s.en)
        case .settings: s.tr("偏好","Preferences")
        case .pick: s.tr("替我决定","Pick one")
        case .knowledge: s.tr("知识库","Knowledge")
        case .erase: s.tr("清空所有数据","Erase all data")
        case .profile: s.tr("说明书","About me")
        case .split: s.tr("步骤","Steps")
        case .snooze: s.tr("稍后","Later")
        case .task(let id): s.item(id)?.file?.desk.isMedia==true ? s.tr("豆花","Douhua"):s.item(id)?.breathing != nil ? s.tr("哮喘","Asthma"):s.item(id)?.kind.title(s.en) ?? ""
        }
    }
    var ownHeader:Bool {
        if case .task(let id)=p{return s.item(id)?.file?.desk.isMedia==true}
        return p.hasToolAction
    }
    var body: some View {
        VStack(spacing:0) {
            if !ownHeader {
            HStack {
                if p.whole || !s.history.isEmpty {IconKey("chevron.left",s.tr("返回","Back"),14){s.back()}.padding(.leading,-12)}
                if p.whole {Spacer()}
                Text(title).lineLimit(1).font(.system(size:15,weight:.semibold))
                Spacer()
                if !p.whole || (!s.history.isEmpty && !p.hasToolAction) {IconKey("xmark",s.tr("关闭","Close"),14){s.panel=nil}}
                else {Color.clear.frame(width:40,height:40)}
            }.padding(.trailing,-11).padding(.top,8).padding(.bottom,6)
            }
            Group {
                switch p {
                case .screen(let dest):Screen(dest:dest)
                case .appointment(let id,let who,let stage):AppointmentEditor(store:s,id:id,name:who,initial:stage)
                case .personAction:writer
                case .section(.people):FriendHome()
                case .section(.finance),.list(.expense):LedgerHome()
                case .section(.wish):WishesHome()
                case .section(.things),.list(.location):ItemHome()
                case .list(.application):ApplicationsHome()
                case .list(.measure):MetricsHome()
                case .list(.mood):MetricsHome(start:3)
                case .list(.journal):DiaryHome()
                case .desk("decision"):DecisionHome()
                case .desk("trip"):TripHome()
                case .desk("letter"):LetterHome()
                case .desk("lesson"):LessonHome()
                case .desk("therapy"):CounselingHome()
                case .section(let k) where [.wish,.places,.clips].contains(k):CollectionIndex(room:k)
                case .list(.gift):Cabinet(room:.people,tool:Desk.named("gift"))
                case .section(let room):Cabinet(room:room)
                case .desk("profile"):Friends()
                case .desk("visit"):MeetupList()
                case .layout(let room):Arrange(room:room)
                case .desk("map"):CircleMap()
                case .desk(let key):Cabinet(room:Desk.named(key).room,tool:Desk.named(key))
                case .person(let name):PersonView(name:name)
                case .viewer(let id):if let m=s.item(id){SavedView(record:m)}
                case .entry("closet",nil,let seed):NewGarment(seed:seed)
                case .entry(let key,let id,let seed):RecordEditor(tool:Desk.named(key),original:s.item(id),prefill:seed,en:s.en)
                case .cover: CoverEditor(book:s.book)
                case .list(.task): DayPlan()
                case .list(let k) where [.expense,.meet,.birthday,.location,.application,.measure].contains(k): ToolList(kind:k)
                case .list(let k): list(k)
                case .wall(let key): Wall(key:key)
                case .replyTo(let id): ReplyBox(parent:id)
                case .capture: InboxCapture()
                case .local: LocalOptions()
                case .city: CityEditor()
                case .account: NewAccount()
                case .tracks: TrackList()
                case .track(let id):
                    if let track=s.track(id){TrackHome(track:track)}
                    else{TrackEditor(id:nil)}
                case .rules: RuleList()
                case .rule(let id): RuleEdit(original:s.rules.first(where:{$0.id==id}),en:s.en,track:s.parentTrack)
                case .quick: ShortList()
                case .reset: reset
                case .batch: batch
                case .mix: Mixer()
                case .voice(let key): VoiceEdit(key:key)
                case .plan: writer
                case .post(let id): post(id)
                case .mail: writer
                case .write: writer
                case .pick: picker
                case .snooze: snooze
                case .settings: settings
                case .knowledge: KnowledgeHome()
                case .erase: EraseHome()
                case .profile: PersonalGuide(book:s.book)
                case .task(let id):
                    if let m=s.item(id),m.breathing != nil {BreathingPage(initial:m.date)}
                    else if let m=s.item(id),m.checkInMood != nil {MindPage(original:m)}
                    else if let m=s.item(id),m.file?.desk.isMedia==true {MediaHome(initial:m)}
                    else if let m=s.item(id),let key=m.workspace,let w=s.toolByID(key){CustomEditor(tool:w,entry:m,seed:"")}
                    else if let m=s.item(id),let state=m.visitState {AppointmentEditor(store:s,id:id,name:m.person,initial:state)}
                    else if let m=s.item(id),let desk=m.desk {
                        if m.kind == .clips {SavedView(record:m)}
                        else {RecordEditor(tool:desk,original:m,prefill:nil,en:s.en)}
                    } else {detail(id)}
                case .split(let id): steps(id)
                }
            }
        }
        .environment(\.portalTitle,ownHeader ? title:"")
        .padding(.horizontal,p.whole ? 23:19).padding(.bottom,p.whole ? 12:22)
        .frame(maxWidth:.infinity,maxHeight:p.whole ? .infinity:nil,alignment:.top)
        .background(p.whole ? Color.white:Color.clear)
        .simultaneousGesture(DragGesture(minimumDistance:24).onEnded{v in
            if p.whole && v.startLocation.x<18 && v.translation.width>75 && abs(v.translation.height)<45 {s.back()}
        })
        .background(RoundedRectangle(cornerRadius:22,style:.continuous).fill(.white)
            .background(alignment:.bottom){ Color.white.frame(height:30).ignoresSafeArea() })
        .onAppear {
            if case .plan(let id,let c,let d,let from)=p {
                if s.quickSource != nil{bodyText=s.composeSeed;time=s.seedTime;s.composeSeed=""}
                to = .task;track=id;category=c ?? "";scheduled=d != nil;when=d ?? s.now
                if let original=s.item(from) {bodyText=String(original.display(s.en).prefix(while: {!"。！？\n".contains($0)}).prefix(52))}
            }
            if case .personAction(let type,let name)=p {
                if type=="birthday" {to = .birthday;bodyText=name}
                else {to = .gift;incomingGift=type=="in";person=name}
            }
            if case .mail(let k) = p {to = k}
            if case .write(let k,_) = p {to=k;if !s.composeSeed.isEmpty {bodyText=s.composeSeed;s.composeSeed=""};if k == .application {track=s.live.first{$0.icon=="briefcase"}?.id}}
            if case .task(let id) = p,let m = s.item(id) {
                incomingGift=m.incomingGift
                measureNote=m.reading?.note ?? "";elapsed=m.reading?.afterMinutes.map(String.init) ?? ""
                publisher=m.publisher;stage=m.stage ?? 0;number=m.temperature.map{String($0)} ?? m.measure ?? "";unit=m.unit ?? ""
                track=m.track;category=m.category ?? "";when=m.kind == .measure ? m.date:m.day ?? s.now;scheduled=m.day != nil;effort=m.effort;limit=m.taskBudget.map(money) ?? ""
                bodyText = m.display(s.en);time = m.time;person = m.cityName ?? m.person;cost = m.cents.map(money) ?? ""
            }
            if p == .pick { pickNext() }
        }
    }
    func row(_ symbol:String,_ text:String, _ tail:String="chevron.right", _ action:@escaping ()->Void) -> some View {
        Button(action:action){
            HStack(spacing:13){
                Glyph(symbol,16).frame(width:20);Text(text)
                Spacer()
                if !tail.isEmpty { Glyph(tail,tail == "chevron.right" ? 11:16) }
            }.frame(height:44)
        }
    }
    func field(_ hint:String,_ value:Binding<String>, lines:Int=1) -> some View {
        TextField(hint,text:value,axis:.vertical).textFieldStyle(.plain)
            .lineLimit(1...lines).padding(.horizontal,13).padding(.vertical,11)
            .background(Color.fog,in:RoundedRectangle(cornerRadius:13))
    }
    func accept(_ symbol:String="checkmark",enabled:Bool = true,_ action:@escaping ()->Void) -> some View {
        Button(action:action) {
            Glyph(symbol,16,.semibold).frame(width:42,height:42)
                .foregroundStyle(enabled ? Color.white:Color.sub)
                .background(enabled ? Color.ink:Color.fog,in:Circle())
        }.disabled(!enabled).accessibilityLabel(s.tr("确认","Confirm"))
    }
    var settings:some View {
        VStack(spacing:0){
            row("externaldrive", s.personal ? s.tr("个人空间","Personal space") : s.tr("示例空间","Demo space"), "arrow.left.arrow.right") {
                confirmingSpace = true
            }
            .confirmationDialog(s.tr("两个空间的记录分开保存。","Records stay in their own space."), isPresented:$confirmingSpace, titleVisibility:.visible) {
                Button(s.personal ? s.tr("切换到示例","Switch to demo") : s.tr("切换到个人空间","Switch to personal")) {
                    s.leaveSpace()
                    personalSpace = !s.personal
                }
                Button(s.tr("取消","Cancel"),role:.cancel) {}
            }
            row("hand.tap",s.tr("互动偏好","Interactions")){s.push(.screen(.preferences))}
            row("bubble.left","Master"){s.push(.local)}
            row("globe",s.tr("切换至英文","Switch to Chinese"),"arrow.left.arrow.right"){s.book.en.toggle();s.renewRules();s.panel=nil}
            row("slider.horizontal.3",s.tr("推荐与账号","Feed & accounts")){s.push(.mix)}
            row("bolt",s.tr("低电量","Low power"),s.book.quiet ? "checkmark.circle.fill":"circle"){s.book.quiet.toggle()}
            row("rectangle.compress.vertical",s.tr("收起待办","Compact tasks"),s.book.small ? "checkmark.circle.fill":"circle"){s.book.small.toggle()}
            if s.book.entries.contains(where:{$0.hidden}) {
                row("eye",s.tr("恢复隐藏动态","Restore hidden posts"),"arrow.uturn.left"){
                    var b=s.book
                    for i in b.entries.indices {b.entries[i].hidden=false}
                    s.book=b
                }
            }
        }
    }
    var snooze:some View {
        HStack(spacing:10) {
            ForEach([5,10,20,30],id:\.self){ t in
                Button {s.start(minutes:t,later:true);s.panel=nil} label: {
                    Text("+\(t) min").font(.system(size:13,weight:.medium)).frame(maxWidth:.infinity).frame(height:41)
                        .background(Color.fog,in:Capsule())
                }
            }
        }.padding(.vertical,10)
    }
    func list(_ k:Kind) -> some View {
        let entries = s.book.entries.reversed().filter{e in
            if k == .chat {return e.saved}
            if k == .mail {return e.byMail}
            return e.kind == k
        }
        return VStack(spacing:6){
            ScrollView {
                LazyVStack(spacing:0) {
                    ForEach(entries){ e in
                        if e.kind == .task { TaskRow(item:e) } else {EntryRow(item:e)}
                    }
                    if entries.isEmpty {EmptyMark()}
                }
            }.frame(maxHeight:.infinity)
            if k != .chat {
                IconKey(k == .focus ? "play.fill":"plus",k.title(s.en),17){
                    if k == .focus {s.tab=0;s.panel=nil;if s.book.session == nil{s.start(minutes:s.book.minutes)}}
                    else if k == .mail {s.panel = .mail(.note)}
                    else {s.push(.write(k,nil))}
                }
            }
        }
    }
    var price:Int? {
        let entry=cost.trimmingCharacters(in:.whitespaces)
        guard entry.range(of:"^[0-9]{1,9}([.,][0-9]{1,2})?$",options:.regularExpression) != nil,
              let amount=Double(entry.replacingOccurrences(of:",",with:".")) else {return nil}
        return Int((amount * 100).rounded())
    }
    var giftFields:some View {
        VStack(alignment:.leading,spacing:3){
            ToolModes(titles:s.en ? ["Given","Received"]:["送出","收到"],choice:Binding(get:{incomingGift ? 1:0},set:{incomingGift=$0==1}))
            PaperField(incomingGift ? s.tr("来自","From"):s.tr("送给","For"),$person)
            PaperField(s.tr("金额  ¥","Amount  ¥"),$cost)
            PaperRow(s.tr("日期","Date")){PaperDate(date:$when,timed:false)}
        }
    }
    var trimmed:String {bodyText.trimmingCharacters(in:.whitespacesAndNewlines)}
    private var mail:Bool {if case .mail = p {return true};return false}
    private var source:Item? {if case .write(_,let id) = p {return s.item(id)};if case .plan(_,_,_,let id)=p{return s.item(id)};return nil}
    var reset:some View {
        VStack(spacing:6) {
            ScrollView {
                ForEach(s.open){ m in TaskRow(item:m)}
                if s.open.isEmpty {EmptyMark()}
            }.frame(height:min(250,max(95,CGFloat(s.open.count)*44)))
            if !s.open.isEmpty {row("tray.and.arrow.down",s.tr("收起今天剩下的 \(s.open.count) 件","Shelve remaining \(s.open.count)"),""){s.shelve()}}
            if s.book.shelved != nil {row("arrow.uturn.backward",s.tr("撤销收起","Undo"),""){s.undoShelve()}}
        }
    }
    var batch:some View {
        let lines=bodyText.split(whereSeparator:\.isNewline).map{$0.trimmingCharacters(in:.whitespaces)}.filter{!$0.isEmpty}
        return VStack(spacing:10){
            TrackChoice(id:$track)
            field("",$bodyText,lines:9)
            HStack{
                Text("\(lines.count)").monospacedDigit()
                Spacer()
                Button(s.tr("备选","Later")){addLines(lines,true)}.disabled(lines.isEmpty)
                Spacer()
                Button(s.tr("今天","Today")){addLines(lines,false)}.disabled(lines.isEmpty)
            }.padding(10)
        }
    }
    func addLines(_ lines:[String],_ later:Bool){
        s.book.entries.append(contentsOf:lines.map{Item(kind:.task,text:$0,mine:true,track:track,unscheduled:later)})
        s.scope=later ? 1:0;s.planDate=s.now;s.panel = .list(.task)
    }
    @ViewBuilder func post(_ id:UUID)->some View {
        if let m=s.item(id),s.visible(m) {ThreadView(original:s.resolved(m))}
    }
    func valid(_ k:Kind)->Bool {
        if trimmed.isEmpty {return false}
        if k == .gift {return cost.isEmpty || price != nil}
        if k == .expense {return price != nil}
        if k == .outfit && !number.isEmpty {return Int(number) != nil}
        if k == .measure {
            if category=="after" && !elapsed.clean.isEmpty && !(1...1440).contains(Int(elapsed.clean) ?? 0){return false}
            return Double(number.replacingOccurrences(of:",",with:"."))?.isFinite == true
        }
        if [.meet,.location].contains(k) {return !person.trimmingCharacters(in:.whitespaces).isEmpty}
        if k == .task && !limit.clean.isEmpty && validPrice(limit)==nil {return false}
        if k == .task && scheduled && s.active(track) && !time.isEmpty {
            return time.range(of:"^([01]?[0-9]|2[0-3]):[0-5][0-9]$",options:.regularExpression) != nil
        }
        return true
    }
    func apply(_ m:inout Item) {
        m.track=track
        if [.gift,.meet,.location].contains(m.kind){m.person=person}
        if m.kind == .gift || m.kind == .expense {m.cents=price}
        if m.kind == .gift {m.received=incomingGift;m.date=when;m.person=s.canon(person)}
        if m.kind == .birthday {m.planned=when;m.text=s.canon(m.text)}
        if m.kind == .expense || m.kind == .measure {m.date=when}
        if m.kind == .measure {
            m.measure=number;m.unit=unit
            if m.numericMetric(0) || m.numericMetric(1) {
                m.category=m.numericMetric(0) ? nil:ReadingLexicon.category(category)
                var detail=m.reading ?? ReadingDetail()
                detail.note=measureNote.clean;detail.afterMinutes=m.category=="after" ? Int(elapsed.clean):nil
                detail.abbreviation=nil;detail.tentative=false;detail.suppliedTime=true
                m.reading=detail
                let t=Calendar.current.dateComponents([.hour,.minute],from:when)
                m.time=clockLabel(60*(t.hour ?? 0)+(t.minute ?? 0))
            }
        }
        if m.kind == .application {m.stage=stage}
        if m.kind == .outfit {m.cityName=person;m.temperature=Int(number)}
        if m.kind == .memory {m.publisher=publisher}
        if m.kind == .task {
            let set=scheduled && (s.active(track) || m.done)
            m.unscheduled = !set;m.planned=set ? when:nil;m.time=set ? time:""
            m.taskBudget=validPrice(limit)
            m.effort=effort;m.category=category.trimmingCharacters(in:.whitespacesAndNewlines)
        }
    }
    func saveMessage() {
        guard valid(to) else {return}
        if to == .task,let source,let task=s.tasks.first(where:{$0.link==source.id}) {
            s.panel = .task(task.id);return
        }
        var e = Item(kind:to,text:trimmed,mine:true,byMail:mail,link:source?.id)
        apply(&e);s.add(e)
        if !mail{s.didCommit(e,isNew:true)}
        if mail {s.panel = .list(.mail)}
        else {s.back()}
    }
    var dateInput:some View {
        DatePicker("",selection:$when,displayedComponents:.date).labelsHidden().datePickerStyle(.compact)
            .environment(\.locale,Locale(identifier:s.en ? "en_US":"zh_CN"))
    }
    var taskFields:some View {
        VStack(spacing:9){
            HStack {
                field(s.tr("分类","Category"),$category)
                Menu {
                    ForEach(Set(s.tasks.compactMap(\.category)).filter{!$0.isEmpty}.sorted(),id:\.self){c in
                        Button(s.category(c)){category=c}
                    }
                } label:{Glyph("number",13)}.menuStyle(.borderlessButton).frame(width:36)
                Menu {
                    Button(s.tr("不限","None")){effort=nil}
                    ForEach([5,10,15,25,45,60,90],id:\.self){n in Button("\(n) min"){effort=n}}
                } label:{Text(effort.map{"\($0) min"} ?? s.tr("预计","Length"))}.menuStyle(.borderlessButton).frame(width:82)
            }
            if case .task = p {PaperField(s.tr("预算  ¥","Budget  ¥"),$limit)}
            HStack(spacing:10) {
                Button {scheduled.toggle()} label:{
                    Glyph(scheduled ? "calendar":"tray",17).frame(width:32,height:38)
                }.accessibilityLabel(s.tr("安排日期或放入备选","Schedule or shelve"))
                if scheduled && s.active(track) {
                    dateInput
                    Spacer()
                    field("HH:mm",$time).frame(maxWidth:90)
                } else {Text(s.tr("备选","Later"));Spacer()}
            }
        }
    }
    @ViewBuilder func extra(_ k:Kind)->some View {
        switch k {
        case .outfit:
            HStack{field(s.tr("城市","City"),$person);field("°C",$number).frame(width:85)}
        case .measure:
            PaperField(s.tr("数值","Value"),$number)
            PaperField(s.tr("单位","Unit"),$unit)
            PaperRow(s.tr("测量时间","Measured")){PaperDate(date:$when)}
            if case .task(let id)=p,let row=s.item(id),row.numericMetric(0) || row.numericMetric(1) {
                if row.numericMetric(1) {
                    PaperRow(s.tr("时段","Context")){
                        Menu{
                            ForEach(["","before","after","fasting","bed"],id:\.self){v in
                                Button(v.isEmpty ? s.tr("未标注","General"):ReadingLexicon.phaseTitle(v,en:s.en)){category=v}
                            }
                        }label:{Text(category.isEmpty ? s.tr("未标注","General"):ReadingLexicon.phaseTitle(category,en:s.en))}
                            .menuStyle(.borderlessButton).fixedSize()
                    }
                    if ReadingLexicon.category(category)=="after" {PaperField(s.tr("餐后分钟","Minutes after"),$elapsed)}
                }
                PaperField(s.tr("备注","Note"),$measureNote)
            }
        case .application:
            ToolModes(titles:(0..<5).map{Item(kind:.application,text:"",stage:$0).stageName(s.en)},choice:$stage)
        case .gift:giftFields
        case .task:taskFields
        case .expense:HStack{dateInput;field("¥",$cost)}
        case .birthday:PaperRow(s.tr("生日","Birthday")){PaperDate(date:$when,timed:false)}
        case .meet:field(s.tr("和谁","With"),$person)
        case .location:field(s.tr("位置","Location"),$person)
        default:EmptyView()
        }
    }
    func hint(_ k:Kind)->String {
        switch k {
        case .application:return s.tr("机构或岗位","Company or role")
        case .measure:return s.tr("指标名称","Measure")
        case .gift:return s.tr("礼物","Gift")
        case .birthday:return s.tr("姓名","Name")
        case .expense:return s.tr("用途","Purchase")
        case .location:return s.tr("物品","Item")
        case .meet:return s.tr("下次见面","Next time")
        case .journal:return s.tr("写点什么","Write something")
        case .task:return s.tr("待办","Task")
        case .memory:return s.tr("在想什么","What’s on your mind?")
        case .note:return s.tr("随手记","Note")
        default:return ""
        }
    }
    @ViewBuilder func identity(_ k:Kind)->some View {
        HStack {
            TrackChoice(id:$track,inbox:k == .memory)
            if k == .memory && !(s.book.accounts ?? []).isEmpty {
                Menu {
                    Button(s.tr("默认","Default")){publisher=nil}
                    ForEach(s.book.accounts ?? [],id:\.self){key in Button(s.author(key)){publisher=key}}
                } label:{Text(publisher.map{s.author($0)} ?? s.tr("身份","Post as")).lineLimit(1)}.menuStyle(.borderlessButton).frame(maxWidth:117)
            }
        }
    }
    @ViewBuilder func titleField(_ k:Kind)->some View{
        if [.journal,.memory,.note,.chat].contains(k){
            TextField(hint(k),text:$bodyText,axis:.vertical).textFieldStyle(.plain).font(.system(size:16)).lineSpacing(6)
                .lineLimit(5...12).frame(maxWidth:.infinity,alignment:.leading)
                .focused($typing).accessibilityLabel(k.title(s.en)).padding(.vertical,12)
        }else{
            PaperTitle(hint:hint(k),text:$bodyText).focused($typing)
        }
    }
    var writer:some View {
        VStack(alignment:.leading,spacing:9){
            if mail {
                ScrollView(.horizontal,showsIndicators:false){
                    HStack(spacing:7) {
                        ForEach([Kind.task,.note,.gift,.journal,.memory,.meet,.location,.expense,.birthday,.application,.measure],id:\.self){ k in
                            Button {to = k} label:{
                                VStack(spacing:5) {
                                    Glyph(k.icon,16)
                                    Text(k.title(s.en)).font(.system(size:11))
                                }.frame(width:68,height:50)
                                    .foregroundStyle(k == to ? Color.white:Color.ink)
                                    .background(k == to ? Color.ink:Color.fog,in:RoundedRectangle(cornerRadius:12))
                            }
                        }
                    }
                }.frame(height:51)
            }
            ScrollView{
            VStack(alignment:.leading,spacing:5){
            if let source {Text(source.display(s.en)).foregroundStyle(Color.sub).font(.system(size:13)).lineLimit(2)}
            titleField(to)
            extra(to)
            }
            }.frame(maxHeight:.infinity)
            HStack {
                if !mail{identity(to)}
                if mail {IconKey("tray",s.tr("已投递","Sent")){s.panel = .list(.mail)}}
                Spacer()
                accept(mail ? "paperplane":"checkmark",enabled:valid(to)){saveMessage()}
            }
        }
    }
    @ViewBuilder func detail(_ id:UUID) -> some View {
        if let m=s.item(id) {
            if m.special != nil || m.kind == .boundary {post(id)}
            else {
                VStack(spacing:8) {
                    ScrollView{
                    VStack(alignment:.leading,spacing:4){
                    if let src=s.item(m.link){
                        Button {s.push(.post(src.id))} label:{
                            HStack {Glyph("link",12);Text(src.display(s.en)).lineLimit(1);Spacer()}.font(.system(size:12)).foregroundStyle(Color.sub)
                        }
                    }
                    titleField(m.kind)
                    extra(m.kind)
                    if m.kind != .chat {identity(m.kind).padding(.top,20)}
                    if m.kind == .task {
                        row("checklist",s.tr("步骤","Steps")){if valid(m.kind){persist(m);s.push(.split(id))}}
                    }
                    }
                    }.frame(maxHeight:.infinity)
                    HStack {
                        if m.kind == .task {
                            IconKey(m.done ? "checkmark.circle.fill":"circle",s.tr("完成","Done")){persist(m);s.toggle(id);s.back()}.disabled(!valid(m.kind))
                        } else {
                            IconKey("checkmark.circle",Kind.task.title(s.en)){s.push(.plan(s.active(m.track) ? m.track:nil,nil,s.now,m.id))}
                        }
                        IconKey(m.saved ? "bookmark.fill":"bookmark",s.tr("收藏","Save")){s.update(id){$0.saved.toggle()}}
                        Spacer()
                        accept(enabled:valid(m.kind)){persist(m);s.back()}
                    }
                }
            }
        }
    }
    func persist(_ m:Item) {
        var changed=m
        if trimmed != m.display(s.en) { changed.text=trimmed;changed.english=nil }
        apply(&changed)
        s.update(m.id){$0=changed}
        if m.kind == .task && s.book.session?.task==m.id && !s.open.contains(where:{$0.id==m.id}) {s.cancel()}
    }
    func steps(_ id:UUID) -> some View {
        let values = s.book.stepIDs[id] ?? (s.item(id)?.english == "Edit résumé" ? (s.en ? ["Pick one experience","Rewrite the first line","Check dates"] : ["选一段经历","改第一句话","检查日期"]):[])
        return VStack(spacing:9) {
            if let t = s.item(id) {Text(t.display(s.en)).frame(maxWidth:.infinity,alignment:.leading)}
            ScrollView {
                VStack(spacing:1) {
                    ForEach(Array(values.enumerated()),id:\.offset){ i, step in
                        let checked = step.hasPrefix("✓ ")
                        Button {
                            var copy = values
                            copy[i] = checked ? String(step.dropFirst(2)) : "✓ "+step
                            s.book.stepIDs[id] = copy
                        } label:{
                            HStack {
                                Glyph(checked ? "checkmark.circle.fill":"circle",15)
                                Text(checked ? String(step.dropFirst(2)):step).strikethrough(checked)
                                Spacer()
                            }.frame(minHeight:34)
                        }
                    }
                }
            }.frame(height:min(180, CGFloat(values.count)*38))
            HStack {
                field("",$custom)
                accept("plus",enabled:!custom.trimmingCharacters(in:.whitespaces).isEmpty) {
                    s.book.stepIDs[id] = values + [custom];custom=""
                }
            }
        }
    }
    var options:[Item] {s.open+s.book.entries.filter{m in m.kind == .note && s.active(m.track) && !s.tasks.contains(where:{$0.link==m.id})}}
    func pickNext(){let pool = options.filter{$0.id != draw};draw = (pool.randomElement() ?? options.first)?.id}
    var picker:some View {
        VStack(spacing:14) {
            if let item = s.item(draw) {
                Text(item.display(s.en)).font(.system(size:17,weight:.medium)).multilineTextAlignment(.center).padding(.vertical,24)
                HStack(spacing:42) {
                    IconKey("dice",s.tr("再抽","Again")){pickNext()}
                    accept {
                        if item.kind == .task { s.selected=item.id }
                        else if let old = s.open.first(where:{$0.link == item.id}) {s.selected=old.id}
                        else {s.add(Item(kind:.task,text:item.text,english:item.english,link:item.id,track:item.track))}
                        s.panel=nil;s.tab=0
                    }
                }
            } else { EmptyMark() }
        }
    }
}

struct CoverEditor:View {
    @EnvironmentObject var s:Store
    @State private var draft:CoverStyle
    @State private var photo:Data?
    @State private var usePhoto:Bool
    @State private var picked:PhotosPickerItem?
    @State private var selected:UUID?
    @State private var characters=""
    @State private var loading=false
    @FocusState private var typing:Bool
    private let quick=["🍒","🎧","🌙","🐈‍⬛","🪐","🍊","🫧","🦋","🪼","🪩","🥐","🌷","🍀","🧃","🎀","🐚"]
    init(book:Book) {
        _draft=State(initialValue:book.design)
        _photo=State(initialValue:book.photo)
        _usePhoto=State(initialValue:book.cover==3 && book.photo != nil)
    }
    var stickerArea:some View {
        GeometryReader{geo in
            ZStack{
                CoverBackground(tint:draft.tint,photo:usePhoto ? photo:nil)
                    .contentShape(Rectangle()).onTapGesture{selected=nil;typing=false}
                ForEach($draft.stickers){$mark in
                    StickerMark(mark:mark,selected:mark.id==selected)
                        .contentShape(Rectangle()).onTapGesture{selected=mark.id;typing=false}
                        .gesture(DragGesture(minimumDistance:2,coordinateSpace:.named("poster")).onChanged{v in
                            selected=mark.id
                            mark.move(to:v.location,in:geo.size)
                        })
                        .position(mark.point(in:geo.size))
                }
                MasterStrip(expanded:.constant(false)).allowsHitTesting(false)
            }.coordinateSpace(name:"poster")
        }.frame(height:98)
    }
    var preview:some View {
        let palette=ChatPalette(tint:draft.tint)
        return VStack(spacing:0) {
            stickerArea
            if !typing {
                VStack(spacing:7) {
                    Bubble(entry:Item(kind:.chat,text:"早呀",english:"Morning!",mine:true))
                    Bubble(entry:Item(kind:.chat,text:"早，睡得怎么样？",english:"Morning! How did you sleep?"))
                }.padding(.horizontal,16).padding(.bottom,14)
                    .environment(\.chatColors,palette).allowsHitTesting(false).accessibilityHidden(true)
            }
        }.background(palette.page).clipShape(RoundedRectangle(cornerRadius:16))
            .overlay(RoundedRectangle(cornerRadius:16).strokeBorder(palette.plain ? Color.rule:Color.clear,lineWidth:0.6).allowsHitTesting(false))
    }
    var colors:some View{
        HStack(spacing:0){
            ForEach(CoverStyle.options,id:\.self){n in
                Button {draft.tint=n;usePhoto=false}label:{
                    Circle().fill(CoverStyle.color(n)).frame(width:28,height:28)
                        .overlay(Circle().strokeBorder(Color.black.opacity(0.10),lineWidth:0.7))
                        .overlay{if !usePhoto && draft.tint==n {Glyph("checkmark",13,.semibold).foregroundStyle(n==0x24252a ? .white:Color.ink)}}
                        .frame(maxWidth:.infinity,minHeight:42)
                }.accessibilityLabel("#"+String(n,radix:16))
            }
            ColorPicker(s.tr("自选颜色","Color"),selection:Binding(get:{CoverStyle.color(draft.tint)},set:{draft.tint=CoverStyle.code($0);usePhoto=false}),supportsOpacity:false)
                .labelsHidden()
                #if os(macOS)
                .controlSize(.small).fixedSize().padding(.leading,3)
                #else
                .frame(width:33)
                #endif
        }
    }
    var stickers:some View{
        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:0),count:8),spacing:6) {
            ForEach(quick,id:\.self){emoji in
                Button{selected=draft.append(emoji)}label:{
                    Text(emoji).font(.system(size:24)).frame(maxWidth:.infinity,minHeight:41)
                }
            }
        }
    }
    var body:some View{
        VStack(spacing:4) {
            preview.padding(.top,6)
            HStack(spacing:9){
                if let index=draft.stickers.firstIndex(where:{$0.id==selected}){
                    Glyph("textformat.size",14)
                    let id=draft.stickers[index].id
                    Slider(value:Binding(get:{draft.stickers.first(where:{$0.id==id})?.size ?? 32},set:{value in
                        if let i=draft.stickers.firstIndex(where:{$0.id==id}){draft.stickers[i].size=value}
                    }),in:18...52,step:2)
                        .accessibilityLabel(s.tr("大小","Size"))
                    IconKey("rotate.right",s.tr("旋转","Rotate"),16){
                        draft.stickers[index].angle=(draft.stickers[index].angle+15).truncatingRemainder(dividingBy:360)
                    }
                    IconKey("trash",s.tr("移除贴纸","Delete sticker"),16){
                        selected=nil;draft.stickers.remove(at:index)
                    }
                } else {
                    Spacer()
                    if !draft.stickers.isEmpty {
                        IconKey("arrow.uturn.backward",s.tr("移除最后一枚","Remove last")){_ = draft.stickers.popLast()}
                    }
                }
            }.frame(height:46)
            ScrollView {
                VStack(alignment:.leading,spacing:14) {
                    colors
                    HStack(spacing:12){
                        let photoTitle=s.tr("照片","Photo")
                        PhotosPicker(selection:$picked,matching:.images){
                            Label(photoTitle,systemImage:"photo").font(.system(size:13.5))
                        }
                        if loading {ProgressView().controlSize(.small)}
                        Spacer()
                        if photo != nil{
                            Button{usePhoto.toggle()}label:{Glyph(usePhoto ? "checkmark.circle.fill":"circle",19).frame(width:35,height:40)}
                                .accessibilityLabel(s.tr("使用照片","Use photo"))
                            IconKey("trash",s.tr("移除照片","Remove photo"),15){usePhoto=false;photo=nil;picked=nil}
                        }
                    }.frame(minHeight:44)
                    stickers.padding(.top,6)
                    HStack(spacing:10){
                        Glyph("face.smiling",16)
                        TextField(s.tr("其他表情","More emoji"),text:$characters).textFieldStyle(.plain).focused($typing).onSubmit{insert()}
                        IconKey("plus",s.tr("添加","Add"),15){insert()}.disabled(CoverStyle.emoji(characters).isEmpty)
                    }.padding(.leading,14).background(Color.fog,in:Capsule())
                }
            }
            HStack{
                IconKey("arrow.counterclockwise",s.tr("留白","Plain"),16){draft=CoverStyle();usePhoto=false;selected=nil}
                Spacer()
                PaperCheck(ready:!loading){
                    var book=s.book
                    book.canvas=draft;book.photo=photo
                    book.cover=usePhoto ? 3:(draft==CoverStyle() ? 0:4)
                    s.book=book;s.back()
                }
            }
        }.task(id:picked){
            guard let picked else{loading=false;return}
            loading=true
            do {
                let original=try await picked.loadTransferable(type:Data.self)
                guard !Task.isCancelled else{return}
                if let original,let jpg=LocalFiles.jpeg(original){
                    photo=jpg;usePhoto=true
                }else{s.error=s.tr("无法读取照片","Couldn’t open this photo")}
            }catch{if !Task.isCancelled {s.error=error.localizedDescription}}
            if !Task.isCancelled {loading=false}
        }
    }
    func insert(){
        for symbol in CoverStyle.emoji(characters).prefix(12){selected=draft.append(symbol)}
        characters="";typing=false
    }
}
