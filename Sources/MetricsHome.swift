import SwiftUI
import Charts

struct BreathLog:Codable,Equatable {
    var symptoms=[Int]()
    var clear=false
    var night:Bool?
    var limited:Bool?
    var uses:Int?
    var flow:Int?
    var any:Bool {clear || !symptoms.isEmpty || night != nil || limited != nil || uses != nil || flow != nil}
    static func names(_ en:Bool)->[String]{en ? ["Cough","Wheeze","Tightness","Breathless"]:["咳嗽","喘鸣","胸闷","气短"]}
    func summary(_ en:Bool)->String{
        let labels=Self.names(en)
        var a=symptoms.compactMap{labels.indices.contains($0) ? labels[$0]:nil}
        if clear {a.append(en ? "No daytime symptoms":"白天无症状")}
        if let night {a.append(en ? (night ? "Woke up":"No waking"):(night ? "夜醒":"未夜醒"))}
        if let limited {a.append(en ? (limited ? "Activity limited":"Activity unaffected"):(limited ? "活动受限":"活动未受限"))}
        if let uses {a.append(en ? "Reliever ×\(uses)":"缓解药 \(uses) 次")}
        if let flow {a.append("\(flow) L/min")}
        return a.joined(separator:"  ")
    }
}
struct MoodLog:Codable,Equatable {
    var point:Int?
    var sensations=[Int]()
    var intensity=0
    var other=""
    static func words(_ en:Bool)->[String]{
        en ? ["Agitated","Tense","Energetic","Excited","Elated","Irritable","Uneasy","Alert","Cheerful","Happy","Gloomy","Low","Calm","Content","Satisfied","Disappointed","Hurt","Blank","Relaxed","At ease","Exhausted","Down","Sleepy","Restful","Peaceful"]:["焦躁","紧绷","活跃","兴奋","雀跃","烦躁","不安","清醒","愉快","开心","郁闷","低落","平静","舒心","满足","失望","委屈","放空","轻松","安逸","疲惫","沮丧","困倦","松弛","安宁"]
    }
    static func names(_ en:Bool)->[String]{en ? ["Palpitations","Stomach upset","Headache","Neck tension","Shaking","Sweating"]:["心悸","胃部不适","头痛","肩颈紧绷","手抖","出汗"]}
    var physical:Bool {!sensations.isEmpty || !other.clean.isEmpty}
    func title(_ en:Bool)->String {
        let a=Self.words(en)
        if let point,a.indices.contains(point){return a[point]}
        return ""
    }
    func summary(_ en:Bool)->String {
        let a=Self.names(en)
        let level=(en ? ["","Mild","Moderate","Strong"]:["","轻","中","重"])[min(3,max(0,intensity))]
        return ([title(en)]+sensations.compactMap{a.indices.contains($0) ? a[$0]:nil}+[other.clean,physical ? level:""]).filter{!$0.isEmpty}.joined(separator:"  ")
    }
}
extension Item {
    func numericMetric(_ i:Int)->Bool{
        kind == .measure && (i==0 ? ["体重","weight"]:["血糖","glucose","blood glucose"]).contains(text.clean.lowercased())
    }
    func numericUnit(_ i:Int)->String{
        let label=(unit ?? "").clean
        return label.isEmpty ? (i==0 ? "kg":"mmol/L"):label
    }
}
extension Store {
    func breathDay(_ date:Date)->Item?{book.entries.last{$0.breathing != nil && sameDay($0.date,date)}}
    func breathEntry(_ a:BreathLog,_ date:Date)->Item?{
        guard a.any,dayStart(date)<=dayStart(now),!(a.clear && !a.symptoms.isEmpty),
              (a.flow ?? 1)>0,(a.uses ?? 0)>=0 else{return nil}
        var row=breathDay(date) ?? Item(kind:.care,text:"",date:date,mine:true,file:Detail(desk:"asthma"),restricted:true)
        row.text="哮喘  "+a.summary(false);row.english="Asthma  "+a.summary(true)
        row.breathing=a
        return row
    }
    func mindEntry(_ a:MoodLog,original:Item?=nil)->Item?{
        guard a.point != nil || a.physical else{return nil}
        var m=original ?? Item(kind:.mood,text:"",date:now,mine:true,file:Detail(desk:"mood"),restricted:true)
        m.text=a.summary(false);m.english=a.summary(true);m.checkInMood=a
        if !a.physical {m.checkInMood?.intensity=0}
        return m
    }
    func commitTool(_ row:Item){
        let fresh=item(row.id)==nil
        saveRecord(row)
        guard !storageFailed else{return}
        if fresh {didCommit(row,isNew:true)}else{showToast(tr("已更新","Updated"))}
    }
}
struct ChipButton:View {
    let title:String
    let selected:Bool
    let action:()->Void
    init(_ title:String,_ selected:Bool=false,_ action:@escaping ()->Void){self.title=title;self.selected=selected;self.action=action}
    var body:some View{
        Button(action:action){
            Text(title).font(.system(size:12.5,weight:selected ? .semibold:.regular)).lineLimit(1).minimumScaleFactor(0.7)
                .frame(maxWidth:.infinity,minHeight:36).foregroundStyle(selected ? Color.white:Color.ink)
                .background(selected ? Color.ink:Color.fog,in:RoundedRectangle(cornerRadius:11)).frame(minHeight:44).contentShape(Rectangle())
        }.accessibilityAddTraits(selected ? .isSelected:[])
    }
}
struct MetricsHome:View {
    @EnvironmentObject var s:Store
    var start:Int?
    @State var choice=0
    @State var more=false
    var body:some View{
        VStack(spacing:6){
            ChoiceBar(options:s.en ? ["Weight","Glucose","Asthma","Mind"]:["体重","血糖","哮喘","心理"],index:$choice,equalWidth:true,again:{more=false})
            if more {
                ScrollView{
                    ForEach(["sleep","cycle","watch"],id:\.self){k in
                        Line5(icon:Desk.named(k).symbol,text:Desk.named(k).title(s.en)){s.push(.desk(k))}
                    }
                    Line5(icon:"plus",text:s.tr("其他读数","Other reading")){s.push(.write(.measure,nil))}
                    ForEach(s.records(.care).filter{$0.kind == .measure || $0.kind == .mood || $0.breathing != nil}){m in CabinetRow(m:m)}
                }
            }else if choice < 2 {NumericPage(index:choice).id(choice)}
            else if choice==2 {BreathingPage()}
            else {MindPage()}
        }.portalHeader(icon:more ? "xmark":"clock.arrow.circlepath",label:s.tr("历史与其他指标","History & more")){more.toggle()}
        .onAppear{choice=min(3,max(0,start ?? s.metricRequest ?? s.studio.selectedMetric ?? 0));s.metricRequest=nil}
        .onChange(of:choice){_,v in more=false;s.studio.selectedMetric=v}
    }
}
private enum PortalTitleKey:EnvironmentKey {static let defaultValue=""}
extension EnvironmentValues {
    var portalTitle:String{get{self[PortalTitleKey.self]}set{self[PortalTitleKey.self]=newValue}}
}
private struct PortalTop:ViewModifier{
    @EnvironmentObject var s:Store
    @Environment(\.portalTitle) var title
    let icon:String
    let label:String
    let action:()->Void
    func body(content:Content)->some View{
        VStack(spacing:0){
            HStack{
                IconKey("chevron.left",s.tr("返回","Back"),14){s.back()}
                Spacer()
                Text(title).font(.system(size:15,weight:.semibold)).lineLimit(1)
                Spacer()
                IconKey(icon,label,16,perform:action)
            }.padding(.horizontal,-10).padding(.top,8).padding(.bottom,6)
            content.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
        }
    }
}
extension View {
    func portalHeader(icon:String,label:String,action:@escaping ()->Void)->some View{
        modifier(PortalTop(icon:icon,label:label,action:action))
    }
}
struct NumericPage:View{
    @EnvironmentObject var s:Store
    let index:Int
    @State var raw=""
    @State var unit=""
    @State var meal=""
    @State var point:Date?
    @State var when=Date()
    var units:[String]{index==0 ? ["kg","lb","斤"]:["mmol/L","mg/dL"]}
    var all:[Item]{s.book.entries.filter{$0.numericMetric(index)}.sorted{$0.date<$1.date}}
    var rows:[Item]{Array(all.filter{$0.numericUnit(index).lowercased()==unit.lowercased() && ($0.readingPhase ?? "")==meal && amount($0.measure ?? "") != nil}.suffix(7))}
    func amount(_ v:String)->Double?{
        guard v.clean.match(#"^\d{1,6}([.,]\d{1,3})?$"#) != nil,let n=Double(v.clean.replacingOccurrences(of:",",with:".")),n>0 else{return nil};return n
    }
    func step(_ k:Double){raw=String(format:"%.1f",max(0,(amount(raw) ?? 0)+k))}
    var body:some View{
        let list=rows
        let selected=point.flatMap{p in list.min{abs($0.date.timeIntervalSince(p))<abs($1.date.timeIntervalSince(p))}} ?? list.last
        ScrollView{
            VStack(alignment:.leading,spacing:14){
                HStack{
                    if let row=selected{
                        Button{s.editRecord(row)}label:{Text(row.date.formatted(date:.abbreviated,time:.shortened)).font(.caption).foregroundStyle(Color.sub)}
                    }else{Text(s.tr("暂无读数","No readings")).font(.caption).foregroundStyle(Color.sub)}
                    Spacer()
                    Menu{
                        ForEach(units,id:\.self){u in Button(u){unit=u;point=nil;raw=""}}
                    }label:{Text(unit).font(.caption)}.menuStyle(.borderlessButton).fixedSize()
                }.padding(.top,20)
                HStack(alignment:.firstTextBaseline){
                    Text(selected?.measure ?? "—").font(.system(size:34,weight:.medium)).monospacedDigit()
                    Text(unit).foregroundStyle(Color.sub)
                }
                if let selected,let detail=selected.reading {
                    let caption=[selected.readingContext(s.en),detail.note].filter{!$0.isEmpty}.joined(separator:"  ")
                    if !caption.isEmpty {Text(caption).font(.system(size:12)).lineLimit(2)}
                }
                Chart(list){r in
                    let y=amount(r.measure ?? "") ?? 0
                    LineMark(x:.value("Date",r.date),y:.value("Reading",y)).lineStyle(StrokeStyle(lineWidth:1.6))
                    PointMark(x:.value("Date",r.date),y:.value("Reading",y)).symbolSize(selected?.id==r.id ? 56:20)
                }.foregroundStyle(Color.ink).chartXSelection(value:$point).chartXScale(range:.plotDimension(startPadding:6,endPadding:6))
                 .chartYScale(domain:.automatic(includesZero:false)).chartXAxis(.hidden).chartYAxis{AxisMarks(values:.automatic(desiredCount:3)){_ in AxisGridLine(stroke:StrokeStyle(dash:[2,5]))}}.frame(height:155).padding(.vertical,12)
                HStack{Text(list.first.map{shortDate($0.date,s.en)} ?? "");Spacer();Text(list.last.map{shortDate($0.date,s.en)} ?? "")}.font(.caption).foregroundStyle(Color.sub)
                if index==1{
                    ScrollView(.horizontal,showsIndicators:false){HStack(spacing:6){ForEach(["","before","after","fasting","bed"],id:\.self){v in
                        ChipButton(v.isEmpty ? s.tr("未标注","General"):ReadingLexicon.phaseTitle(v,en:s.en),meal==v){meal=v;raw="";point=nil}
                    }}}
                }
                HStack{Spacer();PaperDate(date:$when)}
                HStack{
                    IconKey("minus",s.tr("减少","Less")){step(-0.1)}
                    Spacer()
                    TextField("—",text:$raw).textFieldStyle(.plain).font(.system(size:20,weight:.medium)).monospacedDigit().multilineTextAlignment(.center).frame(maxWidth:110)
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
                    Text(unit).font(.callout)
                    Spacer();IconKey("plus",s.tr("增加","More")){step(0.1)}
                }
                MainKey(name:s.tr("记录","Log"),ok:amount(raw) != nil && when<=Date().addingTimeInterval(60)){
                    guard let n=amount(raw) else{return}
                    let m=Item(kind:.measure,text:index==0 ? "体重":"血糖",english:index==0 ? "Weight":"Glucose",date:when,mine:true,category:meal.isEmpty ? nil:meal,measure:String(n),unit:unit,restricted:true)
                    s.commitTool(m);raw="";point=nil;when=Date()
                }
            }
        }.onAppear{unit=all.last?.numericUnit(index) ?? units[0];meal=all.last?.readingPhase ?? "";raw=rows.last?.measure ?? ""}
    }
}
struct BreathingPage:View{
    @EnvironmentObject var s:Store
    var initial:Date?
    @State var day=Date()
    @State var draft=BreathLog()
    @State var pef=""
    @State var staged=[String:BreathLog]()
    @State var showPicker=false
    @State var discard=false
    var days:[Date]{let stop=dayStart(day)<dayStart(shiftDay(s.now,-6)) ? day:s.now;return (-6...0).map{shiftDay(stop,$0)}}
    var current:Item?{s.breathDay(day)}
    var ready:Bool{draft.any && draft != current?.breathing && (pef.isEmpty || ((Int(pef) ?? 0)>0 && pef.count<=5))}
    func load(_ date:Date){
        day=date;draft=staged[ymd(date)] ?? s.breathDay(date)?.breathing ?? BreathLog()
        pef=draft.flow.map(String.init) ?? ""
    }
    func choose(_ date:Date){staged[ymd(day)]=draft;load(date)}
    var body:some View{
        let logs=days.compactMap{s.breathDay($0)?.breathing}
        ScrollView{
            VStack(spacing:5){
                HStack{
                    Button{showPicker.toggle()}label:{Text(sameDay(day,s.now) ? s.tr("今天","Today"):shortDate(day,s.en)).font(.system(size:16,weight:.medium))}
                    Spacer()
                    Text(s.tr("已记 \(logs.count) 天  白天有症状 \(logs.filter{!$0.symptoms.isEmpty}.count) 天","\(logs.count) logged  \(logs.filter{!$0.symptoms.isEmpty}.count) symptomatic")).font(.caption).foregroundStyle(Color.sub)
                }.frame(minHeight:42)
                if showPicker{DatePicker("",selection:Binding(get:{day},set:{choose($0);showPicker=false}),in:...s.now,displayedComponents:.date).labelsHidden()}
                HStack(spacing:0){ForEach(days,id:\.self){d in dayKey(d)}}.padding(.bottom,9)
                HStack{
                    Text(s.tr("白天症状","Daytime")).fontWeight(.medium);Spacer()
                    Button{draft.clear.toggle();draft.symptoms=[]}label:{Label(s.tr("无症状","None"),systemImage:draft.clear ? "checkmark.circle.fill":"circle").font(.callout)}
                }.frame(height:40)
                HStack(spacing:5){ForEach(0..<4,id:\.self){i in
                    ChipButton(BreathLog.names(s.en)[i],draft.symptoms.contains(i)){
                        draft.clear=false
                        if draft.symptoms.contains(i){draft.symptoms.removeAll{$0==i}}else{draft.symptoms.append(i)}
                    }
                }}
                binary(s.tr("昨夜因哮喘醒来","Woke due to asthma"),$draft.night)
                binary(s.tr("日常活动受限","Activity limited"),$draft.limited)
                HStack(spacing:4){
                    Text(s.tr("缓解药使用","Reliever uses"));Spacer()
                    IconKey("minus",s.tr("减少","Less"),15){draft.uses=(draft.uses ?? 0)>0 ? (draft.uses ?? 1)-1:nil}
                    Button{draft.uses=draft.uses==nil ? 0:nil}label:{Text(draft.uses.map{String($0)+s.tr(" 次","")} ?? "—").frame(minWidth:35,minHeight:42)}
                    IconKey("plus",s.tr("增加","More"),15){draft.uses=min(9999,(draft.uses ?? 0)+1)}
                }
                HStack{
                    Button{s.studio.peakFlowHidden = !(s.studio.peakFlowHidden ?? false)}label:{Label(s.tr("峰流速","Peak flow"),systemImage:s.studio.peakFlowHidden==true ? "chevron.right":"chevron.down").font(.callout)}
                    Spacer()
                    if s.studio.peakFlowHidden != true || !pef.isEmpty {
                        TextField("—",text:$pef).textFieldStyle(.plain).multilineTextAlignment(.trailing).frame(width:80)
                        #if os(iOS)
                        .keyboardType(.numberPad)
                        #endif
                        .onChange(of:pef){_,v in draft.flow=Int(v)}
                        Text("L/min").font(.caption).foregroundStyle(Color.sub)
                    }
                }.frame(height:48)
                MainKey(name:current==nil ? s.tr("记录","Log"):draft==current?.breathing ? s.tr("已记录","Saved"):s.tr("更新记录","Update"),ok:ready){
                    guard let m=s.breathEntry(draft,day) else{return}
                    s.commitTool(m);staged[ymd(day)]=nil
                    if initial != nil{s.back()}
                }.padding(.top,16)
                if current != nil {Button(s.tr("删除当天记录","Delete day")){discard=true}.font(.caption).padding(.top,13)}
            }
        }.onAppear{load(initial ?? s.now)}
        .confirmationDialog(s.tr("删除当天记录？","Delete this log?"),isPresented:$discard,titleVisibility:.visible){
            Button(s.tr("删除","Delete"),role:.destructive){if let m=current{s.removeRecord(m)};staged[ymd(day)]=nil;load(day);if initial != nil{s.back()}}
        }
    }
    func binary(_ label:String,_ v:Binding<Bool?>)->some View{
        HStack{Text(label);Spacer()
            ForEach([false,true],id:\.self){b in ChipButton(b ? s.tr("有","Yes"):s.tr("无","No"),v.wrappedValue==b){v.wrappedValue=v.wrappedValue==b ? nil:b}.frame(width:48)}
        }
    }
    func dayKey(_ d:Date)->some View{
        let a=s.breathDay(d)?.breathing
        let mark=a==nil ? "—":a?.symptoms.isEmpty==false ? "●":a?.clear==true ? "○":"✓"
        let selected=sameDay(day,d)
        return Button{choose(d)}label:{
            VStack(spacing:4){
                Text(String(Calendar.current.component(.day,from:d))).frame(width:30,height:30).foregroundStyle(selected ? Color.white:Color.ink).background(selected ? Color.ink:Color.clear,in:Circle())
                Text(mark).font(.caption)
            }.frame(maxWidth:.infinity).font(.system(size:12.5))
        }.accessibilityLabel(shortDate(d,s.en)+" "+(a?.summary(s.en) ?? s.tr("未记录","Missing")))
    }
}
struct MindPage:View{
    @EnvironmentObject var s:Store
    var original:Item?
    @State var mood=MoodLog()
    @State var notes=""
    @State var history=false
    @State var more=false
    @State var discard=false
    var body:some View{
        let today=s.book.entries.filter{$0.kind == .mood && sameDay($0.date,s.now)}
        ScrollView{
            VStack(alignment:.leading,spacing:6){
                HStack{
                    Text(mood.title(s.en).isEmpty ? s.tr("此刻","Now"):mood.title(s.en)).font(.system(size:17,weight:.medium))
                    Spacer()
                    Button(s.tr("今天已记 \(today.count) 次","Today  \(today.count)")){history.toggle()}.font(.caption).foregroundStyle(Color.sub)
                }.frame(height:39)
                if history {ForEach(today.reversed()){m in CabinetRow(m:m)}}
                plane
                HStack{
                    Text(s.tr("身体感受","Body sensations")).fontWeight(.medium)
                    Spacer()
                    if mood.physical {
                        Button((s.en ? ["Intensity","Mild","Moderate","Strong"]:["强度","轻","中","重"])[mood.intensity]){mood.intensity=(mood.intensity+1)%4}.font(.callout)
                    }
                    IconKey(more ? "minus":"plus",s.tr("补充","More"),14){more.toggle()}
                }
                LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:5),count:3),spacing:0){
                    ForEach(0..<6,id:\.self){i in
                        ChipButton(MoodLog.names(s.en)[i],mood.sensations.contains(i)){
                            if mood.sensations.contains(i){mood.sensations.removeAll{$0==i}}else{mood.sensations.append(i)}
                            if !mood.physical{mood.intensity=0}
                        }
                    }
                }
                if more {
                    PaperField(s.tr("其他感受","Other"),$mood.other)
                    PaperField(s.tr("想法","Notes"),$notes,6)
                }
                MainKey(name:original==nil ? s.tr("记下此刻","Log now"):s.tr("保存","Save"),ok:mood.point != nil || mood.physical){
                    guard var m=s.mindEntry(mood,original:original) else{return}
                    m.file?.note=notes.clean;s.commitTool(m)
                    if original != nil {s.back()}else{mood=MoodLog();notes="";more=false}
                }.padding(.top,14)
                HStack{
                    Button(s.tr("心理咨询","Counseling")){s.push(.desk("therapy"))}.font(.callout)
                    Spacer()
                    if original != nil {Button(s.tr("删除","Delete")){discard=true}.font(.callout)}
                }.frame(height:42)
            }
        }.onAppear{if let m=original {mood=m.checkInMood ?? MoodLog();notes=m.file?.note ?? "";more = !notes.isEmpty || !mood.other.isEmpty}}
        .confirmationDialog(s.tr("删除这次记录？","Delete this entry?"),isPresented:$discard,titleVisibility:.visible){
            Button(s.tr("删除","Delete"),role:.destructive){if let m=original{s.removeRecord(m);s.back()}}
        }
    }
    var plane:some View{
        VStack(spacing:1){
            Text(s.tr("精力充沛","Energized"))
            HStack(spacing:0){
                Text(s.tr("不愉快","Low")).frame(width:40)
                VStack(spacing:0){
                    ForEach(0..<5,id:\.self){row in
                        HStack(spacing:0){ForEach(0..<5,id:\.self){col in
                            let i=row*5+col
                            Button{mood.point=mood.point==i ? nil:i}label:{
                                Circle().fill(mood.point==i ? Color.ink:Color.rule)
                                    .frame(width:6,height:6).scaleEffect(mood.point==i ? 3.1:1)
                                    .frame(maxWidth:.infinity,minHeight:44).contentShape(Rectangle())
                                    .animation(.easeOut(duration:0.13),value:mood.point)
                            }.accessibilityLabel(MoodLog.words(s.en)[i]).accessibilityAddTraits(mood.point==i ? .isSelected:[])
                        }}
                    }
                }.frame(maxWidth:224)
                Text(s.tr("愉快","High")).frame(width:40)
            }.frame(maxWidth:.infinity)
            Text(s.tr("疲惫","Drained"))
        }.font(.system(size:11.5)).foregroundStyle(Color.sub).padding(.vertical,4)
    }
}

