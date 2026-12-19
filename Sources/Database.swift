import SwiftUI
import UniformTypeIdentifiers

func money(_ cents:Int) -> String { String(format:"%.2f",Double(cents)/100.0) }

enum Column: String, Codable, Hashable, Identifiable {
    case paid,dueAmount,settled,direction,desk,detail,tags,web,peer,stamp,city,temperature,date, name, person, price, time, status, sender, path, marked, lane, category, planned, completed, length, birthday, place, stage, measure, unit
    var id: String {rawValue}
    func label(_ en:Bool) -> String {
        switch self {
        case .paid:en ? "Paid":"实付"
        case .dueAmount:en ? "Receivable":"待收"
        case .settled:en ? "Settlement":"结算"
        case .direction:en ? "Direction":"方向"
        case .desk:en ? "Tool":"工具"
        case .detail:en ? "Note":"随手记"
        case .tags:en ? "Tags":"标签"
        case .web:en ? "URL":"链接"
        case .peer:en ? "Other":"另一位"
        case .stamp:en ? "Mark":"时间点"
        case .stage: en ? "Stage":"进度"
        case .city: en ? "City":"城市"
        case .temperature: en ? "Feels °C":"体感°C"
        case .measure: en ? "Value":"数值"
        case .unit: en ? "Unit":"单位"
        case .lane: en ? "Track":"主线"
        case .category: en ? "Category":"分类"
        case .planned: en ? "Plan":"计划日"
        case .completed: en ? "Done on":"完成日"
        case .length: en ? "Minutes":"预估分"
        case .birthday: en ? "Birthday":"生日"
        case .place: en ? "Place":"位置"
        case .date: en ? "Date":"日期"
        case .name: en ? "Title":"内容"
        case .person: en ? "For":"人物"
        case .price: en ? "CNY":"金额"
        case .time: en ? "Time":"时间"
        case .status: en ? "Status":"状态"
        case .sender: en ? "From":"来自"
        case .path: en ? "Table":"收件人"
        case .marked: en ? "Saved":"收藏"
        }
    }
    func read(_ m:Item,_ en:Bool) -> String {
        switch self {
        case .paid:return (m.paid ?? m.cents).map(money) ?? ""
        case .dueAmount:return m.balance ? money(m.settled==true ? 0:m.outstanding):""
        case .settled:return m.balance ? (m.settled==true ? (en ? "Settled":"已结清"):(en ? "Due":"待收")):""
        case .direction:return m.incomingGift ? (en ? "Received":"收到"):(en ? "Given":"送出")
        case .desk:return m.desk?.title(en) ?? ""
        case .detail:return m.file?.note ?? ""
        case .tags:return m.file?.tag ?? ""
        case .web:return m.file?.url ?? ""
        case .peer:return m.file?.peer ?? ""
        case .stamp:return m.file?.marker ?? ""
        case .stage: return m.stageName(en)
        case .city: return m.cityName ?? ""
        case .temperature: return m.temperature.map{String($0)} ?? ""
        case .measure: return m.measure ?? ""
        case .unit: return m.unit ?? ""
        case .lane: return m.trackLabel ?? ""
        case .category: return m.category ?? ""
        case .length: return m.effort.map{String($0)} ?? ""
        case .place: return m.file?.place ?? m.person
        case .date,.planned,.birthday,.completed:
            if self == .date && m.workspace != nil && m.unscheduled==true{return ""}
            let value = self == .date ? m.date : self == .completed ? m.finished:m.day
            guard let value else {return ""}
            let d = Calendar(identifier:.gregorian).dateComponents([.year,.month,.day],from:value)
            return String(format:"%04d-%02d-%02d",d.year ?? 0,d.month ?? 0,d.day ?? 0)
        case .name: return m.display(en)
        case .person: return m.person
        case .price: return m.cents.map(money) ?? ""
        case .time: return m.time
        case .status: if m.file != nil {return m.stateLabel(en)};if m.kind == .boundary && !m.done {return en ? "Skipped":"例外"};return m.done ? (en ? "Done":"完成") : (en ? "Open":"未完成")
        case .sender: return m.mine ? (en ? "Me":"我"):"Master"
        case .path: return m.kind.title(en)
        case .marked: return m.saved ? (en ? "Yes":"是"):""
        }
    }
}

