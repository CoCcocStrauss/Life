import SwiftUI

struct TrackList:View {
    @EnvironmentObject var s:Store
    var body:some View {
        VStack(spacing:4) {
            ScrollView {
                VStack(spacing:0){
                    ForEach(s.tracks){ t in
                        Button {s.push(.track(t.id))} label:{
                            HStack(spacing:13){
                                Glyph(t.icon,17).frame(width:24)
                                Text(t.title(s.en)).lineLimit(1)
                                Spacer()
                                Text(t.pace.label(s.en)).font(.system(size:12)).foregroundStyle(Color.sub)
                                Glyph("chevron.right",11)
                            }.frame(height:51)
                        }
                        Divider()
                    }
                }
            }.frame(maxHeight:.infinity)
            IconKey("plus",s.tr("新增","Add")){s.push(.track(nil))}
        }
    }
}
struct TrackEditor:View {
    @EnvironmentObject var s:Store
    let id:UUID?
    @State private var draft=Track()
    @State private var title=""
    @State private var confirm=false
    private let icons=["briefcase","graduationcap","person.2","camera","flag","heart","leaf","house","book","airplane","fork.knife","music.note","moon","sparkles","pencil"]
    var existing:Track? {s.track(id)}
    var body:some View {
        VStack(alignment:.leading,spacing:14){
            HStack {
                Menu {
                    ForEach(icons,id:\.self){x in Button {draft.icon=x} label:{Image(systemName:x)}}
                } label:{Glyph(draft.icon,19).frame(width:34,height:35)}.menuStyle(.borderlessButton).frame(width:54)
                TextField(s.tr("主线名称","Track name"),text:$title).lifeField()
            }
            HStack(spacing:6) {
                ForEach(Pace.allCases.filter{p in
                    if id == nil {return !p.inactive}
                    if existing?.pace == .closed {return p != .rest}
                    return true
                }){ p in
                    Button {draft.pace=p} label:{
                        Text(p.label(s.en)).font(.system(size:12,weight:.medium)).lineLimit(1).minimumScaleFactor(0.72)
                            .frame(maxWidth:.infinity,minHeight:33).foregroundStyle(p==draft.pace ? Color.white:Color.ink)
                            .background(p==draft.pace ? Color.ink:Color.fog,in:Capsule())
                    }
                }
            }
            Spacer()
            HStack{
                Spacer()
                Button {if draft.pace.inactive && existing?.pace != draft.pace {confirm=true} else {commit()}} label:{
                    Glyph("checkmark",16,.semibold).frame(width:42,height:42).background(Color.ink,in:Circle()).foregroundStyle(.white)
                }.disabled(title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty).accessibilityLabel(s.tr("保存","Save"))
            }
        }.onAppear {
            if let t=existing {draft=t;title=t.title(s.en)}
        }.confirmationDialog(draft.pace == .closed ? s.tr("收起未完成的安排，发布毕业动态？","Shelve open tasks and post a farewell?"):s.tr("未完成的安排将移入备选","Move open plans to Later?"),isPresented:$confirm,titleVisibility:.visible){
            Button(draft.pace.label(s.en)){commit()}
            Button(s.tr("取消","Cancel"),role:.cancel){}
        }
    }
    func commit(){
        if title != draft.title(s.en) {draft.name=title.trimmingCharacters(in:.whitespacesAndNewlines);draft.alt=nil}
        s.saveTrack(draft,voice:s.voice(draft.id.uuidString))
        if id == nil {s.panel = .track(draft.id)}else{s.back()}
    }
}

