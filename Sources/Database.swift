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
        case .dueAmount:return m.balance ? money(m.stillDue):""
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
        case .person: return m.attendeeLabel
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
    var deskID:String?
    var metOnly:Bool?
    var scopes:[AtlasScope]?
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
        if let key=deskID,let desk=Desk.byID[key]{return desk.title(en)}
        if mediaOnly==true{return en ? "Media":"书影音"}
        if seedName==1 {return en ? "Open tasks":"还没做完"}
        if seedName==2 {return en ? "Gifts for Lin":"送给 Lin"}
        return source.title(en)
    }
    var filters:Int { (scopes?.count ?? 0) + [!word.isEmpty,!person.isEmpty,status>0,period != 0,!minimum.isEmpty,lane != nil,category != nil,metOnly==true].filter{$0}.count }
    func matches(_ m:Item,en:Bool,calendar:Calendar = .current,now:Date = Date()) -> Bool {
        guard m.file?.desk != "letter" || (m.due ?? m.date)<=now else{return false}
        guard m.workspace==project,scopes?.allSatisfy({$0.matches(m)}) != false else{return false}
        if source == .note && project==nil && (m.file?.desk.isMedia==true) != (mediaOnly==true){return false}
        guard (source == .mail ? m.byMail : m.kind == source) else {return false}
        if let deskID,m.file?.desk != deskID{return false}
        if metOnly==true && m.visitState != .met{return false}
        if source == .gift && (giftSide ?? 0) != 2 && m.incomingGift != (giftSide==1) {return false}
        if m.kind == .chat && m.link != nil {return false}
        if let lane,m.track != lane {return false}
        if let category,m.category != category {return false}
        if !word.isEmpty && !m.searchKey.localizedCaseInsensitiveContains(word) {return false}
        if status != 0 && m.done != (status == 2) {return false}
        if !person.isEmpty && !m.hasPerson(person) {return false}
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
        } else if period < -1 {
            var c=calendar
            c.firstWeekday=2
            let unit:Calendar.Component = period == -2 ? .weekOfYear : period == -4 ? .year:.month
            let anchor = period == -5 ? c.date(byAdding:.month,value:-1,to:now) ?? now:now
            guard let span=c.dateInterval(of:unit,for:anchor),date>=span.start,date<span.end else{return false}
            if (source == .expense || metOnly==true || dateField == .completed) && date>now{return false}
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
        let exportable=entries.filter{$0.privateNote != true && $0.file?.desk != "therapy" && $0.file?.desk != "letter"}
        func escape(_ input:String)->String {
            let danger=input.trimmingCharacters(in:.whitespacesAndNewlines).first.map{"=+-@".contains($0)} ?? false
            return "\"" + (danger ? "'":"") + input.replacingOccurrences(of:"\"",with:"\"\"") + "\""
        }
        if grouped && source == .gift {
            let header=en ? "For,Count,CNY" : "人物,数量,合计"
            let lines=summaries(exportable,en:en).map{ group in
                [escape(group.id),String(group.count),group.total.map(money) ?? ""].joined(separator:",")
            }
            return "\u{feff}"+([header]+lines).joined(separator:"\r\n")+"\r\n"
        }
        let extra=customFields ?? []
        let header=(projection.map{escape($0.label(en))}+extra.map{escape($0.name)}).joined(separator:",")
        let lines=rows(exportable,en:en).map{r in (projection.map{escape($0.read(r,en))}+extra.map{escape(r.answers?[$0.id] ?? "")}).joined(separator:",")}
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

extension Extraction {
    static func periodName(_ n:Int,_ en:Bool)->String {
        switch n {
        case 0:return en ? "All":"全部"
        case -1:return en ? "Dates":"日期"
        case -2:return en ? "This week":"本周"
        case -3:return en ? "This month":"本月"
        case -4:return en ? "This year":"今年"
        case -5:return en ? "Last month":"上月"
        default:return String(n)+(en ? "d":"天")
        }
    }
    func answerTitle(_ en:Bool)->String {
        let what:String
        switch source {
        case .expense: what = word.isEmpty ? (en ? "Spending":"支出") : (en ? "Dining":"餐饮支出")
        case .task: what = en ? "Completed tasks":"完成的待办"
        case .people: what = en ? "Meetups":"见面记录"
        case .gift: what = giftSide==0 ? (en ? "Gifts sent":"送出的礼物") : (en ? "Gifts":"礼物往来")
        default: what=label(en)
        }
        let when=period==0 ? "" : Self.periodName(period,en)
        let title=en ? [what,when.lowercased()].filter{!$0.isEmpty}.joined(separator:" ") : when+what
        return person.isEmpty ? title : person+"  "+title
    }
    var tableKey:String {
        if let project{return "project:"+project.uuidString}
        if let deskID{return "desk:"+deskID}
        return mediaOnly==true ? "media":source.rawValue
    }
    static func raw(_ k:Kind)->Extraction {
        var q=Extraction(k)
        if k == .gift {q.giftSide=2}
        return q
    }
    var tableAliases:[String]{
        var words=[label(false),label(true)]
        if deskID==nil && project==nil && mediaOnly != true {
            words += [source.serviceTitle(false),source.serviceTitle(true),source.rawValue]
            switch source{
            case .expense:words += ["消费","支出","开销","收支","expenses","payments"]
            case .focus:words += ["计时","timer"]
            case .task:words += ["任务","todos","todo"]
            case .gift:words += ["送礼","收礼","礼物"]
            case .clips:words += ["收藏夹","bookmarks"]
            default:break
            }
        }
        if mediaOnly==true{words+=["豆花","books","films","music"]}
        return words.map{$0.speech}
    }
    func tableMatch(_ word:String)->Bool{
        let k=word.speech
        return k.isEmpty || tableAliases.contains{$0.contains(k)} ||
            (customFields ?? []).contains{$0.name.folded.contains(k)}
    }
}
struct TableSection:Identifiable {
    let id:Int
    let title:String
    let tables:[Extraction]
}
extension Store {
    var dataSections:[TableSection] {
        let sets:[(String,[Kind])]=[
            (tr("行动","Activity"),[.task,.focus,.boundary,.application]),
            (tr("社交","Social"),[.people,.birthday,.gift,.meet]),
            (tr("生活","Life"),[.things,.location,.outfit,.wish,.clips,.places]),
            (tr("身心","Wellbeing"),[.care,.measure,.mood]),
            (tr("账本","Ledger"),[.finance,.expense]),
            (tr("记录","Records"),[.pages,.journal,.note,.memory]),
            (tr("交流","Inbox"),[.chat,.mail])
        ]
        var result=sets.enumerated().map{n,g in
            var tables=g.1.map(Extraction.raw)
            if g.1.contains(.note) {tables.append(.media)}
            return TableSection(id:n,title:g.0,tables:tables)
        }
        if !studio.tools.isEmpty {
            result.insert(TableSection(id:9,title:tr("阶段工具","Projects"),tables:studio.tools.map{$0.query()}),at:0)
        }
        return result
    }
    var deskTables:[Extraction] {
        Desk.all.compactMap{d in
            guard !d.virtual,d.legacy==nil else{return nil}
            var q=Extraction(d.kind);q.deskID=d.id;return q
        }
    }
    var atlasSources:[Extraction] {dataSections.flatMap(\.tables)+deskTables}
    func matchingTables(_ input:String)->[Extraction] {
        let key=input.speech
        let hits=atlasSources.filter{$0.tableMatch(key)}
        return hits.filter{$0.tableAliases.contains(key)} + hits.filter{!$0.tableAliases.contains(key)}
    }
    func openSource(_ query:Extraction,fromCatalog:Bool=false) {
        let key=query.tableKey
        var keys=studio.recentTables ?? []
        keys.removeAll{$0==key}
        keys.insert(key,at:0)
        studio.recentTables=Array(keys.prefix(4))
        if fromCatalog {push(.screen(.catalogTable(query)))}
        else {table=scoped(query)}
    }
    func atlasRecords(matching term:String)->[Item] {
        book.entries.filter{m in
            !m.hidden && atlasScope.matches(m) && m.searchKey.localizedCaseInsensitiveContains(term) &&
                (studio.privateAtlas || allowsSources(m,{!$0.confidential && !$0.hidden && $0.kind != .chat}))
        }.sorted{$0.date>$1.date}
    }
    func catalogCommand(_ input:String)->Bool{
        ["全部数据","所有表","所有数据","数据目录","全部表","all data","all tables","tables"].contains(input.speech)
    }
    var exampleQuestions:[String] {
        en ? ["How much did I spend this month?","How many tasks did I finish this week?","Who did I meet this year?"]
           : ["这个月花了多少？","这周完成了几件待办？","今年见过谁？"]
    }
    // Only recognize supported, unambiguous questions. Unmatched constraints stay in search.
    func suggestedExtraction(_ question:String)->Extraction? {
        var v=question.speech
        var period=0
        let ranges:[(Int,[String])]=[(-3,["这个月","本月","this month"]),(-2,["这个星期","这周","本周","this week"]),(-5,["上个月","上月","last month"]),(-4,["今年","this year"]),(30,["最近30天","近30天","last 30 days"]),(7,["最近7天","近7天","last 7 days"])]
        for (n,words) in ranges {
            if let word=words.first(where:{v.contains($0)}) {
                v=v.replacingOccurrences(of:word,with:"").clean
                period=n;break
            }
        }
        if let q=parseAtlasQuestion(v,person:"",period:period,original:question){return q}
        guard v.hasAny(["和","跟","给","与","送","见","with ","meet ","gifts"]) else{return nil}
        for name in atlasPeople.sorted(by:{$0.count>$1.count}) where !name.clean.isEmpty {
            for prefix in ["with ","和","跟","给","与",""] {
                guard let range=v.range(of:prefix+name.folded) else {continue}
                let text=v.replacingCharacters(in:range,with:"").clean
                if let q=parseAtlasQuestion(text,person:name,period:period,original:question){return q}
            }
        }
        return nil
    }
    private func parseAtlasQuestion(_ body:String,person selected:String,period:Int,original question:String)->Extraction? {
        let text=body.replacingOccurrences(of:" ",with:"")
        var q:Extraction
        if ["我花了多少","花了多少钱","花了多少","我花了多少钱","支出","消费","花销","开销","消费了多少","支出多少","我花了多少饭钱","吃饭花了多少","吃饭花了多少钱","餐饮支出","howmuchdidispend","howmuchhaveispent","spending","expenses"].contains(text){
            q=Extraction(.expense)
            if text.hasAny(["吃饭","饭钱","餐饮"]) {q.word=en ? "Dining":"餐饮"}
        }else if selected.isEmpty && ["完成了几件待办","完成了多少待办","完成了几件事","做完了几件事","完成了多少任务","完成的待办","我做完了什么","已完成的待办","howmanytasksdidifinish","completedtasks"].contains(text){
            q=Extraction(.task);q.status=2;q.dateField = .completed
        }else if ["见过谁","我见过谁","见了谁","见了几次","见过几次","见了几次面","whodidimeet","howmanytimesdidimeet","meetups"].contains(text){
            q=Extraction(.people);q.deskID="visit";q.metOnly=true
        }else if ["礼物","送过什么","送了什么","礼物往来","gifts"].contains(text){
            q=Extraction(.gift);q.giftSide=text.hasAny(["送过","送了"]) ? 0:2
        }else{return nil}
        guard period != 0 || !selected.isEmpty || question.contains("?") || question.contains("？") || text.hasAny(["多少","几件","谁","几次","什么","how","who","完成"]) else{return nil}
        q.period=period;q.person=selected
        return q
    }
}
struct CatalogLine:View{
    @EnvironmentObject var s:Store
    let q:Extraction
    var title:String?=nil
    var icon:String?=nil
    var catalog=false
    var answer=false
    var action:()->Void
    var body:some View{
        let rows=s.book.entries.filter{(catalog || s.atlasScope.matches($0)) && q.matches($0,en:s.en)}
        let sum=rows.reduce(0){$0+($1.cents ?? 0)}
        let value=answer && q.source == .expense ? "¥"+money(sum):String(rows.count)
        return Button(action:action){
            HStack(spacing:12){
                Glyph(icon ?? q.deskID.flatMap{Desk.byID[$0]?.symbol} ?? q.source.icon,16).frame(width:20)
                Text(title ?? q.label(s.en)).lineLimit(2).multilineTextAlignment(.leading)
                Spacer(minLength:2)
                Text(value).monospacedDigit().font(.system(size:12)).foregroundStyle(Color.sub)
                Glyph("chevron.right",10).foregroundStyle(Color.sub)
            }.frame(minHeight:48).contentShape(Rectangle())
        }
    }
}

struct DataCatalog:View {
    @EnvironmentObject var s:Store
    var body:some View {
        VStack(spacing:9) {
            SearchLine(find:$s.catalogSearch)
            ScrollView {
                LazyVStack(spacing:0) {
                    if s.catalogSearch.clean.isEmpty {
                        ForEach(s.dataSections){g in
                            let closed=s.catalogFolded.contains(g.id)
                            Button{
                                if closed{s.catalogFolded.remove(g.id)}else{s.catalogFolded.insert(g.id)}
                            }label:{
                                HStack(spacing:8){
                                    Text(g.title).font(.system(size:14.5,weight:.semibold))
                                    Glyph(closed ? "chevron.right":"chevron.down",10,.medium)
                                    Spacer()
                                }.frame(height:44).contentShape(Rectangle())
                            }
                            if !closed{entries(g.tables)}
                        }
                    }else{
                        let tables=s.matchingTables(s.catalogSearch)
                        if tables.isEmpty{EmptyMark()}else{entries(tables)}
                    }
                }
            }.scrollDismissesKeyboard(.interactively)
        }
    }
    func entries(_ tables:[Extraction])->some View{
        ForEach(tables,id:\.tableKey){q in
            CatalogLine(q:q,catalog:true){s.openSource(q,fromCatalog:true)}
        }
    }
}

struct ArchivePage:View{
    @EnvironmentObject var s:Store
    @FocusState private var editing:Bool
    var body:some View {
        if let t=s.table {DataGrid(initial:t).id(t.id)}
        else {
            VStack(spacing:6) {
                if !s.atlasFilterOpen {
                    Button{
                        let plan=s.atlasConversation.current?.plan
                        if let plan {
                            s.thread=Dialogue(topic:"report",lastReport:plan,lastMessage:s.thread.lastMessage,lastReply:s.thread.lastReply)
                        }
                        s.tab=0
                    } label:{
                        HStack(spacing:7){Glyph("bubble.left",14);Text(s.atlasConversation.current==nil ? s.tr("问 Master","Ask Master"):s.tr("回 Master 追问","Follow up in Master"));Spacer();Glyph("arrow.up.right",13)}.font(.system(size:13)).frame(minHeight:40).contentShape(Rectangle())
                    }
                }
                ScrollView {
                    LazyVStack(alignment:.leading,spacing:0) {
                        if !s.atlasConversation.pending.isEmpty {AtlasFeedback()}
                        else if let current=s.atlasConversation.current {AtlasReport(turn:current).id(s.atlasConversation.turns.count)}
                        else {home}
                    }
                }.scrollDismissesKeyboard(.interactively)
            }.padding(.horizontal,19)
        }
    }
    func heading(_ title:String)->some View{
        Text(title).font(.system(size:13,weight:.semibold)).padding(.top,18).padding(.bottom,6)
    }
    func saved(_ q:Extraction)->some View {
        CatalogLine(q:q,icon:"bookmark"){s.table=s.scoped(q)}.contextMenu{
            Button(role:.destructive){s.book.views.removeAll{$0.id==q.id}}label:{Label(s.tr("移除查询","Remove view"),systemImage:"trash")}
        }
    }
    var recent:[Extraction]{
        let sources=s.atlasSources
        return (s.studio.recentTables ?? []).compactMap{key in sources.first{$0.tableKey==key}}
    }
    @ViewBuilder var home:some View {
        heading(s.tr("常问的问题","Questions"))
        let gap=s.tr("我和哪个朋友很久没见面了？","Who haven’t I seen in a while?")
        let rank=s.tr("这半年跟谁见面最多？","Who did I meet most in the last six months?")
        Line5(icon:"clock.arrow.circlepath",text:gap){editing=false;s.askAtlas(gap)}
        Line5(icon:"person.2",text:rank){editing=false;s.askAtlas(rank)}
        Line5(icon:"creditcard",text:s.exampleQuestions[0]){editing=false;s.askAtlas(s.exampleQuestions[0])}
        Line5(icon:"checklist",text:s.exampleQuestions[1]){editing=false;s.askAtlas(s.exampleQuestions[1])}
        let bookmarks=s.book.atlasBookmarks ?? []
        if !s.book.views.isEmpty || !bookmarks.isEmpty {
            heading(s.tr("我的查询","My views"))
            ForEach(bookmarks){b in
                Line5(icon:"bookmark",text:b.name){s.restoreAtlas(b)}.contextMenu{
                    Button(s.tr("移除查询","Remove view"),role:.destructive){s.book.atlasBookmarks?.removeAll{$0.id==b.id}}
                }
            }
            ForEach(s.book.views){q in saved(q)}
        }
        let history=recent
        if !history.isEmpty {
            heading(s.tr("最近打开","Recent"))
            ForEach(history,id:\.tableKey){q in
                CatalogLine(q:q){s.openSource(q)}.contextMenu{
                    Button(s.tr("从最近移除","Remove from recent")){s.studio.recentTables?.removeAll{$0==q.tableKey}}
                    Button(s.tr("清空最近打开","Clear recent")){s.studio.recentTables=[]}
                }
            }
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
    let catalog:Bool
    init(initial:Extraction,catalog:Bool=false){ _q=State(initialValue:initial);self.catalog=catalog }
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
                if q.period != 0 {
                    Button{mode = mode==1 ? 0:1}label:{
                        Text(Extraction.periodName(q.period,s.en)).font(.system(size:12.5,weight:.medium)).lineLimit(1)
                    }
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
            if let scopes=q.scopes,!scopes.isEmpty {
                HStack {
                    Text(scopes.map{$0.title(s)}.joined(separator:"   ")).font(.system(size:12.5)).lineLimit(1)
                    Spacer()
                    IconKey("xmark",s.tr("清除","Clear"),13){q.scopes=nil}
                }.padding(.horizontal,17)
            }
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
                        else if let desk=q.deskID {s.push(.entry(desk,nil,nil))}
                        else if Kind.rooms.contains(q.source){s.push(.section(q.source))}
                        else if q.source == .gift && q.giftSide==1 {s.push(.personAction("in",""))}
                        else{s.push(q.source == .mail ? .mail(.note):.write(q.source,nil))}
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
                    q.scopes=nil;q.word="";q.giftSide=q.source == .gift ? 2:nil;q.metOnly=nil;q.status=0;q.period=0;q.minimum="";q.person="";q.lane=nil;q.category=nil;q.dateField=nil
                }
            }
            ScrollView(.horizontal,showsIndicators:false) {
                HStack(spacing:5){
                    if q.deskID=="visit" {chip(s.tr("见过","Met"),q.metOnly==true){q.metOnly=q.metOnly != true}}
                    ForEach([0,-2,-3,-5,-4,7,30,90,-1],id:\.self){ n in
                        chip(Extraction.periodName(n,s.en),q.period==n){q.period=n}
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
                let people=Set(s.book.entries.filter{$0.kind==q.source && $0.workspace==q.project}.flatMap(\.attendees)).filter{!$0.isEmpty}.sorted()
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
                    s.book.views.removeAll{$0.id == q.id};if catalog{s.back()}else{s.table=nil}
                }
            }
            IconKey("checkmark",s.tr("保存","Save"),16){
                q.name=draft.trimmingCharacters(in:.whitespacesAndNewlines);q.seedName=0
                if let i=s.book.views.firstIndex(where:{$0.id==q.id}) {s.book.views[i]=q}
                else {s.book.views.append(q)}
                if catalog{s.back()}else{s.table=q;mode=0}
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
