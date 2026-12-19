import SwiftUI

enum Destination:Equatable {
    case family(String), health, changes, studio, preferences, search, library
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
    static func names(_ en:Bool)->[String]{en ? ["Text","Number","Person","Link","Date","Choice"]:["文字","数字","人物","网址","日期","选项"]}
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
    static func preset(_ i:Int,_ en:Bool)->Self {
        if i==0{return ProjectTool(name:en ? "Viewings":"看房",fields:[FieldSpec(name:en ? "Rent":"月租",type:1),FieldSpec(name:en ? "Commute":"通勤"),FieldSpec(name:en ? "Contact":"联系人",type:2)])}
        if i==1{return ProjectTool(name:en ? "Applications":"求职",fields:[FieldSpec(name:en ? "Role":"岗位"),FieldSpec(name:en ? "Stage":"进度",type:5,options:en ? "Applied,Interview,Offer,Closed":"投递,面试,录用,结束"),FieldSpec(name:en ? "Deadline":"截止日",type:4)])}
        return ProjectTool()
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
    var onboarding=false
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
        case .family(let id):Family.name(id,en)
        case .health:tr("健康管理","Health plans")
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
        if quickSource != nil{
            quickSource=nil;composer="";seedPrice="";skipSyntax=false
            let dest=entry.workspace.flatMap{toolByID($0)?.name} ?? entry.desk?.title(en) ?? entry.kind.title(en)
            add(Item(kind:.chat,text:"已存入"+dest,english:"Saved in "+dest,reference:entry.id,restricted:true))
        }
        else if entry.file?.desk=="activity" && thread.topic=="health1"{
            if sameDay(entry.date,now){noteOnce("quiet",now)}
            respond("记下了，这周一共运动了 \(thisWeek.count) 次。","Logged. You have \(thisWeek.count) workouts this week.",Dialogue(),reference:entry.id)
        }
        showToast(tr("已记下","Saved"),undo:entry)
    }
    func openAtlas(_ q:Extraction?=nil,at date:Date?=nil){
        focusDate=dayStart(date ?? now);table=q;atlasMode=0;panel=nil;tab=3
    }
}
struct Screen:View{
    @EnvironmentObject var s:Store
    let dest:Destination
    @ViewBuilder var body:some View{
        switch dest {
        case .family(let id):FamilyView(id:id)
        case .health:HealthSettings()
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
    var whole:Bool{
        switch self{
        case .screen,.section,.desk,.entry,.person,.layout,.viewer,.appointment,.personAction,.list,.task,.plan,.write,.mail,.post,.wall,.tracks,.capture:return true
        default:return false
        }
    }
}