extension View {
    func lifeField()->some View {
        textFieldStyle(.plain).padding(.horizontal,12).padding(.vertical,11).background(Color.fog,in:RoundedRectangle(cornerRadius:12))
    }
}
struct VoiceForm:View {
    @EnvironmentObject var s:Store
    @Binding var voice:Voice
    var placeholder:String
    var body:some View {
        VStack(spacing:10) {
            TextField(placeholder,text:$voice.alias).lifeField()
            HStack(spacing:12){
                Button {voice.followed.toggle()} label:{
                    Label(voice.followed ? s.tr("已关注","Following"):s.tr("关注","Follow"),systemImage:voice.followed ? "person.crop.circle.badge.checkmark":"person.badge.plus")
                }
                Button {voice.muted.toggle()} label:{
                    Label(voice.muted ? s.tr("已静音","Muted"):s.tr("静音","Mute"),systemImage:voice.muted ? "speaker.slash.fill":"speaker")
                }
                Spacer()
                Menu {
                    Button(s.tr("不限","Any")){voice.favorite=nil}
                    ForEach(Kind.allCases.filter{$0 != .mail}){k in Button(k.title(s.en)){voice.favorite=k}}
                } label:{Text(voice.favorite?.title(s.en) ?? s.tr("偏好内容","Prefer"))}
                    .menuStyle(.borderlessButton).frame(maxWidth:100)
            }.frame(minHeight:36).font(.system(size:12))
        }
    }
}
struct TrackField:View{
    @EnvironmentObject var s:Store
    @Binding var value:UUID?
    var body:some View {
        PaperRow(s.tr("主线","Track")) {
            Menu {
                Button(s.tr("无","None")){value=nil}
                ForEach(s.tracks.filter{!$0.pace.inactive || $0.id==value}){t in
                    Button{value=t.id}label:{Label(t.title(s.en),systemImage:t.icon)}
                }
            }label:{
                HStack(spacing:7){
                    if let track=s.track(value) {
                        Glyph(track.icon,13)
                        Text(track.title(s.en)).lineLimit(1)
                        if track.pace.inactive {Glyph("pause.fill",11)}
                    }else{Text(s.tr("无","None"))}
                }
            }.menuStyle(.borderlessButton).fixedSize(horizontal:false,vertical:true).frame(maxWidth:210,alignment:.leading)
        }
    }
}
struct RuleList:View {
    @EnvironmentObject var s:Store
    var body:some View {
        VStack(spacing:6){
            ScrollView{
                VStack(spacing:0) {
                    ForEach(s.rules){ r in
                        HStack(spacing:12){
                            Button {s.push(.rule(r.id))} label:{
                                HStack(spacing:12){
                                    Glyph(r.icon,17).frame(width:21)
                                    VStack(alignment:.leading,spacing:4){
                                        Text(r.title(s.en)).lineLimit(1)
                                        HStack(spacing:7) {
                                            Text(r.cadence(s.en))
                                            if let t=s.track(r.track) {
                                                Glyph(t.pace.inactive ? "pause.fill":t.icon,10)
                                                Text(t.title(s.en))
                                            }
                                        }.lineLimit(1).font(.system(size:11.5)).foregroundStyle(Color.sub)
                                    }
                                    Spacer()
                                    Text(clockLabel(r.minute)).monospacedDigit()
                                }.frame(height:63).contentShape(Rectangle())
                            }
                            Toggle("",isOn:Binding(get:{r.enabled},set:{v in var b=r;b.enabled=v;b.later=nil;if b.notify==nil && v{b.notify=false};s.saveRule(b)}))
                                .toggleStyle(.switch).labelsHidden().accessibilityLabel(r.title(s.en))
                        }
                    }
                }
            }.frame(height:min(330,CGFloat(s.rules.count)*63))
            HStack {
                Button{s.push(.screen(.dayTypes))}label:{Label(s.tr("调休与假期","Workdays and holidays"),systemImage:"calendar").font(.system(size:13))}
                Spacer()
                IconKey("plus",s.tr("新增规则","New rule")){s.push(.rule(nil))}
            }
        }
    }
}
struct RuleEdit:View {
    @EnvironmentObject var s:Store
    let original:Boundary?
    @State private var draft:Boundary
    @State private var time:Date
    @State private var title:String
    @State private var deleting=false
    init(original:Boundary?,en:Bool,track:UUID?=nil){
        self.original=original
        let rule=original ?? Boundary(name:"",icon:"bell",minute:540,enabled:true,track:track,notify:false)
        var editable=rule
        if !rule.enabled && rule.notify==nil {editable.notify=false}
        _draft=State(initialValue:editable)
        _title=State(initialValue:rule.title(en))
        _time=State(initialValue:Calendar.current.date(bySettingHour:rule.minute/60,minute:rule.minute%60,second:0,of:Date()) ?? Date())
    }
    var body:some View {
        VStack(spacing:0) {
            ScrollView {
                VStack(alignment:.leading,spacing:7) {
                    HStack(spacing:10){
                        Menu{
                            ForEach(["bell","sunrise","moon","door.left.hand.open","play","stop","book","drop","figure.walk","cup.and.saucer","bed.double","leaf"],id:\.self){icon in
                                Button{draft.icon=icon}label:{Image(systemName:icon)}
                            }
                        }label:{Glyph(draft.icon,18)}.menuStyle(.borderlessButton).frame(width:39)
                        PaperTitle(hint:s.tr("提醒我做什么","Remind me to"),text:$title)
                    }.padding(.vertical,6)
                    PaperRow(s.tr("时间","Time")){
                        DatePicker("",selection:$time,displayedComponents:.hourAndMinute).labelsHidden().datePickerStyle(.compact)
                        Spacer()
                        Toggle("",isOn:$draft.enabled).toggleStyle(.switch).labelsHidden().accessibilityLabel(s.tr("启用","Enabled"))
                    }
                    HStack(spacing:8){
                        preset(Boundary.daily,s.tr("每天","Daily"))
                        preset(Boundary.work,s.tr("工作日","Workdays"))
                        preset(Boundary.rest,s.tr("休息日","Days off"))
                    }.padding(.top,17)
                    HStack(spacing:0){
                        ForEach(Boundary.order,id:\.self){n in
                            let isOn=draft.days.contains(n)
                            Button{
                                var days=draft.days
                                if !days.insert(n).inserted{days.remove(n)}
                                draft.weekdays=days
                            }label:{
                                Text(Boundary.labels(s.en)[n-1]).font(.system(size:12.5,weight:.medium)).frame(width:35,height:35)
                                    .foregroundStyle(isOn ? Color.white:Color.ink).background(isOn ? Color.ink:Color.fog,in:Circle())
                                    .frame(maxWidth:.infinity,minHeight:44)
                            }.accessibilityAddTraits(isOn ? .isSelected:[])
                        }
                    }.padding(.bottom,18)
                    TrackField(value:$draft.track)
                    PaperRow(s.tr("提醒","Remind in")){
                        HStack{Glyph("bubble.left",14);Text("Master")}
                    }
                    #if os(iOS)
                    Toggle(s.tr("同时发送系统通知","Also send notifications"),isOn:Binding(get:{draft.notify != false},set:{draft.notify=$0})).toggleStyle(PaperToggle())
                    #endif
                }
            }
            HStack{
                if original != nil {IconKey("trash",s.tr("删除","Delete"),16){deleting=true}}
                Spacer()
                PaperCheck(ready:!title.clean.isEmpty && !draft.days.isEmpty){
                    if title.clean != draft.title(s.en){draft.name=title.clean;draft.alt=nil}
                    let parts=Calendar.current.dateComponents([.hour,.minute],from:time)
                    draft.minute=(parts.hour ?? 0)*60+(parts.minute ?? 0)
                    draft.later=nil;s.saveRule(draft);s.back()
                }
            }
        }.confirmationDialog(s.tr("删除这条规则？历史记录会保留。","Delete this rule and keep its history?"),isPresented:$deleting,titleVisibility:.visible){
            Button(s.tr("删除","Delete"),role:.destructive){s.removeRule(draft.id);s.back()}
            Button(s.tr("取消","Cancel"),role:.cancel){}
        }
    }
    func preset(_ days:Set<Int>,_ label:String)->some View{
        Button{draft.weekdays=days}label:{
            Text(label).font(.system(size:13,weight:draft.days==days ? .semibold:.regular))
                .foregroundStyle(draft.days==days ? Color.ink:Color.sub)
                .frame(maxWidth:.infinity,minHeight:37).background(draft.days==days ? Color.fog:Color.clear,in:Capsule())
        }
    }
}
struct WorkdayEditor:View {
    @EnvironmentObject var s:Store
    @State var date=dayStart(Date())
    var today:Date {dayStart(s.now)}
    var start:Date {Calendar.current.dateInterval(of:.month,for:date)?.start ?? date}
    func move(_ direction:Int){
        if let next=Calendar.current.date(byAdding:.month,value:direction,to:start){date=max(today,next)}
    }
    var body:some View{
        ScrollView {
            VStack(alignment:.leading,spacing:12){
                HStack(spacing:0){
                    Button{date=today}label:{
                        Text(date.formatted(.dateTime.year().month(.wide).locale(Locale(identifier:s.en ? "en_US":"zh_CN"))))
                            .font(.system(size:16,weight:.semibold))
                    }
                    Spacer()
                    IconKey("chevron.left",s.tr("上个月","Previous month"),14){move(-1)}
                        .disabled(start<=today).opacity(start<=today ? 0.25:1)
                    IconKey("chevron.right",s.tr("下个月","Next month"),14){move(1)}
                }
                MonthGrid(date:date,minimum:today,detail:{day in
                    guard let work=s.studio.workdays?[ymd(day)] else{return ""}
                    return work ? s.tr("上班","Workday"):s.tr("休息","Day off")
                },select:{date=$0}){day in
                    if let work=s.studio.workdays?[ymd(day)] {
                        Circle().strokeBorder(Color.ink,lineWidth:1).background(work ? Color.ink:Color.clear,in:Circle()).frame(width:5,height:5)
                    }
                }
                ModeRow(titles:s.en ? ["Standard","Workday","Day off"]:["默认","上班","休息"],selection:Binding(get:{
                    s.studio.workdays?[ymd(date)].map{$0 ? 1:2} ?? 0
                },set:{i in s.setWorkday(date,i==0 ? nil:i==1)}))
                ForEach((s.studio.workdays ?? [:]).keys.sorted().filter{$0>=ymd(s.now)},id:\.self){key in
                    if let day=parseYMD(key) {
                        HStack{
                            Button{date=day}label:{Text(key).monospacedDigit().fontWeight(sameDay(date,day) ? .semibold:.regular)}
                            Spacer()
                            Text(s.studio.workdays?[key]==true ? s.tr("上班","Workday"):s.tr("休息","Day off"))
                            IconKey("xmark",s.tr("恢复默认","Reset"),12){s.setWorkday(day,nil)}
                        }.font(.system(size:13))
                    }
                }
            }
        }
    }
}