struct Extraction: Identifiable, Codable, Equatable {
    var id = UUID()
    var mediaOnly:Bool?
    var project:UUID?
    var projectDay:UUID?
    var customFields:[FieldSpec]?
    var calendar:Bool?
    var giftSide:Int?
    var source: Kind
    var name = ""
    var seedName = 0
    var grouped = false
    var word = ""
    var status = 0
    var person = ""
    var minimum = ""
    var period = 0
    var lane:UUID?
    var category:String?
    var dateField:Column?
    var since = Calendar.current.startOfDay(for: Date())
    var until = Date()
    var sort = Column.date
    var ascending = false
    var projection: [Column]
    static var media:Extraction {
        var q=Extraction(.note);q.mediaOnly=true;q.projection=q.allColumns;return q
    }
    var allColumns: [Column] { mediaOnly==true ? [.desk,.name,.date,.person,.stamp,.detail,.tags]:Self.fields(source) }
    static func fields(_ k:Kind)->[Column] {
        switch k {
        case .people:[.desk,.person,.peer,.name,.date,.detail,.tags,.place]
        case .clips:[.desk,.name,.detail,.date,.tags,.person,.place,.stamp,.web]
        case .things,.wish,.finance:[.desk,.name,.price,.status,.date,.tags,.place,.person,.detail]
        case .places,.pages,.care:[.desk,.name,.date,.detail,.person,.tags,.place]
        case .task: [.name,.lane,.category,.status,.planned,.time,.length,.completed,.date,.marked]
        case .meet: [.name,.person,.status,.date,.marked]
        case .expense: [.name,.price,.paid,.dueAmount,.person,.settled,.date,.tags,.marked]
        case .location: [.name,.place,.date,.marked]
        case .birthday: [.name,.birthday,.marked]
        case .outfit: [.name,.city,.temperature,.date,.marked]
        case .application: [.name,.lane,.stage,.date,.marked]
        case .measure: [.name,.measure,.unit,.date,.marked]
        case .boundary: [.name,.time,.status,.date]
        case .gift: [.name,.person,.direction,.price,.date,.marked]
        case .chat: [.name,.sender,.date,.time,.marked]
        case .focus: [.name,.time,.date,.marked]
        case .mail: [.name,.path,.date,.marked]
        default: [.name,.date,.marked]
        }
    }
    init(_ kind:Kind) {
        source=kind
        projection = Self.fields(kind).filter{$0 != .marked}
    }
    func label(_ en:Bool)->String {
        if !name.isEmpty {return name}
        if mediaOnly==true{return en ? "Media":"书影音"}
        if seedName==1 {return en ? "Open tasks":"还没做完"}
        if seedName==2 {return en ? "Gifts for Lin":"送给 Lin"}
        return source.title(en)
    }
    var filters:Int { [!word.isEmpty,!person.isEmpty,status>0,period>0,!minimum.isEmpty,lane != nil,category != nil,period == -1].filter{$0}.count }
    func matches(_ m:Item,en:Bool,calendar:Calendar = .current,now:Date = Date()) -> Bool {
        guard m.workspace==project else{return false}
        if source == .note && project==nil && (m.file?.desk.isMedia==true) != (mediaOnly==true){return false}
        guard (source == .mail ? m.byMail : m.kind == source) else {return false}
        if source == .gift && (giftSide ?? 0) != 2 && m.incomingGift != (giftSide==1) {return false}
        if m.kind == .chat && m.link != nil {return false}
        if let lane,m.track != lane {return false}
        if let category,m.category != category {return false}
        if !word.isEmpty && !m.searchKey.localizedCaseInsensitiveContains(word) {return false}
        if status != 0 && m.done != (status == 2) {return false}
        if !person.isEmpty && person != m.person {return false}
        if !minimum.isEmpty {
            guard let f=Double(minimum.replacingOccurrences(of:",",with:".")), let cents=m.cents, Double(cents) >= (f*100).rounded() else {return false}
        }
        let stamp = self.stamp(m,year:calendar.component(.year,from:now))
        if period != 0 && stamp == nil {return false}
        let date=stamp ?? m.date
        if period == -1 {
            if date < calendar.startOfDay(for:since) || calendar.startOfDay(for:date) > calendar.startOfDay(for:until) {return false}
        } else if period>0 {
            let start = calendar.date(byAdding:.day,value:1-period,to:calendar.startOfDay(for:now)) ?? now
            if date < start || date >= shiftDay(now,1) {return false}
        }
        return true
    }
    func rows(_ entries:[Item],en:Bool)->[Item] {
        let filtered=entries.reversed().filter{matches($0,en:en)}
        return filtered.sorted { a,b in
            if sort == .date { return ascending ? a.date < b.date : a.date > b.date }
            if sort == .measure {
                let aVal=Double((a.measure ?? "").replacingOccurrences(of:",",with:".")) ?? 0
                let bVal=Double((b.measure ?? "").replacingOccurrences(of:",",with:".")) ?? 0
                return ascending ? aVal < bVal:aVal > bVal
            }
            if [.price,.paid,.dueAmount].contains(sort) {
                guard let av = Double(sort.read(a,en)) else {return false}
                guard let bv = Double(sort.read(b,en)) else {return true}
                return ascending ? av < bv : av > bv
            }
            let r=sort.read(a,en).localizedStandardCompare(sort.read(b,en))
            return ascending ? r == .orderedAscending : r == .orderedDescending
        }
    }
    struct Summary:Identifiable {
        var id:String
        var count:Int
        var total:Int?
    }
    func summaries(_ entries:[Item],en:Bool) -> [Summary] {
        let dict=Dictionary(grouping:rows(entries,en:en),by:{ $0.person })
        return dict.map{ key, items in
            let amounts=items.compactMap(\.cents)
            return Summary(id:key,count:items.count,total:amounts.isEmpty ? nil : amounts.reduce(0,+))
        }.sorted {
            let a=$0.total ?? -1, b=$1.total ?? -1
            return a == b ? $0.id < $1.id : (ascending ? a < b:a > b)
        }
    }
    func csv(_ entries:[Item],en:Bool)->String {
        func escape(_ input:String)->String {
            let danger=input.trimmingCharacters(in:.whitespacesAndNewlines).first.map{"=+-@".contains($0)} ?? false
            return "\"" + (danger ? "'":"") + input.replacingOccurrences(of:"\"",with:"\"\"") + "\""
        }
        if grouped && source == .gift {
            let header=en ? "For,Count,CNY" : "人物,数量,合计"
            let lines=summaries(entries,en:en).map{ group in
                [escape(group.id),String(group.count),group.total.map(money) ?? ""].joined(separator:",")
            }
            return "\u{feff}"+([header]+lines).joined(separator:"\r\n")+"\r\n"
        }
        let extra=customFields ?? []
        let header=(projection.map{escape($0.label(en))}+extra.map{escape($0.name)}).joined(separator:",")
        let lines=rows(entries,en:en).map{r in (projection.map{escape($0.read(r,en))}+extra.map{escape(r.answers?[$0.id] ?? "")}).joined(separator:",")}
        return "\u{feff}" + ([header]+lines).joined(separator:"\r\n") + "\r\n"
    }
}

