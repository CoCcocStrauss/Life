import SwiftUI

enum VisitState:Int,CaseIterable {
    case idea,date,met
    func label(_ en:Bool)->String {
        (en ? ["Someday","Planned","Met"]:["想见","已约","见过"])[rawValue]
    }
}
extension Item {
    // One event, shared by every attendee. Older single-person rows need no migration.
    var attendees:[String] {
        var seen=Set<String>()
        return ([person]+(file?.additionalGuests ?? [])).map(\.clean).filter{!$0.isEmpty && seen.insert($0.folded).inserted}
    }
    var attendeeLabel:String {attendees.joined(separator:"、")}
    func hasPerson(_ key:String)->Bool {
        person.folded==key.folded || file?.additionalGuests?.contains(where:{$0.folded==key.folded})==true
    }
    mutating func setAttendees(_ values:[String]) {
        var seen=Set<String>()
        let names=values.map(\.clean).filter{!$0.isEmpty && seen.insert($0.folded).inserted}
        person=names.first ?? ""
        file?.additionalGuests=names.count>1 ? Array(names.dropFirst()):nil
    }
    var visitState:VisitState? {
        if kind == .meet {return done ? nil:.idea}
        if file?.desk=="want" {return done ? nil:.idea}
        if file?.desk=="visit" {return VisitState(rawValue:stage ?? 2) ?? .met}
        return nil
    }
    var pendingTopic:String {
        if file?.discussed==true {return ""}
        if let note=file?.topic,!note.isEmpty{return note}
        if kind == .meet && !done{return text}
        return ""
    }
    var incomingGift:Bool {kind == .gift && received==true}
}
extension Store {
    func previousPlan(_ name:String)->Item?{
        let pending=withPerson(name).filter{$0.visitState == .idea || $0.visitState == .date}
        return pending.count==1 ? pending.first:nil
    }
    func billGift(_ name:String,_ incoming:Bool) {
        push(.personAction(incoming ? "in":"out",name))
    }
    func birthdayEntry(_ name:String){
        if let m=withPerson(name).first(where:{$0.kind == .birthday}){editRecord(m)}
        else{push(.personAction("birthday",name))}
    }
    func visitDraft(_ old:Item?,name:String,stage:VisitState)->Item{
        var m=old ?? Item(kind:.people,text:"",mine:true,person:name)
        var detail=m.file ?? Detail(desk:"visit")
        if m.kind == .meet {
            detail.topic=m.text;m.text="";m.english=nil
        }
        if detail.desk=="want" {
            detail.intro=true
            if m.text==m.person{m.text=""}
        }
        detail.desk="visit"
        if old?.visitState != stage && stage == .met {m.date=Date()}
        m.kind = .people;m.file=detail;m.stage=stage.rawValue
        return m
    }
    func markDiscussed(_ id:UUID) {
        update(id){m in
            if m.kind == .meet {m.done=true}
            else{m.file?.discussed=true}
        }
    }
}
struct AppointmentEditor:View{
    @EnvironmentObject var s:Store
    @State var m:Item
    @State var state:VisitState
    @State var intro:Bool
    @State var topic:String
    @State var place:String
    @State var memo:String
    @State var discussed:Bool
    @State var when:Date
    @State private var together:String
    @State var delete=false
    var old:Item?
    init(store:Store,id:UUID?,name:String,initial:VisitState){
        let original=store.item(id)
        let v=store.visitDraft(original,name:name,stage:initial)
        old=original
        _together=State(initialValue:v.attendeeLabel)
        _m=State(initialValue:v)
        _state=State(initialValue:initial)
        _intro=State(initialValue:v.file?.intro ?? false)
        _topic=State(initialValue:v.file?.topic ?? "")
        _place=State(initialValue:v.file?.place ?? "")
        _memo=State(initialValue:v.file?.note ?? "")
        _discussed=State(initialValue:v.file?.discussed ?? false)
        _when=State(initialValue:v.date)
    }
    func field(_ hint:String,_ text:Binding<String>,_ n:Int=1)->some View{
        PaperField(hint,text,n)
    }
    var body:some View {
        let guests=together.components(separatedBy:CharacterSet(charactersIn:"、，,;；")).map{ $0.clean }.filter{!$0.isEmpty}
        let earlier=s.withPerson(guests.first ?? "").filter{$0.id != m.id && !$0.pendingTopic.isEmpty && $0.pendingTopic.clean.folded != topic.clean.folded && $0.visitState != .date}
        let topics=earlier.reduce(into:[Item]()){out,m in if !out.contains(where:{$0.pendingTopic.clean.folded==m.pendingTopic.clean.folded}){out.append(m)}}
        VStack(spacing:10){
            ToolModes(titles:VisitState.allCases.map{$0.label(s.en)},choice:Binding(get:{state.rawValue},set:{state=VisitState(rawValue:$0) ?? state})).onChange(of:state){_,next in
                if next == .met {when=old?.visitState == .met ? old!.date:Date()}
                if next == .date && when<Date(){when=shiftDay(Date(),1)}
            }
            ScrollView{
                VStack(alignment:.leading,spacing:3){
                    HStack{
                        PaperTitle(hint:s.tr("和谁","With"),text:$together)
                        if state == .idea || intro && state != .met {
                            Button{intro.toggle()}label:{Label(s.tr("还没认识","Not yet met"),systemImage:intro ? "checkmark.circle.fill":"circle").font(.system(size:12)).fixedSize()}.padding(.bottom,7)
                        }
                    }
                    if state != .idea {
                        PaperRow(s.tr("时间","When")){PaperDate(date:$when)}
                    }
                    field(state == .met ? s.tr("做了什么","What happened"):s.tr("想做什么","What to do"),$m.text,2)
                    field(s.tr("地点","Place"),$place)
                    HStack{
                        field(s.tr("想聊的事","Something to bring up"),$topic,3)
                        if !topic.isEmpty && state == .met {
                            IconKey(discussed ? "checkmark.circle.fill":"circle",s.tr("聊过了","Discussed"),17){discussed.toggle()}
                        }
                    }
                    if !topics.isEmpty {
                        Text(s.tr("上次留下的","From last time")).font(.system(size:12.5)).foregroundStyle(Color.sub).padding(.top,22)
                        ForEach(topics){past in
                            HStack {Glyph("bubble.left",13);Text(past.pendingTopic);Spacer()
                                if state == .met {IconKey(resolved.contains(past.id) ? "checkmark.circle.fill":"circle",s.tr("聊过了","Discussed"),17){
                                    if !resolved.insert(past.id).inserted{resolved.remove(past.id)}
                                }}
                            }.font(.system(size:13.5)).frame(minHeight:40)
                        }
                    }
                    field(state == .met ? s.tr("见完的感受","How it felt"):s.tr("备注","Note"),$memo,5)
                }
            }.frame(maxHeight:.infinity)
            HStack{
                if old != nil {IconKey("trash",s.tr("删除","Delete"),16){delete=true}}
                Spacer()
                let valid = !guests.isEmpty && (state != .met || when <= Date().addingTimeInterval(60))
                Button{
                    m.setAttendees(guests.map{s.canon($0)});m.text=m.text.clean
                    m.stage=state.rawValue;m.date=state == .idea ? old?.date ?? Date():when;m.english=nil
                    if m.text.isEmpty || VisitState.allCases.map({$0.label(s.en)}).contains(m.text) {m.text=state.label(false);m.english=state.label(true)}
                    m.file?.topic=topic.clean;m.file?.discussed=state == .met && discussed
                    m.file?.place=place.clean;m.file?.note=memo.clean;m.file?.intro=intro
                    s.saveRecord(m)
                    if state == .met {
                        let handled=Set(earlier.filter{resolved.contains($0.id)}.map{$0.pendingTopic.clean.folded})
                        for past in earlier where handled.contains(past.pendingTopic.clean.folded){s.markDiscussed(past.id)}
                    }
                    s.back();s.didCommit(m,isNew:old==nil)
                }label:{Glyph("checkmark",17,.semibold).foregroundStyle(.white).frame(width:40,height:40).background(valid ? Color.ink:Color.sub,in:Circle())}.disabled(!valid).accessibilityLabel(s.tr("保存","Save"))
            }
        }.confirmationDialog(s.tr("删除这次约见？","Delete meetup?"),isPresented:$delete,titleVisibility:.visible){
            Button(s.tr("删除","Delete"),role:.destructive){s.removeRecord(m);s.back()}
        }
    }
    @State private var resolved=Set<UUID>()
}
struct MeetupList:View{
    @EnvironmentObject var s:Store
    @State var find=""
    @State var filter=0
    var body:some View{
        let rows=s.records(.people).filter{m in
            guard let v=m.visitState,filter==0 || v.rawValue==filter-1 else{return false}
            return find.isEmpty || m.searchKey.localizedCaseInsensitiveContains(find)
        }
        VStack(spacing:8){
            ToolStrip(titles:[s.tr("全部","All")]+VisitState.allCases.map{$0.label(s.en)},choice:$filter,find:$find){
                IconKey("plus",s.tr("约见","Meetup"),17){s.push(.appointment(nil,"",.idea))}
            }
            ScrollView{
                LazyVStack(spacing:0){
                    if rows.isEmpty{EmptyMark()}
                    ForEach(rows){m in
                        Button{s.editRecord(m)}label:{
                            HStack(spacing:10){
                                Glyph(m.visitState == .date ? "calendar":m.visitState == .met ? "checkmark.circle":"circle.dashed",16)
                                VStack(alignment:.leading,spacing:4){
                                    Text(m.attendeeLabel).fontWeight(.medium)
                                    let line=m.pendingTopic.isEmpty ? m.display(s.en):m.pendingTopic
                                    if line != m.person {Text(line).font(.system(size:12)).foregroundStyle(Color.sub).lineLimit(2)}
                                }
                                Spacer()
                                if m.visitState != .idea {Text(shortDate(m.date,s.en)).font(.system(size:12)).foregroundStyle(Color.sub)}
                                Text(m.visitState?.label(s.en) ?? "").font(.system(size:11))
                            }.frame(minHeight:74).multilineTextAlignment(.leading)
                        }
                    }
                }
            }.frame(maxHeight:.infinity)
        }
    }
}
struct Friends:View{
    @EnvironmentObject var s:Store
    @State var find=""
    @State var filter=0
    var body:some View{
        let names=s.names.filter{find.isEmpty || $0.localizedCaseInsensitiveContains(find) || s.profile($0)?.file?.tag.localizedCaseInsensitiveContains(find)==true}
        VStack(spacing:6){
            ToolStrip(titles:s.en ? ["Friends","Map"]:["好友","关系图"],choice:$filter,find:$find){
                Menu{
                    ForEach(["edge","introduce"],id:\.self){id in
                        Button(Desk.named(id).title(s.en)){s.push(.desk(id))}
                    }
                }label:{Glyph("link",16)}.menuStyle(.borderlessButton).frame(width:42)
                IconKey("plus",s.tr("新增好友","Add person"),17){s.push(.entry("profile",nil,nil))}
            }
            if filter==1 {CircleMap(embedded:true,search:find)}
            else {
                ScrollView{
                    LazyVStack(spacing:0){
                        if names.isEmpty{EmptyMark()}
                        ForEach(names,id:\.self){name in
                            let profile=s.profile(name)
                            let last=s.meetings(name).first
                            Button{s.push(.person(name))}label:{
                                HStack(spacing:12){
                                    if let path=profile?.file?.photo {Thumbnail(path:path).frame(width:36,height:36).clipShape(Circle())}
                                    else {Text(String(name.prefix(1))).font(.system(size:14,weight:.medium)).frame(width:36,height:36).background(Color.fog,in:Circle())}
                                    VStack(alignment:.leading,spacing:4){
                                        Text(name).fontWeight(.medium)
                                        if let tag=profile?.file?.tag,!tag.isEmpty {Text(tag).font(.system(size:12)).foregroundStyle(Color.sub).lineLimit(1)}
                                    }
                                    Spacer()
                                    if let last {Text(shortDate(last.date,s.en)).foregroundStyle(Color.sub).font(.system(size:12))}
                                    Glyph("chevron.right",11)
                                }.frame(minHeight:70)
                            }
                            }
                    }
                }.frame(maxHeight:.infinity)
            }
        }
    }
}