extension Store {
    func browseTrack(_ id:UUID, tasksOnly:Bool) {
        openAtlas()
        atlasMode=1
        atlasScope=AtlasScope(track:id)
        if tasksOnly {table=scoped(Extraction(.task))}
    }
    var parentTrack:UUID? {
        if case .track(let id)=history.last {return id}
        return nil
    }
}
struct TrackHome:View{
    @EnvironmentObject var s:Store
    let track:Track
    var id:UUID{track.id}
    var body:some View{
        ScrollView{
            VStack(alignment:.leading,spacing:0){
                HStack(spacing:14){
                    Glyph(track.icon,21).frame(width:46,height:46).background(Color.fog,in:Circle())
                    VStack(alignment:.leading,spacing:5){
                        Text(track.title(s.en)).font(.system(size:20,weight:.semibold))
                        Text(track.pace.label(s.en)).font(.system(size:12.5)).foregroundStyle(Color.sub)
                    }
                    Spacer()
                    IconKey("pencil",s.tr("编辑","Edit")){s.push(.screen(.editTrack(id)))}
                }.padding(.vertical,20)
                let tasks=s.tasks.filter{$0.track==id}
                Line5(icon:"checkmark.circle",text:s.tr("待办","Tasks"),value:"\(tasks.filter(\.done).count) / \(tasks.count)"){s.browseTrack(id,tasksOnly:true)}
                Line5(icon:"calendar",text:"Atlas",value:s.tr("全部记录","All records")){s.browseTrack(id,tasksOnly:false)}
                Line5(icon:"bubble.left.and.bubble.right",text:s.tr("动态","Feed"),value:s.author(id.uuidString)){s.push(.wall(id.uuidString))}
                if !track.pace.inactive{
                    HStack(spacing:10){
                        Text(s.tr("关联","Connections")).font(.system(size:14.5,weight:.semibold))
                        Spacer()
                        Menu{
                            Button(s.tr("新增待办","New task")){s.push(.plan(id,nil,s.now,nil))}
                            Button(s.tr("新增规则","New rule")){s.push(.rule(nil))}
                            if s.studio.plan.track == nil || s.studio.plan.track==id {
                                Button(s.studio.plan.track==id ? s.tr("解除健康计划","Unlink health plan"):s.tr("关联健康计划","Link health plan")){
                                    let attached=s.studio.plan.track==id
                                    s.studio.plan.track=attached ? nil:id
                                }
                            }
                            if s.studio.moneyPlan?.track == nil || s.studio.moneyPlan?.track==id {
                                Button(s.studio.moneyPlan?.track==id ? s.tr("解除财务计划","Unlink money plan"):s.tr("关联财务计划","Link money plan")){
                                    if s.studio.moneyPlan == nil {s.push(.screen(.moneyPlan))}
                                    else{
                                        let attached=s.studio.moneyPlan?.track==id
                                        s.studio.moneyPlan?.track=attached ? nil:id
                                    }
                                }
                            }
                            ForEach(s.studio.tools.filter{$0.track==nil || $0.track==id}){tool in
                                Button((tool.track==nil ? s.tr("关联 ","Link "):s.tr("解除 ","Unlink "))+tool.name){
                                    var changed=tool
                                    changed.track=tool.track==nil ? id:nil
                                    s.putTool(changed)
                                }
                            }
                        }label:{Glyph("plus",16).frame(width:35,height:40)}.menuStyle(.borderlessButton).fixedSize()
                    }.padding(.top,22)
                }
                if s.studio.plan.track==id {Line5(icon:"heart",text:s.tr("健康管理","Health plan")){s.push(.screen(.health))}}
                if s.studio.moneyPlan?.track==id {Line5(icon:"creditcard",text:s.tr("财务计划","Money plan")){s.push(.screen(.moneyPlan))}}
                ForEach(s.rules.filter{$0.track==id}){r in
                    Line5(icon:"bell",text:r.title(s.en),value:clockLabel(r.minute)){s.push(.rule(r.id))}
                }
                ForEach(s.studio.tools.filter{$0.track==id}){tool in
                    Line5(icon:"rectangle.3.group",text:tool.name,value:String(s.rowsFor(tool.id).count)){s.push(.screen(.custom(tool.id)))}
                }
                ForEach(tasks.filter{!$0.done}.prefix(4)){task in TaskRow(item:task)}
            }
        }
    }
}