struct ExportFile: FileDocument {
    static var readableContentTypes: [UTType] { [.commaSeparatedText] }
    var body:Data
    init(_ text:String){body=Data(text.utf8)}
    init(configuration:ReadConfiguration)throws {body=configuration.file.regularFileContents ?? Data()}
    func fileWrapper(configuration:WriteConfiguration)throws->FileWrapper {FileWrapper(regularFileWithContents:body)}
}

struct ArchivePage: View {
    @EnvironmentObject var s: Store
    @State private var collapsed = Set<Int>()
    var body: some View {
        if let t=s.table {
            DataGrid(initial:t).id(t.id)
        } else {
            ScrollView {
                VStack(spacing:0) {
                    group(-1,s.tr("我的查询","My views")) {
                        ForEach(s.book.views) { v in
                            catalogRow(v,true)
                        }
                    }
                    if !s.studio.tools.isEmpty {
                        group(9,s.tr("阶段工具","Projects")){
                            ForEach(s.studio.tools){w in catalogRow(w.query())}
                        }
                    }
                    group(0,s.tr("行动","Activity")) {
                        catalogRow(Extraction(.task));catalogRow(Extraction(.focus))
                    }
                    group(5,s.tr("门户","Portal")) {
                        ForEach(Kind.rooms){k in catalogRow(Extraction(k))}
                    }
                    group(4,s.tr("工具","Tools")) {
                        ForEach([Kind.birthday,.expense,.meet,.location,.application,.measure,.outfit,.mood,.boundary]){k in catalogRow(Extraction(k))}
                    }
                    group(1,s.tr("生活","Personal")) {
                        catalogRow(Extraction(.gift));catalogRow(Extraction(.journal));catalogRow(Extraction.media);catalogRow(Extraction(.note))
                    }
                    group(2,s.tr("交流","Inbox")) {
                        catalogRow(Extraction(.mail));catalogRow(Extraction(.memory));catalogRow(Extraction(.chat))
                    }
                }.padding(.horizontal,20)
            }
        }
    }
    func group<C:View>(_ index:Int,_ title:String,@ViewBuilder contents:()->C)->some View {
        VStack(spacing:0) {
            Button{
                withAnimation(.easeInOut(duration:0.18)){
                    if collapsed.contains(index){collapsed.remove(index)}else{collapsed.insert(index)}
                }
            }label:{
                HStack(spacing:7){
                    Glyph(collapsed.contains(index) ? "chevron.right":"chevron.down",9,.semibold).frame(width:12)
                    Text(title).font(.system(size:12,weight:.medium))
                    Spacer()
                }.frame(height:32).foregroundStyle(Color.sub)
            }
            if !collapsed.contains(index){contents()}
        }.padding(.top,10)
    }
    func catalogRow(_ view:Extraction,_ saved:Bool=false)->some View {
        let count=s.book.entries.filter{view.matches($0,en:s.en)}.count
        return VStack(spacing:0) {
            Button {s.table=view} label:{
                HStack(spacing:12) {
                    Glyph(saved ? "line.3.horizontal.decrease.circle":view.source.icon,16).frame(width:21)
                    Text(view.label(s.en)).lineLimit(1)
                    Spacer()
                    Text(String(count)).monospacedDigit().font(.system(size:12)).foregroundStyle(Color.sub)
                    Glyph("chevron.right",10).foregroundStyle(Color.sub)
                }.frame(height:44)
            }.contextMenu {
                if saved {Button(role:.destructive){s.book.views.removeAll{$0.id==view.id}}label:{Label(s.tr("移除查询","Remove view"),systemImage:"trash")}}
            }
            Divider()
        }
    }
}

