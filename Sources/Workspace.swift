import SwiftUI

enum Destination:Equatable {
    case editTrack(UUID), identity, dataCatalog, catalogTable(Extraction)
    case family(String), health, moneyPlan, dayTypes, changes, studio, preferences, search, library
    case builder(UUID?,[UUID]), custom(UUID), customEntry(UUID,UUID?,String)
    case related(UUID), transfer(UUID,Int), link(UUID), snippets
}
extension String {
    var isMedia:Bool {["reading","film","music"].contains(self)}
}
struct Family{
    static let sets:[String:[String]]=[
        "symptom":["symptom","medicine"],"doctor":["doctor","report"],"mood":["mood","therapy"],
        "measure":["measure","sleep","cycle","watch"],"closet":["closet","outfit"],
        "expense":["expense","income","bill"],"balances":["balances","refund","loan"],
        "media":["reading","film","music"],"location":["location","warranty","shelf"],
        "subscription":["subscription"],"budget":["budget"],"stock":["stock"]]
    static func root(_ k:String)->String? {sets.first{$0.value.contains(k)}?.key}
    static func name(_ k:String,_ en:Bool)->String {
        if k=="media"{return en ? "Media":"豆花"}
        return Desk.named(k).title(en)
    }
}
struct FieldSpec:Identifiable,Codable,Equatable{
    var id=UUID()
    var name:String
    var type=0
    var onFront:Bool?
    var direct:Bool{[5,6,7,8,9].contains(type)}
    var front:Bool{onFront ?? direct}
    static func names(_ en:Bool)->[String]{en ? ["Text","Number","Person","Link","Date","Choice","Counter","Rating","Done","Stage","Amount"]:["文字","数字","人物","网址","日期","选项","加减","星级","完成","阶段","金额"]}
    var options:String=""
}
struct ProjectTool:Identifiable,Codable,Equatable {
    var id=UUID()
    var name=""
    var track:UUID?
    var fields=[FieldSpec]()
    var style=0
    var paused=false
    var follows=false
    var alias=""
    var dateField:UUID?
    // Reuse structure only. Every imported block gets a new identity, including
    // repeated imports from the same source, so existing answers stay independent.
    mutating func addBlocks(_ blocks:[FieldSpec]) {
        var taken=Set(fields.map{$0.name.clean.folded})
        for var block in blocks {
            let base=block.name.clean
            guard !base.isEmpty else{continue}
            block.id=UUID();block.name=base
            var suffix=2
            while !taken.insert(block.name.folded).inserted {
                block.name=base+" "+String(suffix);suffix+=1
            }
            fields.append(block)
        }
    }
    static func templateNames(_ en:Bool)->[String]{
        en ? ["Viewings","Applications","Blank","Measurement","Check-in","Clinic","Habit","Spending","Inventory","Wear log","Meetup","Notebook","Review","Wishlist","Saved","Places","Trip"]:["看房","申请","空白","测量","观察","就诊","习惯","收支","余量","穿着","见面","手记","评价","心愿","收藏","去处","行程"]
    }
    static func preset(_ i:Int,_ en:Bool)->Self {
        if i==0{return ProjectTool(name:en ? "Viewings":"看房",fields:[FieldSpec(name:en ? "Rent":"月租",type:1,onFront:true),FieldSpec(name:en ? "Commute":"通勤",onFront:true),FieldSpec(name:en ? "Contact":"联系人",type:2)])}
        if i==1{return ProjectTool(name:en ? "Applications":"求职",fields:[FieldSpec(name:en ? "Role":"岗位"),FieldSpec(name:en ? "Stage":"进度",type:9,options:en ? "Applied,Interview,Offer,Closed":"投递,面试,录用,结束"),FieldSpec(name:en ? "Deadline":"截止日",type:4)])}
        guard i>=3,templateNames(en).indices.contains(i) else{return ProjectTool()}
        func f(_ type:Int,_ cn:String,_ english:String,_ options:String="",_ choices:String="")->FieldSpec{
            FieldSpec(name:en ? english:cn,type:type,onFront:type != 0,options:en ? choices:options)
        }
        let note=f(0,"备注","Note"),person=f(2,"人物","With"),link=f(3,"链接","Link"),cash=f(10,"金额","Amount")
        let star=f(7,"评分","Rating"),count=f(6,"次数","Count"),done=f(8,"完成","Done"),date=f(4,"出发日","Departure")
        let rows:[[FieldSpec]]=[
            [f(1,"读数","Reading"),f(0,"单位","Unit"),note],
            [f(5,"感受","Feeling","平稳,不适,好转","Steady,Unwell,Better"),count,note],
            [f(0,"机构","Clinic"),person,link,note],[done,count,note],
            [cash,f(5,"类别","Type","支出,收入","Expense,Income"),note],
            [f(6,"余量","Remaining"),f(1,"补货线","Threshold"),cash],
            [count,f(5,"季节","Season","春,夏,秋,冬","Spring,Summer,Fall,Winter"),cash],
            [person,f(0,"地点","Place"),note],[f(0,"正文","Entry"),person],
            [star,f(9,"进度","Stage","想看,在看,看过","Later,Watching,Seen"),note],
            [cash,link,f(8,"实现","Fulfilled")],[link,f(8,"读过","Read"),note],
            [f(8,"去过","Visited"),star,person],[date,person,cash,link]
        ]
        let fields=rows[i-3]
        return ProjectTool(name:templateNames(en)[i],fields:fields,style:i==16 ? 1:0,dateField:fields.first{$0.type==4}?.id)
    }
}
struct HealthPlan:Codable,Equatable{
    var enabled=[false,true,true]
    var level=[0,0,0]
    var times=[19*60,18*60,22*60]
    var goals=["","",""]
    var weekly=2
    var restUntil:Date?
    var end:Date?
    var started=Date()
    var track:UUID?
    static func labels(_ en:Bool)->[String]{en ? ["Weight management","Exercise","Sleep"]:["减脂","运动","作息"]}
    func resting(_ t:Date)->Bool {(restUntil ?? .distantPast)>t || (end.map{dayStart(t)>dayStart($0)} ?? false)}
}
struct UpdateEvent:Identifiable,Codable,Equatable{
    var id=UUID()
    var record:UUID
    var date:Date
    var before:Date?
    var after:Date?
    var type:String
    var seen=false
}
struct WorkspaceState:Codable,Equatable{
    var tools=[ProjectTool]()
    var plan=HealthPlan()
    var workdays:[String:Bool]?
    var moneyPlan:MoneyPlan?
    var alerts=[UpdateEvent]()
    var checked=[String:Date]()
    var hints=true
    var renewHints=true
    var upcomingBirthdays=false
    var meetNudges=true
    var fan=[String:[String]]()
    var toolSlots:[String:UUID]?
    var pinned=[UUID]()
    var dismissClips=[UUID]()
    var privateAtlas=false
    var recentTables:[String]?
    var onboarding=false
    var drafts:[String:String]?
    var letterDraft:String?
    var useProChat:Bool?
    var selectedMetric:Int?
    var peakFlowHidden:Bool?
    var wallets:[MoneyAccount]?
    var recentWallet:UUID?
}
extension Store{
    var studio:WorkspaceState{
        get {book.studio ?? WorkspaceState()}
        set {book.studio=newValue}
    }
    func toolByID(_ id:UUID)->ProjectTool?{studio.tools.first{$0.id==id}}
    var activeTools:[ProjectTool]{studio.tools.filter{!$0.paused && active($0.track)}}
    func rowsFor(_ id:UUID)->[Item]{book.entries.filter{$0.workspace==id}.sorted{$0.date>$1.date}}
    func putTool(_ tool:ProjectTool,from clips:[UUID]=[]){
        var b=book,st=studio
        if let n=st.tools.firstIndex(where:{$0.id==tool.id}){st.tools[n]=tool}
        else{st.tools.append(tool)}
        b.studio=st
        for id in Set(clips) {
            guard let src=item(id),src.kind == .clips,!b.entries.contains(where:{$0.workspace==tool.id && $0.link==src.id}) else{continue}
            b.entries.append(Item(kind:.note,text:src.text,english:src.english,date:now,mine:true,link:src.id,track:tool.track,unscheduled:true,restricted:true,workspace:tool.id))
        }
        for j in b.entries.indices where b.entries[j].workspace==tool.id{b.entries[j].track=tool.track}
        book=b
    }
    func showToast(_ msg:String,undo:Item?=nil){
        toastTask?.cancel();undoSaved=undo;toastText=msg
        toastTask=Task{[weak self] in
            try? await Task.sleep(nanoseconds:4_000_000_000)
            if !Task.isCancelled {self?.toastText="";self?.undoSaved=nil}
        }
    }
    func undoNewEntry(){
        guard let m=undoSaved else{return}
        guard item(m.id)==m,!book.entries.contains(where:{$0.link==m.id || $0.tied?.contains(m.id)==true}) else{
            showToast(tr("记录已更改或有关联","Entry changed or linked"));return
        }
        removeRecord(m)
        if let receipt=lastLine,receipt.reference==m.id,!receipt.mine{
            update(receipt.id){$0.reference=nil;$0.text="已撤销";$0.english="Undone"}
        }
        showToast(tr("已撤销","Undone"))
    }
    func routeTitle(_ d:Destination)->String{
        switch d{
        case .editTrack:tr("编辑主线","Edit track")
        case .identity:tr("个人资料","Profile")
        case .dataCatalog:tr("全部数据","All data")
        case .catalogTable(let q):q.label(en)
        case .family("expense"):Kind.finance.serviceTitle(en)
        case .family("location"):Kind.things.serviceTitle(en)
        case .family("mood"):Family.name("measure",en)
        case .family(let id):Family.name(id,en)
        case .dayTypes:tr("调休与假期","Workdays and holidays")
        case .health:tr("健康管理","Health plans")
        case .moneyPlan:tr("财务计划","Money plan")
        case .changes:tr("最近变化","Changes")
        case .studio:tr("阶段工具","Projects")
        case .preferences:tr("互动偏好","Interactions")
        case .search:tr("查找","Find")
        case .library:tr("收藏与心愿","Library")
        case .builder(let id,_):id==nil ? tr("自建工具","Build a tool"):tr("编辑工具","Edit tool")
        case .custom(let id),.customEntry(let id,_,_):toolByID(id)?.name ?? ""
        case .related:tr("来源与关联","Connections")
        case .link:tr("关联到","Link to")
        case .transfer:tr("带到","Use in")
        case .snippets:tr("整理收藏","Organize saves")
        }
    }
    func didCommit(_ entry:Item,isNew:Bool){
        guard error==nil,isNew else{return}
        if fileFromForm(entry) {return}
        if entry.file?.desk=="activity" && thread.topic=="health1"{
            if sameDay(entry.date,now){noteOnce("quiet",now)}
            respond("记下了，这周一共运动了 \(thisWeek.count) 次。","Logged. You have \(thisWeek.count) workouts this week.",Dialogue(),reference:entry.id)
        }
        showToast(tr("已记下","Saved"),undo:entry)
    }
    func openAtlas(_ q:Extraction?=nil,at date:Date?=nil){
        atlasScope=AtlasScope();atlasFilterOpen=false;atlasKind="";resetAtlasQuestion()
        focusDate=dayStart(date ?? now);table=q;atlasMode=0;panel=nil;tab=3
    }
}
struct Screen:View{
    @EnvironmentObject var s:Store
    let dest:Destination
    @ViewBuilder var body:some View{
        switch dest {
        case .editTrack(let id):TrackEditor(id:id)
        case .identity:IdentityEditor(book:s.book)
        case .dataCatalog:DataCatalog()
        case .catalogTable(let q):DataGrid(initial:q,catalog:true).padding(.horizontal,-23)
        case .family("measure"):MetricsHome()
        case .family("mood"):MetricsHome(start:3)
        case .family("media"):MediaHome()
        case .family("expense"):LedgerHome()
        case .family("closet"):OutfitHome()
        case .family("stock"):InventoryHome()
        case .family("location"):ItemHome()
        case .family("symptom"):BodyHome()
        case .family("doctor"):VisitHome()
        case .family(let id):FamilyView(id:id)
        case .dayTypes:WorkdayEditor()
        case .health:HealthSettings()
        case .moneyPlan:MoneySettings(initial:s.studio.moneyPlan ?? MoneyPlan(track:s.parentTrack))
        case .changes:UpdatesView()
        case .preferences:InteractionPrefs()
        case .studio:ProjectIndex()
        case .library:LibraryPage()
        case .search:FindPage()
        case .custom(let id):if let tool=s.toolByID(id){ProjectPage(tool:tool)}
        case .builder(let id,let clips):ToolBuilder(original:id.flatMap{s.toolByID($0)},clips:clips,en:s.en)
        case .customEntry(let id,let row,let seed):if let w=s.toolByID(id){CustomEditor(tool:w,entry:s.item(row),seed:seed)}
        case .snippets:CollectPage()
        case .related(let id):LinksPage(id:id)
        case .link(let id):LinkPicker(id:id)
        case .transfer(let id,let target):if let m=s.item(id){CarryEditor(item:m,target:target,en:s.en)}
        }
    }
}
struct Line5:View{
    let icon:String
    let text:String
    var value:String=""
    var action:()->Void
    var body:some View {
        Button(action:action){
            HStack(spacing:12){
                Glyph(icon,16).frame(width:20)
                Text(text).lineLimit(2).multilineTextAlignment(.leading)
                Spacer()
                if !value.isEmpty {Text(value).font(.system(size:12)).foregroundStyle(Color.sub).lineLimit(1)}
                Glyph("chevron.right",11).foregroundStyle(Color.sub)
            }.frame(minHeight:55).contentShape(Rectangle())
        }
    }
}
struct MainKey:View{
    let name:String
    var ok=true
    var action:()->Void
    var body:some View{
        Button(action:action){Text(name).font(.system(size:14,weight:.medium)).frame(maxWidth:.infinity,minHeight:43).foregroundStyle(.white).background(ok ? Color.ink:Color.sub,in:Capsule())}.disabled(!ok)
    }
}
extension View{
    func padField()->some View{self.textFieldStyle(.plain).padding(.vertical,10)}
}


extension Panel{
    var hasToolAction:Bool{
        switch self{
        case .section(.people),.section(.finance),.section(.wish),.section(.things),.list(.measure),.list(.expense),.list(.mood),.list(.application),.list(.location),.list(.journal):return true
        case .screen(.family(let key)):return ["expense","measure","mood","media","closet","location","doctor","symptom","stock"].contains(key)
        case .entry("closet",nil,_):return true
        case .desk(let key):return ["decision","trip","letter","lesson","therapy"].contains(key)
        default:return false
        }
    }
    var whole:Bool{
        switch self{
        case .knowledge,.erase,.profile,.track,.rule,.cover,.screen,.section,.desk,.entry,.person,.layout,.viewer,.appointment,.personAction,.list,.task,.plan,.write,.mail,.post,.wall,.tracks,.capture:return true
        default:return false
        }
    }
}