struct SessionSection:View {
    let title:String
    @Binding var value:String
    init(_ title:String,_ value:Binding<String>){self.title=title;_value=value}
    var body:some View{
        VStack(alignment:.leading,spacing:9){
            Text(title).font(.system(size:13,weight:.medium))
            TextField("",text:$value,prompt:Text("—"),axis:.vertical)
                .font(.system(size:14)).lineSpacing(5).lineLimit(3...18).textFieldStyle(.plain)
                .accessibilityLabel(title)
        }.padding(.vertical,9)
    }
}

struct CounselingHome:View {
    @EnvironmentObject var s:Store
    @State private var history=false
    var body:some View{
        let sessions=s.records(.care).filter{$0.file?.desk=="therapy"}
        RecordEditor(tool:Desk.named("therapy"),original:nil,prefill:nil,en:s.en)
            .opacity(history ? 0:1).allowsHitTesting(!history).accessibilityHidden(history)
            .overlay{
                if history {
                    ScrollView{
                        LazyVStack(spacing:8){
                            if sessions.isEmpty {Text(s.tr("还没有会谈","No sessions yet")).font(.callout).foregroundStyle(Color.sub).padding(.top,40)}
                            ForEach(sessions){m in
                                Button{s.editRecord(m)}label:{
                                    HStack{
                                        Text(shortDate(m.date,s.en)).foregroundStyle(Color.sub).font(.caption)
                                        Text(m.display(s.en)).lineLimit(1)
                                        Spacer()
                                        Glyph("lock",12)
                                    }.frame(minHeight:48).contentShape(Rectangle())
                                }
                            }
                        }
                    }
                }
            }
            .portalHeader(icon:history ? "square.and.pencil":"clock.arrow.circlepath",label:history ? s.tr("记录","Write"):s.tr("会谈记录","Sessions")){history.toggle()}
    }
}