struct DataGrid: View {
    @EnvironmentObject var s:Store
    @State private var q:Extraction
    @State private var mode = 0
    @State private var draft = ""
    @State private var file = ExportFile("")
    @State private var exporting = false
    init(initial:Extraction){ _q=State(initialValue:initial) }
    private var recordsWithTracks:[Item] {
        let labels = Dictionary(uniqueKeysWithValues:s.tracks.map{($0.id,$0.title(s.en))})
        return s.book.entries.map{record in
            var m=record
            if let id=m.track {m.trackLabel=labels[id]}
            return m
        }
    }
    private var rows:[Item] {q.rows(recordsWithTracks,en:s.en)}
    private var owns:Bool { s.book.views.contains{$0.id==q.id} }
    private var titleField:String { s.tr("查询名称","View name") }
    var body:some View {
        VStack(spacing:0) {
            HStack(spacing:0) {
                if q.source == .gift {
                    IconKey(q.grouped ? "tablecells":"person.2",s.tr("按人汇总","By person"),16){
                        if !q.grouped && !q.projection.contains(.price) {q.projection.append(.price)}
                        q.grouped.toggle();mode=0
                    }
                } else {
                    Glyph(q.source.icon,16).foregroundStyle(Color.sub).frame(width:40,height:40)
                }
                Spacer()
                if !q.grouped {
                    IconKey(q.calendar==true ? "tablecells":"calendar",s.tr("日历或表格","Calendar or table"),16){q.calendar=q.calendar != true;mode=0}
                }
                tabButton(1,"line.3.horizontal.decrease",s.tr("筛选","Filters"))
                    .overlay(alignment:.topTrailing){
                        if q.filters>0 {Circle().fill(Color.ink).frame(width:5,height:5).offset(x:-5,y:6)}
                    }
                if !q.grouped {tabButton(2,"rectangle.split.1x2",s.tr("字段","Fields"))}
                tabButton(3,owns ? "bookmark.fill":"bookmark",s.tr("存为查询","Save view"))
                IconKey("square.and.arrow.up",s.tr("导出","Export CSV"),16) {
                    file=ExportFile(q.csv(recordsWithTracks,en:s.en));exporting=true
                }
            }.padding(.horizontal,6)
            if mode != 0 {
                VStack(spacing:10) {
                    if mode==1 { filters }
                    else if mode==2 { fields }
                    else { saveForm }
                }.padding(.horizontal,15).padding(.bottom,13).padding(.top,6)
            }
            Divider()
            let results=rows
            if q.calendar==true && !q.grouped{
                MonthView(rows:results,query:q){d in q.period = -1;q.since=d;q.until=d;q.calendar=false}.padding(.horizontal,16)
            }else{records(results)}
            Divider()
            HStack(spacing:8) {
                Glyph("number",11)
                Text(String(results.count))
                Spacer()
                if q.projection.contains(.price) {
                    let prices=results.compactMap(\.cents)
                    if !prices.isEmpty { Glyph("sum",13); Text("¥"+money(prices.reduce(0,+))) }
                }
                if q.source != .focus && q.source != .chat && q.source != .boundary {
                    IconKey("plus",s.tr("新增","Add"),15){
                        if let id=q.project{s.push(.screen(.customEntry(id,nil,"")))}
                        else if q.mediaOnly==true {s.push(.screen(.family("media")))}
                        else if q.source == .expense {s.push(.entry("expense",nil,nil))}
                        else if Kind.rooms.contains(q.source){s.panel = .section(q.source)}
                        else if q.source == .gift && q.giftSide==1 {s.panel = .personAction("in","")}
                        else{s.panel = q.source == .mail ? .mail(.note):.write(q.source,nil)}
                    }
                }
            }.padding(.leading,17).padding(.trailing,8).frame(height:43).font(.system(size:12.5,weight:.medium)).monospacedDigit()
        }
        .fileExporter(isPresented:$exporting,document:file,contentType:.commaSeparatedText,defaultFilename:q.label(s.en)+".csv"){ result in
            if case .failure(let error) = result {s.error=error.localizedDescription}
        }
    }
    func tabButton(_ n:Int,_ icon:String,_ label:String)->some View {
        IconKey(icon,label,16){
            if n==3 {draft=owns ? q.label(s.en):""}
            withAnimation(.easeOut(duration:0.15)){mode = mode==n ? 0:n}
        }.background(mode==n ? Color.fog:Color.white,in:Circle())
    }
    func chip(_ text:String,_ active:Bool, _ action:@escaping ()->Void)->some View {
        Button(action:action) {
            Text(text).font(.system(size:12,weight:.medium)).lineLimit(1)
                .padding(.horizontal,11).frame(height:30)
                .foregroundStyle(active ? Color.white:Color.ink)
                .background(active ? Color.ink:Color.fog,in:Capsule())
        }
    }
    var filters:some View {
        VStack(spacing:9){
            HStack{
                SearchLine(find:$q.word)
                IconKey("arrow.counterclockwise",s.tr("重置","Reset"),15) {
                    q.word="";q.giftSide=nil;q.status=0;q.period=0;q.minimum="";q.person="";q.lane=nil;q.category=nil;q.dateField=nil
                }
            }
            ScrollView(.horizontal,showsIndicators:false) {
                HStack(spacing:5){
                    ForEach([0,7,30,90,-1],id:\.self){ n in
                        let label = n==0 ? s.tr("全部","All") : (n == -1 ? s.tr("日期","Dates") : String(n)+s.tr("天","d"))
                        chip(label,q.period==n){q.period=n}
                    }
                }
            }
            if q.period == -1 {
                HStack {
                    DatePicker("",selection:$q.since,displayedComponents:.date).labelsHidden()
                    Glyph("arrow.right",11)
                    DatePicker("",selection:$q.until,displayedComponents:.date).labelsHidden()
                }.datePickerStyle(.compact).environment(\.locale,Locale(identifier:s.en ? "en_US":"zh_CN"))
            }
            if let fields=q.customFields,fields.contains(where:{$0.type==4}){
                Menu{
                    Button(s.tr("日期","Date")){q.projectDay=nil}
                    ForEach(fields.filter{$0.type==4}){f in Button(f.name){q.projectDay=f.id}}
                }label:{Label(fields.first{$0.id==q.projectDay}?.name ?? s.tr("日期","Date"),systemImage:"calendar")}.menuStyle(.borderlessButton).fixedSize()
            }
            if q.source == .task {
                HStack {
                    Menu {
                        Button(s.tr("全部","All")){q.lane=nil}
                        ForEach(s.tracks){t in Button(t.title(s.en)){q.lane=t.id}}
                    } label:{Text(s.track(q.lane)?.title(s.en) ?? s.tr("主线","Track"))}
                    Menu {
                        Button(s.tr("全部","All")){q.category=nil}
                        ForEach(Set(s.tasks.compactMap(\.category)).filter{!$0.isEmpty}.sorted(),id:\.self){c in
                            Button(s.category(c)){q.category=c}
                        }
                    } label:{Text(q.category ?? s.tr("分类","Category"))}
                    Menu {
                        ForEach([Column.date,.planned,.completed]){c in Button(c.label(s.en)){q.dateField=c}}
                    } label:{Text((q.dateField ?? .date).label(s.en))}
                }.menuStyle(.borderlessButton).font(.system(size:12))

                HStack {
                    chip(s.tr("未完成","Open"),q.status==1){q.status=q.status==1 ? 0:1}
                    chip(s.tr("完成","Done"),q.status==2){q.status=q.status==2 ? 0:2}
                    Spacer()
                }
            }
            if q.source != .gift {
                let people=Set(s.book.entries.filter{$0.kind==q.source && $0.workspace==q.project}.map(\.person)).filter{!$0.isEmpty}.sorted()
                if !people.isEmpty{
                    Menu{
                        Button(s.tr("全部人物","All people")){q.person=""}
                        ForEach(people,id:\.self){name in Button(name){q.person=name}}
                    }label:{Label(q.person.isEmpty ? s.tr("人物","Person"):q.person,systemImage:"person")}.menuStyle(.borderlessButton).fixedSize()
                }
            }
            if q.source == .gift {
                Picker("",selection:Binding(get:{q.giftSide ?? 0},set:{q.giftSide=$0})){
                    Text(s.tr("送出","Given")).tag(0);Text(s.tr("收到","Received")).tag(1);Text(s.tr("全部","Both")).tag(2)
                }.pickerStyle(.segmented).labelsHidden()
                HStack(spacing:9) {
                    ScrollView(.horizontal,showsIndicators:false) {
                        HStack(spacing:5){
                            let people=Set(s.book.entries.filter{$0.kind == .gift}.map(\.person)).filter{!$0.isEmpty}.sorted()
                            ForEach(people,id:\.self){ name in
                                chip(name,q.person==name){q.person=q.person==name ? "":name}
                            }
                        }
                    }
                    TextField("≥ ¥",text:$q.minimum).textFieldStyle(.plain).font(.system(size:13)).padding(.horizontal,10).frame(width:84,height:30).background(Color.fog,in:Capsule())
                }
            }
        }
    }
    var fields:some View {
        LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:3),spacing:8) {
            ForEach(q.allColumns){ c in
                chip(c.label(s.en),q.projection.contains(c)) {
                    if q.projection.contains(c) {
                        if q.projection.count>1 {q.projection.removeAll{$0==c}}
                    } else {q.projection.append(c)}
                    if !q.projection.contains(q.sort) {q.sort=q.projection[0]}
                }
            }
        }
    }
    var saveForm:some View {
        HStack {
            TextField(titleField,text:$draft).textFieldStyle(.plain).padding(10).background(Color.fog,in:RoundedRectangle(cornerRadius:11))
            if owns {
                IconKey("trash",s.tr("移除查询","Remove view"),15){
                    s.book.views.removeAll{$0.id == q.id};s.table=nil
                }
            }
            IconKey("checkmark",s.tr("保存","Save"),16){
                q.name=draft.trimmingCharacters(in:.whitespacesAndNewlines);q.seedName=0
                if let i=s.book.views.firstIndex(where:{$0.id==q.id}) {s.book.views[i]=q}
                else {s.book.views.append(q)}
                s.table=q;mode=0
            }.disabled(draft.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
        }
    }
    @ViewBuilder private func records(_ results:[Item])->some View {
        if q.grouped {
            let groups = q.summaries(s.book.entries,en:s.en)
            let headings = s.en ? ["For","Count","Total"] : ["人物","数量","合计"]
            let cols = groups.map { g in
                RecordColumn(id:g.id, values:[g.id,String(g.count),g.total.map{"¥"+money($0)} ?? ""])
            }
            RotatedTable(fields:headings, data:cols, textIndex:nil, summary:true, sortIndex:2, ascending:q.ascending, en:s.en,
                onSort:{_ in q.ascending.toggle()}, onOpen:{ i in
                    guard groups.indices.contains(i), !groups[i].id.isEmpty else {return}
                    q.person=groups[i].id;q.grouped=false
                })
        } else {
            let extra=q.customFields ?? []
            let headings = q.projection.map{$0.label(s.en)}+extra.map{$0.name}
            let cols = results.map { m in RecordColumn(id:m.id.uuidString,values:q.projection.map{$0.read(m,s.en)}+extra.map{m.answers?[$0.id] ?? ""}) }
            RotatedTable(fields:headings,data:cols,textIndex:q.projection.firstIndex(of:.name),
                sortIndex:q.projection.firstIndex(of:q.sort),ascending:q.ascending,en:s.en,
                onSort:{ i in
                    guard q.projection.indices.contains(i) else{return}
                    let c=q.projection[i]
                    if q.sort == c {q.ascending.toggle()} else {q.sort=c;q.ascending=true}
                },onOpen:{i in
                    guard results.indices.contains(i) else {return}
                    s.editRecord(results[i])
                })
        }
    }
}

