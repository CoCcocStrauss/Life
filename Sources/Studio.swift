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
            }.frame(height:min(330,CGFloat(s.tracks.count)*53))
            IconKey("plus",s.tr("新增","Add")){s.push(.track(nil))}
        }
    }
}
struct TrackEditor:View {
    @EnvironmentObject var s:Store
    let id:UUID?
    @State private var draft=Track()
    @State private var title=""
    @State private var voice=Voice()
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
            if id != nil {
                let tasks=s.tasks.filter{$0.track == id}
                HStack{
                    Glyph("checkmark.circle",15);Text("\(tasks.filter(\.done).count)/\(tasks.count)")
                    Spacer()
                    Glyph("calendar",15);Text(shortDate(draft.since,s.en))
                }.font(.system(size:12.5)).foregroundStyle(Color.sub)
            }
            Divider()
            TextField(s.tr("账号名称","Account name"),text:$voice.alias).lifeField()
            HStack{
                Spacer()
                Button {if draft.pace.inactive && existing?.pace != draft.pace {confirm=true} else {commit()}} label:{
                    Glyph("checkmark",16,.semibold).frame(width:42,height:42).background(Color.ink,in:Circle()).foregroundStyle(.white)
                }.disabled(title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty).accessibilityLabel(s.tr("保存","Save"))
            }
        }.onAppear {
            if let t=existing {draft=t;title=t.title(s.en);voice=s.voice(t.id.uuidString)}
        }.confirmationDialog(draft.pace == .closed ? s.tr("收起未完成的安排，发布毕业动态？","Shelve open tasks and post a farewell?"):s.tr("未完成的安排将移入备选","Move open plans to Later?"),isPresented:$confirm,titleVisibility:.visible){
            Button(draft.pace.label(s.en)){commit()}
            Button(s.tr("取消","Cancel"),role:.cancel){}
        }
    }
    func commit(){
        if title != draft.title(s.en) {draft.name=title.trimmingCharacters(in:.whitespacesAndNewlines);draft.alt=nil}
        s.saveTrack(draft,voice:voice);s.back()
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
struct RuleList:View {
    @EnvironmentObject var s:Store
    var body:some View {
        VStack(spacing:0){
            ForEach(s.rules){ r in
                HStack(spacing:12){
                    Button {s.push(.rule(r.id))} label:{
                        HStack(spacing:12){
                            Glyph(r.icon,17).frame(width:23)
                            Text(r.title(s.en)).lineLimit(1);Spacer()
                            Text(clockLabel(r.minute)).monospacedDigit()
                        }.frame(height:55)
                    }
                    Toggle("",isOn:Binding(get:{r.enabled},set:{v in var b=r;b.enabled=v;b.later=nil;s.saveRule(b)}))
                        .toggleStyle(.switch).labelsHidden().accessibilityLabel(r.title(s.en))
                }
                Divider()
            }
        }
    }
}
struct RuleEdit:View {
    @EnvironmentObject var s:Store
    let rule:Boundary
    @State private var time=Date()
    @State private var title=""
    var body:some View {
        VStack(spacing:14) {
            TextField("",text:$title).lifeField()
            HStack {
                DatePicker("",selection:$time,displayedComponents:.hourAndMinute).labelsHidden().datePickerStyle(.compact)
                Spacer()
                IconKey("checkmark",s.tr("保存","Save")) {
                    var draft=rule
                    if title != rule.title(s.en){draft.name=title;draft.alt=nil}
                    let parts=Calendar.current.dateComponents([.hour,.minute],from:time)
                    draft.minute=(parts.hour ?? 0)*60+(parts.minute ?? 0)
                    draft.later=nil
                    s.saveRule(draft);s.back()
                }.disabled(title.trimmingCharacters(in:.whitespaces).isEmpty)
            }
        }.onAppear{title=rule.title(s.en);time=Calendar.current.date(bySettingHour:rule.minute/60,minute:rule.minute%60,second:0,of:s.now) ?? s.now}
    }
}