struct RecordColumn: Identifiable, Equatable {
    let id: String
    let values: [String]
}

// A single vertical scroll surface keeps the fixed rail and its rows aligned.
// Only the values move horizontally. Export continues to use the original schema.
struct RotatedTable: View {
    let fields:[String]
    let data:[RecordColumn]
    let textIndex:Int?
    var summary = false
    let sortIndex:Int?
    let ascending:Bool
    let en:Bool
    let onSort:(Int)->Void
    let onOpen:(Int)->Void
    @State private var leading: Int?
    @Environment(\.accessibilityReduceMotion) var reduce
    private let ordinalHeight: CGFloat = 33
    private var longText:Bool {
        guard let t=textIndex else {return false}
        return data.contains{$0.values[t].count > 16}
    }
    private func advance(_ distance:Int, pageSize:Int) {
        let start = min(max(0,data.count-pageSize), leading ?? 0)
        let target = max(0,min(data.count-pageSize,start+distance))
        withAnimation(reduce ? nil : .easeInOut(duration:0.2)){leading=target}
    }
    @ViewBuilder private func navButton(_ dir:Int, count:Int) -> some View {
        let disabled=dir<0 ? (leading ?? 0) == 0 : (leading ?? 0) >= data.count-count
        Button {advance(dir*count,pageSize:count)} label:{
            Glyph(dir<0 ? "chevron.left":"chevron.right",11,.medium)
                .frame(maxWidth:.infinity,minHeight:ordinalHeight)
                .foregroundStyle(disabled ? Color(white:0.7) : Color.ink)
        }.disabled(disabled)
         .accessibilityLabel(dir<0 ? (en ? "Previous":"上一组"):(en ? "Next":"下一组"))
    }
    var body:some View {
        GeometryReader { geo in
            let rail:CGFloat = en ? 92:72
            let free=max(1,geo.size.width-rail)
            let size = max(1,min(max(1,data.count),Int(free/(longText ? 139:101))))
            let width = free / CGFloat(size)
            let heights:[CGFloat] = fields.indices.map{ i in i == textIndex ? (longText ? 86:57) : 44 }
            let height=heights.reduce(ordinalHeight,+)
            ScrollView(.vertical) {
                HStack(alignment:.top,spacing:0) {
                    VStack(spacing:0) {
                        HStack(spacing:0) {
                            if data.count>size {
                                navButton(-1,count:size)
                                navButton(1,count:size)
                            } else {
                                Text("#").font(.system(size:11)).foregroundStyle(Color.sub)
                                    .frame(maxWidth:.infinity,minHeight:ordinalHeight)
                            }
                        }.frame(height:ordinalHeight).overlay(alignment:.bottom){Rectangle().fill(Color.rule).frame(height:0.5)}
                        ForEach(fields.indices,id:\.self){i in
                            let enabled = !summary || i == 2
                            Button {onSort(i)} label:{
                                HStack(spacing:3) {
                                    Text(fields[i]).lineLimit(1).minimumScaleFactor(0.76)
                                    if sortIndex == i { Glyph(ascending ? "arrow.up":"arrow.down",10,.medium) }
                                }.font(.system(size:12,weight:.medium))
                                    .padding(.horizontal,10).frame(width:rail,height:heights[i],alignment:.leading)
                                    .overlay(alignment:.bottom){Rectangle().fill(Color.rule).frame(height:0.5)}
                            }
                            .disabled(!enabled)
                            .accessibilityValue(i == sortIndex ? (ascending ? (en ? "Ascending":"升序"):(en ? "Descending":"降序")):"")
                        }
                    }
                    .frame(width:rail,height:height)
                    .background(Color(white:0.955)).overlay(alignment:.trailing){Rectangle().fill(Color.rule).frame(width:0.5)}
                    if data.isEmpty {
                        EmptyMark().frame(width:free,height:height)
                            .overlay(alignment:.bottom){Rectangle().fill(Color.rule).frame(height:0.5)}
                    } else {
                        ScrollView(.horizontal,showsIndicators:false) {
                            LazyHStack(alignment:.top,spacing:0) {
                                ForEach(data.indices,id:\.self){ n in
                                    Button {onOpen(n)} label:{
                                        VStack(spacing:0) {
                                            Text(String(n+1)).font(.system(size:11,weight:.medium))
                                                .foregroundStyle(Color.sub)
                                                .frame(width:width,height:ordinalHeight)
                                                .overlay(alignment:.bottom){Rectangle().fill(Color.rule).frame(height:0.5)}
                                            ForEach(fields.indices,id:\.self){ i in
                                                let value=data[n].values[i]
                                                Text(value.isEmpty ? "—":value)
                                                    .font(.system(size:12.5,weight:i == textIndex ? .medium:.regular))
                                                    .lineLimit(i == textIndex ? (longText ? 4:2):1)
                                                    .multilineTextAlignment(.leading).lineSpacing(2)
                                                    .padding(.horizontal,9)
                                                    .frame(width:width,height:heights[i],alignment:.leading)
                                                    .overlay(alignment:.bottom){Rectangle().fill(Color.rule).frame(height:0.5)}
                                            }
                                        }
                                        .monospacedDigit()
                                        .overlay(alignment:.trailing){Rectangle().fill(Color.rule).frame(width:0.5)}
                                        .contentShape(Rectangle())
                                    }
                                    .accessibilityLabel(fields.indices.map{fields[$0]+" "+data[n].values[$0]}.joined(separator:", "))
                                    .id(n)
                                }
                            }.scrollTargetLayout()
                        }
                        .scrollTargetBehavior(.viewAligned)
                        .scrollPosition(id:$leading,anchor:.leading)
                        .frame(width:free,height:height)
                        .onChange(of:data.map(\.id)){_,_ in leading = 0}
                    }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }
        }
    }
}
